"""Read a privacy-conscious hardware inventory from a Linux filesystem root."""

from __future__ import annotations

import os
import re
import time
from pathlib import Path
from typing import Any

_MAC_RE = re.compile(r"(?<![0-9a-f])(?:[0-9a-f]{2}[:-]){5}[0-9a-f]{2}(?![0-9a-f])", re.IGNORECASE)
_UUID_RE = re.compile(r"(?<![0-9a-f])[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}(?![0-9a-f])", re.IGNORECASE)
_DOTTED_MAC_RE = re.compile(r"(?<![0-9a-f])[0-9a-f]{4}(?:\.[0-9a-f]{4}){2}(?![0-9a-f])", re.IGNORECASE)
_LONG_HEX_RE = re.compile(r"(?<![0-9a-f])[0-9a-f]{12,}(?![0-9a-f])", re.IGNORECASE)
_HEX_ID_RE = re.compile(r"^[0-9a-f]{1,8}$")

SOURCE_OK = "ok"
SOURCE_MISSING = "missing"
SOURCE_UNREADABLE = "unreadable"

# Firmas de hipervisor usadas para contrastar la procedencia auto-declarada.
_HYPERVISOR_SIGNATURES = (
    "QEMU", "KVM", "BOCHS", "VMWARE", "VIRTUALBOX", "OVMF", "SEABIOS",
    "XEN", "HYPER-V", "MICROSOFT CORPORATION VIRTUAL",
)


def _redact(value: str) -> str:
    value = _MAC_RE.sub("[REDACTED]", value)
    value = _UUID_RE.sub("[REDACTED]", value)
    value = _DOTTED_MAC_RE.sub("[REDACTED]", value)
    value = _LONG_HEX_RE.sub("[REDACTED]", value)
    return value


def _read_text(path: Path, redact: bool = True) -> str | None:
    try:
        value = path.read_text(encoding="utf-8", errors="replace").strip()
    except (OSError, ValueError):
        return None
    if not value:
        return None
    return _redact(value) if redact else value


def _normalize_hex(value: str | None) -> str | None:
    """Normaliza IDs hex de sysfs ('0x8086' -> '8086'); None si no es hex."""
    if value is None:
        return None
    normalized = value.strip().lower()
    if normalized.startswith("0x"):
        normalized = normalized[2:]
    return normalized if _HEX_ID_RE.match(normalized) else None


def _file_state(path: Path) -> str:
    if not path.exists():
        return SOURCE_MISSING
    try:
        with path.open("r", encoding="utf-8", errors="replace") as handle:
            if not handle.read(1):
                return SOURCE_MISSING
    except OSError:
        return SOURCE_UNREADABLE
    return SOURCE_OK


def _dir_state(path: Path) -> str:
    if not path.exists():
        return SOURCE_MISSING
    try:
        if not path.is_dir():
            return SOURCE_UNREADABLE
        with os.scandir(path) as iterator:
            next(iterator, None)
    except OSError:
        return SOURCE_UNREADABLE
    return SOURCE_OK


def collect_sources(root: str | Path = "/") -> dict[str, str]:
    """Estado de cada fuente (ok/missing/unreadable) sin recolectar datos."""
    root = Path(root)
    return {
        "sys": _dir_state(root / "sys"),
        "cpu": _file_state(root / "proc/cpuinfo"),
        "pci": _dir_state(root / "sys/bus/pci/devices"),
        "usb": _dir_state(root / "sys/bus/usb/devices"),
        "dmi": _dir_state(root / "sys/class/dmi/id"),
    }


def _cpu_info(path: Path) -> dict[str, Any]:
    """Lee /proc/cpuinfo en crudo (sin redacción: microcode/IDs no son textos descriptivos)."""
    try:
        raw = path.read_text(encoding="utf-8", errors="replace")
    except (OSError, ValueError):
        raw = ""
    info: dict[str, str] = {}
    logical_cpus = 0
    for line in raw.splitlines():
        key, separator, value = line.partition(":")
        if not separator:
            continue
        key = key.strip()
        value = value.strip()
        if key == "processor":
            logical_cpus += 1
        elif key not in info:
            info[key] = value
    flags = sorted(set(info.get("flags", "").split()))
    return {
        "vendor": info.get("vendor_id"),
        "model": info.get("model name"),
        "family": info.get("cpu family"),
        "model_number": info.get("model"),
        "stepping": info.get("stepping"),
        "microcode": info.get("microcode"),
        "flags": flags,
        "logical_cpus": logical_cpus or None,
    }


