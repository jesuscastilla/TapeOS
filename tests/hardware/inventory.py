"""Read a privacy-conscious hardware inventory from a Linux filesystem root."""

from __future__ import annotations

import os
import re
from pathlib import Path
from typing import Any

_MAC_RE = re.compile(r"(?<![0-9a-f])(?:[0-9a-f]{2}[:-]){5}[0-9a-f]{2}(?![0-9a-f])", re.IGNORECASE)
_UUID_RE = re.compile(r"(?<![0-9a-f])[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}(?![0-9a-f])", re.IGNORECASE)


def _read_text(path: Path) -> str | None:
    try:
        value = path.read_text(encoding="utf-8", errors="replace").strip()
    except (OSError, ValueError):
        return None
    if not value:
        return None
    value = _MAC_RE.sub("[REDACTED]", value)
    value = _UUID_RE.sub("[REDACTED]", value)
    return value


def _cpu_info(path: Path) -> dict[str, Any]:
    info: dict[str, str] = {}
    for line in (_read_text(path) or "").splitlines():
        key, separator, value = line.partition(":")
        if separator and key.strip() not in info:
            info[key.strip()] = value.strip()
    flags = sorted(set(info.get("flags", "").split()))
    return {
        "vendor": info.get("vendor_id"),
        "model": info.get("model name"),
        "family": info.get("cpu family"),
        "model_number": info.get("model"),
        "stepping": info.get("stepping"),
        "microcode": info.get("microcode"),
        "flags": flags,
    }


def _driver_name(device_path: Path) -> str | None:
    driver = device_path / "driver"
    try:
        if driver.is_symlink():
            return Path(os.readlink(driver)).name or None
    except OSError:
        return None
    return None


def _bus_devices(directory: Path, usb: bool) -> list[dict[str, Any]]:
    devices: list[dict[str, Any]] = []
    if not directory.is_dir():
        return devices

    keys = {
        "vendor_id": "idVendor" if usb else "vendor",
        "device_id": "idProduct" if usb else "device",
        "class": "bDeviceClass" if usb else "class",
    }
    try:
        children = sorted(directory.iterdir(), key=lambda item: item.name)
    except OSError:
        return devices

    for child in children:
        if not child.is_dir():
            continue
        values = {output: _read_text(child / filename) for output, filename in keys.items()}
        # Ignore USB interface entries and malformed nodes; they have no vendor/product pair.
        if not values["vendor_id"] or not values["device_id"]:
            continue
        devices.append({
            "id": child.name,
            **values,
            "driver": _driver_name(child),
            "manufacturer": _read_text(child / "manufacturer") if usb else None,
            "product": _read_text(child / "product") if usb else None,
        })
    return devices


def _dmi(root: Path) -> dict[str, str | None]:
    base = root / "sys/class/dmi/id"
    names = {
        "sys_vendor": "sys_vendor",
        "product_name": "product_name",
        "board_name": "board_name",
        "bios_vendor": "bios_vendor",
        "bios_version": "bios_version",
        "bios_date": "bios_date",
    }
    # Serial-number, UUID and board-asset-tag fields are intentionally never read.
    return {key: _read_text(base / filename) for key, filename in names.items()}


def collect_inventory(root: str | Path = "/") -> dict[str, Any]:
    """Collect CPU, PCI, USB and DMI fields beneath root (``/`` on the target)."""
    root = Path(root)
    return {
        "cpu": _cpu_info(root / "proc/cpuinfo"),
        "pci_devices": _bus_devices(root / "sys/bus/pci/devices", usb=False),
        "usb_devices": _bus_devices(root / "sys/bus/usb/devices", usb=True),
        "dmi": _dmi(root),
        "serials_redacted": True,
        "mac_addresses_redacted": True,
    }


def inventory_results(inventory: dict[str, Any]) -> list[dict[str, Any]]:
    """Return one status per inventory source without claiming compatibility."""
    cpu = inventory["cpu"]
    results: list[dict[str, Any]] = []
    if cpu["model"] or cpu["vendor"]:
        results.append(_result("inventory.cpu", "PASS", "CPU data collected", "proc/cpuinfo"))
    else:
        results.append(_result("inventory.cpu", "ERROR", "CPU data is unavailable", "proc/cpuinfo"))

    for bus, name in (("pci", "pci_devices"), ("usb", "usb_devices")):
        path = f"sys/bus/{bus}/devices"
        devices = inventory[name]
        if devices:
            message = f"Collected {len(devices)} device(s)"
            status = "PASS"
        else:
            message = "No devices found or source is unavailable; this is inventory only"
            status = "WARN"
        results.append(_result(f"inventory.{bus}", status, message, path))

    dmi_values = [value for value in inventory["dmi"].values() if value]
    if dmi_values:
        results.append(_result("inventory.dmi", "PASS", "Available DMI fields collected", "sys/class/dmi/id"))
    else:
        results.append(_result("inventory.dmi", "WARN", "DMI data is unavailable", "sys/class/dmi/id"))
    return results


def _result(test_id: str, status: str, message: str, evidence: str) -> dict[str, Any]:
    return {"id": test_id, "status": status, "duration_ms": 0, "message": message, "evidence": [evidence]}
