from __future__ import annotations

import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import runner
from inventory import collect_inventory, inventory_results
from report import main as validate_report_cli, make_summary, validate_report


FIXTURES = Path(__file__).resolve().parent / "fixtures"


class InventoryTests(unittest.TestCase):
    def test_collects_anonymized_cpu_pci_usb_and_dmi_fixtures(self) -> None:
        inventory = collect_inventory(FIXTURES / "sys-root")
        self.assertEqual(inventory["cpu"]["vendor"], "GenuineIntel")
        self.assertEqual(inventory["cpu"]["model"], "Example CPU 1000")
        self.assertEqual(inventory["cpu"]["flags"], ["aes", "sse4_2"])
        self.assertEqual(inventory["pci_devices"][0]["id"], "0000_00_02.0")
        self.assertEqual(inventory["pci_devices"][0]["vendor_id"], "0x8086")
        self.assertEqual(inventory["usb_devices"][0]["device_id"], "5678")
        self.assertEqual(inventory["usb_devices"][0]["product"], "USB Test Device ([REDACTED])")
        self.assertEqual(inventory["dmi"]["product_name"], "TapeOS Test System")
        self.assertEqual(inventory["dmi"]["board_name"], "HVL Fixture Board ([REDACTED])")
        serialized = json.dumps(inventory)
        self.assertNotIn("DO_NOT_EXPORT_SERIAL", serialized)
        self.assertNotIn("11111111-2222-3333-4444-555555555555", serialized)
        self.assertNotIn("02:00:00:00:00:01", serialized)
        self.assertTrue(inventory["serials_redacted"])
        self.assertTrue(inventory["mac_addresses_redacted"])

    def test_missing_sysfs_fields_are_optional_and_not_a_pass_claim(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "proc").mkdir()
            (root / "proc/cpuinfo").write_text("vendor_id : GenuineIntel\nmodel name : Unknown CPU\n", encoding="utf-8")
            inventory = collect_inventory(root)
        statuses = {result["id"]: result["status"] for result in inventory_results(inventory)}
        self.assertEqual(statuses["inventory.cpu"], "PASS")
        self.assertEqual(statuses["inventory.pci"], "WARN")
        self.assertEqual(statuses["inventory.usb"], "WARN")
        self.assertEqual(statuses["inventory.dmi"], "WARN")

    def test_cpu_source_missing_is_error(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            results = inventory_results(collect_inventory(temporary))
        cpu = next(result for result in results if result["id"] == "inventory.cpu")
        self.assertEqual(cpu["status"], "ERROR")


class ReportTests(unittest.TestCase):
    def _report(self) -> dict:
        return {
            "schema_version": 1,
            "project": "TapeOS",
            "tapeos_version": "2.5.0-alpha.1",
            "git_commit": "a" * 40,
            "edition": "free",
            "suite": "inventory",
            "timestamp_utc": "2026-12-30T12:00:00Z",
            "duration_ms": 4,
            "environment": {"kind": "qemu", "role": "guest", "firmware": "uefi", "kernel": "6.18.21-tapeos-free"},
            "device": collect_inventory(FIXTURES / "sys-root"),
            "tests": inventory_results(collect_inventory(FIXTURES / "sys-root")),
            "summary": {},
        }

    def test_report_matches_schema_and_summary(self) -> None:
        report = self._report()
        report["summary"] = make_summary(report["tests"])
        validate_report(report)

    def test_summary_mismatch_is_rejected(self) -> None:
        report = self._report()
        report["summary"] = make_summary(report["tests"])
        report["summary"]["pass"] += 1
        with self.assertRaisesRegex(ValueError, "summary does not match"):
            validate_report(report)

    def test_report_validator_cli_accepts_a_valid_report(self) -> None:
        report = self._report()
        report["summary"] = make_summary(report["tests"])
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "report.json"
            path.write_text(json.dumps(report), encoding="utf-8")
            self.assertEqual(validate_report_cli([str(path)]), 0)

    def test_schema_rejects_unredacted_serial_fields(self) -> None:
        report = self._report()
        report["summary"] = make_summary(report["tests"])
        report["device"]["serial"] = "DO_NOT_EXPORT_SERIAL"
        with self.assertRaisesRegex(ValueError, "Additional properties are not allowed"):
            validate_report(report)


class RunnerTests(unittest.TestCase):
    def test_runner_writes_a_valid_report(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "report.json"
            code = runner.main([
                "--suite", "inventory",
                "--root", str(FIXTURES / "sys-root"),
                "--repo-root", str(Path(__file__).resolve().parents[2]),
                "--edition", "free",
                "--environment", "qemu",
                "--firmware", "uefi",
                "--output", str(output),
            ])
            self.assertEqual(code, 0)
            report = json.loads(output.read_text(encoding="utf-8"))
            validate_report(report)
            self.assertEqual(report["suite"], "inventory")

    def test_unknown_suite_is_rejected_without_running_commands(self) -> None:
        with mock.patch("sys.stderr"):
            with self.assertRaises(SystemExit) as raised:
                runner.parse_args(["--suite", "shell:cat /etc/shadow"])
        self.assertEqual(raised.exception.code, 2)


if __name__ == "__main__":
    unittest.main()