def _driver_name(device_path: Path) -> str | None:
    driver = device_path / "driver"
    try:
        if driver.is_symlink():
            return Path(os.readlink(driver)).name or None
    except OSError:
        return None
    return None


def _usb_interfaces(children: list[Path], device_name: str) -> list[dict[str, Any]]:
    """Clases y drivers funcionales de las interfaces <device>:<cfg>.<iface> de un dispositivo USB."""
    interfaces: list[dict[str, Any]] = []
    prefix = device_name + ":"
    for child in children:
        if not child.name.startswith(prefix) or not child.is_dir():
            continue
        class_id = _normalize_hex(_read_text(child / "bInterfaceClass"))
        driver = _driver_name(child)
        if class_id is None and driver is None:
            continue
        interfaces.append({"id": child.name, "class": class_id, "driver": driver})
    interfaces.sort(key=lambda entry: entry["id"])
    return interfaces


def _bus_devices(directory: Path, usb: bool) -> tuple[list[dict[str, Any]], int]:
    """Devuelve (dispositivos, nodos_de_dispositivo_descartados)."""
    devices: list[dict[str, Any]] = []
    skipped = 0
    if not directory.is_dir():
        return devices, skipped

    keys = {
        "vendor_id": "idVendor" if usb else "vendor",
        "device_id": "idProduct" if usb else "device",
        "class": "bDeviceClass" if usb else "class",
    }
    try:
        children = sorted(directory.iterdir(), key=lambda item: item.name)
    except OSError:
        return devices, skipped

    for child in children:
        if not child.is_dir():
            continue
        if usb and ":" in child.name:
            continue  # Interfaces USB; se recogen por dispositivo en _usb_interfaces.
        values = {output: _normalize_hex(_read_text(child / filename)) for output, filename in keys.items()}
        if not values["vendor_id"] or not values["device_id"]:
            # Nodo de dispositivo sin IDs legibles: se contabiliza, nunca se silencia.
            skipped += 1
            continue
        device: dict[str, Any] = {
            "id": child.name,
            **values,
            # En USB el symlink 'driver' del nodo apunta al driver genérico 'usb';
            # los drivers funcionales cuelgan de las interfaces.
            "driver": None if usb else _driver_name(child),
            "manufacturer": _read_text(child / "manufacturer") if usb else None,
            "product": _read_text(child / "product") if usb else None,
        }
        device["interfaces"] = _usb_interfaces(children, child.name) if usb else []
        devices.append(device)
    return devices, skipped


def _dmi(root: Path) -> dict[str, str | None]:
    base = root / "sys/class/dmi/id"
    names = {
        "sys_vendor": "sys_vendor",
        "product_name": "product_name",
        "board_name": "board_name",
        "bios_vendor": "bios_vendor",
        "bios_version": "bios_version",
        "bios_date": "bios_date",
        "chassis_type": "chassis_type",
    }
    # Serial-number, UUID and board-asset-tag fields are intentionally never read.
    return {key: _read_text(base / filename) for key, filename in names.items()}


def collect_inventory(root: str | Path = "/", redact: bool = True) -> dict[str, Any]:
    """Recopila CPU, PCI, USB y DMI bajo root. Las claves '_*' son privadas de recolección."""
    root = Path(root)

    started = time.monotonic()
    cpu = _cpu_info(root / "proc/cpuinfo")
    cpu_ms = int((time.monotonic() - started) * 1000)

    started = time.monotonic()
    pci_devices, pci_skipped = _bus_devices(root / "sys/bus/pci/devices", usb=False)
    pci_ms = int((time.monotonic() - started) * 1000)

    started = time.monotonic()
    usb_devices, usb_skipped = _bus_devices(root / "sys/bus/usb/devices", usb=True)
    usb_ms = int((time.monotonic() - started) * 1000)

    started = time.monotonic()
    dmi = _dmi(root)
    dmi_ms = int((time.monotonic() - started) * 1000)

    return {
        "cpu": cpu,
        "pci_devices": pci_devices,
        "usb_devices": usb_devices,
        "dmi": dmi,
        "serials_redacted": redact,
        "mac_addresses_redacted": redact,
        "_sources": collect_sources(root),
        "_skipped": {"pci": pci_skipped, "usb": usb_skipped},
        "_durations": {"cpu": cpu_ms, "pci": pci_ms, "usb": usb_ms, "dmi": dmi_ms},
    }


def public_inventory(inventory: dict[str, Any]) -> dict[str, Any]:
    """Vista del inventario sin las claves privadas '_*' (lista para el informe)."""
    return {key: value for key, value in inventory.items() if not key.startswith("_")}


