#!/usr/bin/env python3
"""Run allowlisted TapeOS Hardware Validation Lab suites."""

from __future__ import annotations

import argparse
import json
import os
import platform
import re
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from inventory import (
    collect_inventory,
    environment_provenance_warning,
    inventory_results,
    public_inventory,
)
from report import make_summary, validate_report, write_report


ROOT = Path(__file__).resolve().parents[2]
ALLOWED_SUITES = {"inventory"}
_GIT_COMMIT_RE = re.compile(r"[0-9a-f]{40}(?:[0-9a-f]{24})?")
_ENVIRONMENT_ROLES = {
    "host": ("host",),
    "bare-metal": ("host",),
    "qemu": ("guest",),
    "vm": ("guest",),
    "container": ("guest",),
}


def _version(repo_root: Path) -> str:
    try:
        data = json.loads((repo_root / "version.json").read_text(encoding="utf-8"))
        value = data.get("version")
        return value if isinstance(value, str) and value else "unknown"
    except (OSError, json.JSONDecodeError):
        return "unknown"


def _commit(repo_root: Path) -> str | None:
    try:
        result = subprocess.run(
            ["git", "-C", str(repo_root), "rev-parse", "HEAD"],
            capture_output=True,
            check=False,
            text=True,
            timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    commit = result.stdout.strip()
    if result.returncode != 0 or not _GIT_COMMIT_RE.fullmatch(commit):
        return None
    return commit


def _git_commit(repo_root: Path, override: str | None) -> str | None:
    if override:
        return override
    commit = _commit(repo_root)
    if commit is not None:
        return commit
    env = os.environ.get("TAPEOS_GIT_COMMIT", "").strip()
    return env if _GIT_COMMIT_RE.fullmatch(env) else None


def _is_host_root(root: Path) -> bool:
    return str(root.resolve()) == "/"


def _kernel(root: Path, override: str | None) -> str:
    if override:
        return override
    osrelease = root / "proc/sys/kernel/osrelease"
    try:
        value = osrelease.read_text(encoding="utf-8", errors="replace").strip()
        if value:
            return value
    except OSError:
        pass
    # Solo se acepta el kernel del host si se sondea la raíz real de un Linux.
    if _is_host_root(root) and platform.system() == "Linux":
        return platform.release() or "unknown"
    return "unknown"


def _firmware(root: Path, override: str | None) -> str:
    if override in ("bios", "uefi"):
        return override
    if (root / "sys/firmware/efi").is_dir():
        return "uefi"
    if (root / "sys/firmware").is_dir():
        return "bios"
    return "unknown"


def build_report(args: argparse.Namespace) -> dict[str, Any]:
    started = time.monotonic()
    inventory = collect_inventory(args.root)
    tests = inventory_results(inventory)
    provenance = environment_provenance_warning(args.environment, inventory["dmi"])
    if provenance is not None:
        tests.append(provenance)
    duration_ms = max(0, int((time.monotonic() - started) * 1000))
    return {
        "schema_version": 1,
        "project": "TapeOS",
        "tapeos_version": _version(args.repo_root),
        "git_commit": _git_commit(args.repo_root, args.git_commit),
        "edition": args.edition,
        "suite": args.suite,
        "timestamp_utc": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "duration_ms": duration_ms,
        "environment": {
            "kind": args.environment,
            "role": args.role,
            "firmware": _firmware(args.root, args.firmware),
            "kernel": _kernel(args.root, args.kernel),
        },
        "device": public_inventory(inventory),
        "tests": tests,
        "summary": make_summary(tests),
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", required=True, help="Nombre de una suite permitida (por ahora: inventory)")
    parser.add_argument("--edition", choices=("free", "full", "unknown"), default="unknown")
    parser.add_argument(
        "--environment",
        choices=("host", "qemu", "vm", "container", "bare-metal"),
        default="host",
        help="Entorno del sistema probado",
    )
    parser.add_argument("--role", choices=("host", "guest"), default=None, help="Rol del sistema probado; se deriva del entorno")
    parser.add_argument("--firmware", choices=("bios", "uefi", "unknown"), default=None, help="Firmware; se infiere de /sys/firmware")
    parser.add_argument("--kernel", help="Sobrescribe la versión de kernel detectada")
    parser.add_argument("--root", type=Path, default=Path("/"), help="Raíz Linux para leer /proc y /sys")
    parser.add_argument("--repo-root", type=Path, default=ROOT, help="Raíz del repositorio para versión y commit")
    parser.add_argument("--git-commit", help="Sobrescribe el commit Git del informe (40 o 64 hex)")
    parser.add_argument("--output", default="hvl-report.json", help="Ruta JSON de salida, o - para stdout")
    parser.add_argument("--no-validate", action="store_true", help="Omitir la validación JSON Schema (permite ejecutar sin jsonschema)")
    args = parser.parse_args(argv)
    if args.suite not in ALLOWED_SUITES:
        parser.error(f"suite no permitida: {args.suite!r}; permitidas: {', '.join(sorted(ALLOWED_SUITES))}")
    if args.role is None:
        args.role = _ENVIRONMENT_ROLES[args.environment][0]
    elif args.role not in _ENVIRONMENT_ROLES[args.environment]:
        parser.error(
            f"rol {args.role!r} incompatible con entorno {args.environment!r}; "
            f"permitidos: {', '.join(_ENVIRONMENT_ROLES[args.environment])}"
        )
    if args.git_commit is not None and not _GIT_COMMIT_RE.fullmatch(args.git_commit):
        parser.error("--git-commit debe ser un SHA Git de 40 o 64 caracteres hexadecimales")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        report = build_report(args)
        if not args.no_validate:
            validate_report(report)
        if args.output == "-":
            print(json.dumps(report, indent=2, sort_keys=True))
        else:
            write_report(report, args.output)
            print(f"HVL report: {args.output}")
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"HVL ERROR: {error}", file=sys.stderr)
        return 2
    return 1 if report["summary"]["fail"] or report["summary"]["error"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
