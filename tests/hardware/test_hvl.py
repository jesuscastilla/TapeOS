from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import runner
from inventory import (
    collect_inventory,
    environment_provenance_warning,
    inventory_results,
    public_inventory,
)
from report import main as validate_report_cli, make_summary, validate_report


FIXTURES = HERE / "fixtures"


def _statuses(inventory):
    return {result["id"]: result["status"] for result in inventory_results(inventory)}


class InventoryTests(unittest.TestCase):
    def test_collects_anonymized_cpu_pci_usb_and_dmi_fixtures(self) -> None:
        inventory = collect_inventory(FIXTURES / "sys-root")
        self.assertEqual(inventory["cpu"]["vendor"], "GenuineIntel")
        self.assertEqual(inventory["cpu"]["model"], "Example CPU 1000")
        self.assertEqual(inventory["cpu"]["flags"], ["aes", "sse4_2"])
        self.assertEqual(inventory["cpu"]["logical_cpus"], 1)
        self.assertEqual(inventory["pci_devices"][0]["id"], "0000_00_02.0")
        self.assertEqual(inventory["pci_devices"][0]["vendor_id"], "8086")
        self.assertEqual(inventory["pci_devices"][0]["device_id"], "1234")
        self.assertEqual(inventory["pci_devices"][0]["class"], "030000")
        self.assertEqual(inventory["pci_devices"][0]["driver"], None)
        self.assertEqual(inventory["pci_devices"][0]["interfaces"], [])
        self.assertEqual(inventory["usb_devices"][0]["device_id"], "5678")
        self.assertEqual(inventory["usb_devices"][0]["class"], "00")
        self.assertEqual(inventory["usb_devices"][0]["product"], "USB Test Device ([REDACTED])")
        self.assertEqual(inventory["usb_devices"][0]["driver"], None)
        self.assertEqual(inventory["usb_devices"][0]["interfaces"], [])
        self.assertEqual(inventory["dmi"]["product_name"], "TapeOS Test System")
        self.assertEqual(inventory["dmi"]["chassis_type"], "3")
        self.assertEqual(inventory["dmi"]["board_name"], "HVL Fixture Board ([REDACTED])")
        serialized = json.dumps(public_inventory(inventory))
        self.assertNotIn("DO_NOT_EXPORT_SERIAL", serialized)
        self.assertNotIn("11111111-2222-3333-4444-555555555555", serialized)
        self.assertNotIn("02:00:00:00:00:01", serialized)
        self.assertNotIn("_sources", serialized)
        self.assertTrue(inventory["serials_redacted"])
        self.assertTrue(inventory["mac_addresses_redacted"])

    def test_redacts_long_hex_and_dotted_mac_in_descriptive_texts(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            dmi = root / "sys/class/dmi/id"
            dmi.mkdir(parents=True)
            (dmi / "sys_vendor").write_text("ACME", encoding="utf-8")
            (dmi / "product_name").write_text("Thing 0011223344556677", encoding="utf-8")
            (dmi / "board_name").write_text("Board aabb.ccdd.eeff", encoding="utf-8")
            inventory = collect_inventory(root)
        self.assertEqual(inventory["dmi"]["product_name"], "Thing [REDACTED]")
        self.assertEqual(inventory["dmi"]["board_name"], "Board [REDACTED]")

    def test_missing_sysfs_sources_are_errors_when_sys_is_absent(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text("vendor_id : GenuineIntel\nmodel name : Unknown CPU\n", encoding="utf-8")
            inventory = collect_inventory(root)
        statuses = _statuses(inventory)
        self.assertEqual(statuses["inventory.cpu"], "PASS")
        self.assertEqual(statuses["inventory.pci"], "ERROR")
        self.assertEqual(statuses["inventory.usb"], "ERROR")
        self.assertEqual(statuses["inventory.dmi"], "ERROR")

    def test_missing_source_paths_under_mounted_sys_are_warn(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text("vendor_id : GenuineIntel\nmodel name : Unknown CPU\n", encoding="utf-8")
            (root / "sys").mkdir()
            inventory = collect_inventory(root)
        statuses = _statuses(inventory)
        self.assertEqual(statuses["inventory.pci"], "WARN")
        self.assertEqual(statuses["inventory.usb"], "WARN")
        self.assertEqual(statuses["inventory.dmi"], "WARN")
        self.assertTrue(any("source path missing" in result["message"] for result in inventory_results(inventory)))

    def test_empty_sources_report_warn_with_zero_devices(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text("vendor_id : GenuineIntel\nmodel name : Unknown CPU\n", encoding="utf-8")
            (root / "sys/bus/pci/devices").mkdir(parents=True)
            (root / "sys/bus/usb/devices").mkdir(parents=True)
            (root / "sys/class/dmi/id").mkdir(parents=True)
            inventory = collect_inventory(root)
        statuses = _statuses(inventory)
        self.assertEqual(statuses["inventory.pci"], "WARN")
        self.assertEqual(statuses["inventory.usb"], "WARN")
        self.assertEqual(statuses["inventory.dmi"], "WARN")
        pci = next(result for result in inventory_results(inventory) if result["id"] == "inventory.pci")
        self.assertIn("0 devices found", pci["message"])

    def test_cpu_source_missing_is_error(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            inventory = collect_inventory(temporary)
        self.assertEqual(_statuses(inventory)["inventory.cpu"], "ERROR")

    def test_non_x86_cpuinfo_is_unsupported(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text(
                "processor\t: 0\nCPU implementer\t: 0x41\nCPU architecture: 8\nCPU part\t: 0xd08\n",
                encoding="utf-8",
            )
            inventory = collect_inventory(root)
        self.assertEqual(_statuses(inventory)["inventory.cpu"], "UNSUPPORTED")

    def test_usb_device_node_without_ids_is_counted_as_skipped(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            devices = root / "sys/bus/usb/devices"
            devices.mkdir(parents=True)
            broken = devices / "1-2"
            broken.mkdir()
            (broken / "idVendor").write_text("1234", encoding="utf-8")
            inventory = collect_inventory(root)
        usb = next(result for result in inventory_results(inventory) if result["id"] == "inventory.usb")
        self.assertEqual(usb["status"], "WARN")
        self.assertIn("skipped", usb["message"])

    @unittest.skipIf(os.name == "nt", "NTFS no permite ':' en nombres de directorio")
    def test_usb_interfaces_collect_class_and_driver(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            devices = root / "sys/bus/usb/devices"
            devices.mkdir(parents=True)
            node = devices / "1-1"
            node.mkdir()
            (node / "idVendor").write_text("1234", encoding="utf-8")
            (node / "idProduct").write_text("5678", encoding="utf-8")
            (node / "bDeviceClass").write_text("00", encoding="utf-8")
            interface = devices / "1-1:1.0"
            interface.mkdir()
            (interface / "bInterfaceClass").write_text("03", encoding="utf-8")
            driver_target = root / "bus/usb/drivers/usbhid"
            driver_target.mkdir(parents=True)
            try:
                (interface / "driver").symlink_to(driver_target)
            except OSError:
                self.skipTest("sin permisos para crear symlinks")
            inventory = collect_inventory(root)
        device = inventory["usb_devices"][0]
        self.assertEqual(device["driver"], None)
        self.assertEqual(device["interfaces"], [{"id": "1-1:1.0", "class": "03", "driver": "usbhid"}])

    def test_pci_driver_symlink_is_resolved(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            devices = root / "sys/bus/pci/devices"
            devices.mkdir(parents=True)
            node = devices / "0000_00_02.0"
            node.mkdir()
            (node / "vendor").write_text("0x8086", encoding="utf-8")
            (node / "device").write_text("0x1234", encoding="utf-8")
            (node / "class").write_text("0x030000", encoding="utf-8")
            driver_target = root / "bus/pci/drivers/i915"
            driver_target.mkdir(parents=True)
            try:
                (node / "driver").symlink_to(driver_target)
            except OSError:
                self.skipTest("sin permisos para crear symlinks")
            inventory = collect_inventory(root)
        device = inventory["pci_devices"][0]
        self.assertEqual(device["driver"], "i915")
        self.assertEqual(device["interfaces"], [])


class ReportTests(unittest.TestCase):
    def _report(self) -> dict:
        inventory = collect_inventory(FIXTURES / "sys-root")
        tests = inventory_results(inventory)
        return {
            "schema_version": 1,
            "project": "TapeOS",
            "tapeos_version": "2.5.0-alpha.2",
            "git_commit": "a" * 40,
            "edition": "free",
            "suite": "inventory",
            "timestamp_utc": "2026-12-30T12:00:00Z",
            "duration_ms": 4,
            "environment": {"kind": "qemu", "role": "guest", "firmware": "uefi", "kernel": "6.18.21-tapeos-free"},
            "device": public_inventory(inventory),
            "tests": tests,
            "summary": make_summary(tests),
        }

    def test_report_matches_schema_and_summary(self) -> None:
        validate_report(self._report())

    def test_summary_mismatch_is_rejected(self) -> None:
        report = self._report()
        report["summary"]["pass"] += 1
        with self.assertRaisesRegex(ValueError, "summary does not match"):
            validate_report(report)

    def test_invalid_timestamp_format_is_rejected(self) -> None:
        report = self._report()
        report["timestamp_utc"] = "ayer"
        with self.assertRaisesRegex(ValueError, "timestamp_utc"):
            validate_report(report)

    def test_impossible_timestamp_is_rejected(self) -> None:
        report = self._report()
        report["timestamp_utc"] = "2026-13-99T25:61:61Z"
        with self.assertRaisesRegex(ValueError, "fecha valida"):
            validate_report(report)

    def test_report_validator_cli_accepts_a_valid_report(self) -> None:
        report = self._report()
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "report.json"
            path.write_text(json.dumps(report), encoding="utf-8")
            self.assertEqual(validate_report_cli([str(path)]), 0)

    def test_schema_rejects_unredacted_serial_fields(self) -> None:
        report = self._report()
        report["device"]["serial"] = "DO_NOT_EXPORT_SERIAL"
        with self.assertRaisesRegex(ValueError, "Additional properties are not allowed"):
            validate_report(report)

    def test_contradictory_environment_is_rejected_by_schema(self) -> None:
        report = self._report()
        report["environment"] = {"kind": "qemu", "role": "host", "firmware": "uefi", "kernel": "6.18.21-tapeos-free"}
        with self.assertRaisesRegex(ValueError, "environment"):
            validate_report(report)


class ProvenanceTests(unittest.TestCase):
    def test_hypervisor_signature_triggers_warning(self) -> None:
        dmi = {"sys_vendor": "QEMU", "product_name": "Standard PC (Q35)", "board_name": None}
        warning = environment_provenance_warning("bare-metal", dmi)
        self.assertIsNotNone(warning)
        self.assertEqual(warning["id"], "environment.provenance")
        self.assertEqual(warning["status"], "WARN")

    def test_no_warning_for_matching_or_clean_environments(self) -> None:
        self.assertIsNone(environment_provenance_warning("qemu", {"sys_vendor": "QEMU"}))
        self.assertIsNone(environment_provenance_warning("host", {"sys_vendor": "Dell Inc."}))


class RunnerTests(unittest.TestCase):
    def _run(self, root: Path, extra: list[str] | None = None):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "report.json"
            code = runner.main([
                "--suite", "inventory",
                "--root", str(root),
                "--repo-root", str(HERE.parents[1]),
                "--edition", "free",
                "--output", str(output),
                *(extra or []),
            ])
            report = json.loads(output.read_text(encoding="utf-8"))
        return code, report

    def test_runner_writes_a_valid_report_with_derived_environment(self) -> None:
        code, report = self._run(FIXTURES / "sys-root", ["--environment", "qemu"])
        self.assertEqual(code, 0)
        validate_report(report)
        self.assertEqual(report["suite"], "inventory")
        self.assertEqual(report["environment"]["kind"], "qemu")
        self.assertEqual(report["environment"]["role"], "guest")
        self.assertEqual(report["environment"]["firmware"], "uefi")
        self.assertEqual(report["environment"]["kernel"], "6.18.21-tapeos-free")
        self.assertEqual(report["device"]["cpu"]["logical_cpus"], 1)
        self.assertRegex(report["git_commit"], r"^[0-9a-f]{40}$")

    def test_runner_without_validation_still_writes_report(self) -> None:
        code, report = self._run(FIXTURES / "sys-root", ["--environment", "qemu", "--no-validate"])
        self.assertEqual(code, 0)
        self.assertEqual(report["suite"], "inventory")

    def test_hypervisor_dmi_mismatch_produces_provenance_warning(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text("vendor_id : GenuineIntel\nmodel name : QEMU Virtual CPU\n", encoding="utf-8")
            (root / "sys").mkdir()
            dmi = root / "sys/class/dmi/id"
            dmi.mkdir(parents=True)
            (dmi / "sys_vendor").write_text("QEMU", encoding="utf-8")
            (dmi / "product_name").write_text("Standard PC (Q35 + ICH9, 2009)", encoding="utf-8")
            code, report = self._run(root, ["--environment", "bare-metal"])
        self.assertEqual(code, 0)
        provenance = [test for test in report["tests"] if test["id"] == "environment.provenance"]
        self.assertEqual(len(provenance), 1)
        self.assertEqual(provenance[0]["status"], "WARN")
        self.assertGreaterEqual(report["summary"]["warn"], 1)

    def test_contradictory_role_is_rejected(self) -> None:
        with mock.patch("sys.stderr"):
            with self.assertRaises(SystemExit) as raised:
                runner.parse_args(["--suite", "inventory", "--environment", "qemu", "--role", "host"])
        self.assertEqual(raised.exception.code, 2)

    def test_invalid_git_commit_flag_is_rejected(self) -> None:
        with mock.patch("sys.stderr"):
            with self.assertRaises(SystemExit) as raised:
                runner.parse_args(["--suite", "inventory", "--git-commit", "not-a-sha"])
        self.assertEqual(raised.exception.code, 2)

    def test_unknown_suite_is_rejected_without_running_commands(self) -> None:
        with mock.patch("sys.stderr"):
            with self.assertRaises(SystemExit) as raised:
                runner.parse_args(["--suite", "shell:cat /etc/shadow"])
        self.assertEqual(raised.exception.code, 2)


if __name__ == "__main__":
    unittest.main()