def inventory_results(inventory: dict[str, Any]) -> list[dict[str, Any]]:
    """Un estado por fuente de inventario, sin declarar compatibilidad funcional."""
    sources = inventory.get("_sources", {})
    skipped = inventory.get("_skipped", {})
    durations = inventory.get("_durations", {})
    sys_ok = sources.get("sys") == SOURCE_OK
    results: list[dict[str, Any]] = []

    cpu = inventory["cpu"]
    cpu_state = sources.get("cpu", SOURCE_OK)
    if cpu["model"] or cpu["vendor"]:
        results.append(_result("inventory.cpu", "PASS", "CPU data collected", "proc/cpuinfo", durations.get("cpu", 0)))
    elif cpu_state != SOURCE_OK:
        results.append(_result("inventory.cpu", "ERROR", f"CPU data is unavailable ({cpu_state})", "", durations.get("cpu", 0)))
    else:
        results.append(_result(
            "inventory.cpu",
            "UNSUPPORTED",
            "CPU source readable but no x86_64 fields found (non-x86 or unsupported platform)",
            "proc/cpuinfo",
            durations.get("cpu", 0),
        ))

    for bus, name in (("pci", "pci_devices"), ("usb", "usb_devices")):
        source_path = f"sys/bus/{bus}/devices"
        state = sources.get(bus, SOURCE_OK)
        devices = inventory[name]
        if devices:
            count = len(devices)
            skipped_count = skipped.get(bus, 0)
            if skipped_count:
                message = f"Collected {count} device(s); {skipped_count} node(s) skipped (missing vendor/device)"
                status = "WARN"
            else:
                message = f"Collected {count} device(s)"
                status = "PASS"
            evidence = source_path
        elif skipped.get(bus, 0):
            message = f"0 device(s) collected; {skipped.get(bus, 0)} node(s) skipped (missing vendor/device)"
            status = "WARN"
            evidence = source_path
        elif state == SOURCE_UNREADABLE:
            message = f"{bus.upper()} source unavailable (unreadable)"
            status = "ERROR"
            evidence = ""
        elif state == SOURCE_MISSING and sys_ok:
            message = f"source path missing under mounted /sys ({source_path})"
            status = "WARN"
            evidence = ""
        elif state == SOURCE_MISSING:
            message = f"{bus.upper()} source unavailable (no /sys under root)"
            status = "ERROR"
            evidence = ""
        else:
            message = "0 devices found"
            status = "WARN"
            evidence = source_path
        results.append(_result(f"inventory.{bus}", status, message, evidence, durations.get(bus, 0)))

    dmi_values = [value for value in inventory["dmi"].values() if value]
    dmi_state = sources.get("dmi", SOURCE_OK)
    if dmi_values:
        results.append(_result("inventory.dmi", "PASS", "Available DMI fields collected", "sys/class/dmi/id", durations.get("dmi", 0)))
    elif dmi_state == SOURCE_UNREADABLE:
        results.append(_result("inventory.dmi", "ERROR", "DMI data is unavailable (unreadable)", "", durations.get("dmi", 0)))
    elif dmi_state == SOURCE_MISSING and sys_ok:
        results.append(_result("inventory.dmi", "WARN", "source path missing under mounted /sys (sys/class/dmi/id)", "", durations.get("dmi", 0)))
    elif dmi_state == SOURCE_MISSING:
        results.append(_result("inventory.dmi", "ERROR", "DMI data is unavailable (no /sys under root)", "", durations.get("dmi", 0)))
    else:
        results.append(_result("inventory.dmi", "WARN", "DMI data is unavailable", "sys/class/dmi/id", durations.get("dmi", 0)))
    return results


def environment_provenance_warning(environment: str, dmi: dict[str, str | None]) -> dict[str, Any] | None:
    """WARN si el entorno declarado (host/bare-metal) contradice una firma de hipervisor en DMI."""
    if environment not in ("host", "bare-metal"):
        return None
    joined = " ".join(value for value in dmi.values() if value).upper()
    for signature in _HYPERVISOR_SIGNATURES:
        if signature in joined:
            return _result(
                "environment.provenance",
                "WARN",
                f"DMI indicates a hypervisor ({signature}) while environment claims {environment}",
                "sys/class/dmi/id",
                0,
            )
    return None


def _result(test_id: str, status: str, message: str, evidence: str, duration_ms: int = 0) -> dict[str, Any]:
    return {
        "id": test_id,
        "status": status,
        "duration_ms": duration_ms,
        "message": message,
        "evidence": [evidence] if evidence else [],
    }
