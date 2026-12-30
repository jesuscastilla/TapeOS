#!/usr/bin/env python3
"""Run allowlisted TapeOS Hardware Validation Lab suites."""

from __future__ import annotations

import argparse
import json
import platform
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from inventory import collect_inventory, inventory_results
from report import make_summary, validate_report, write_report


ROOT = Path(__file__).resolve().parents[2]
ALLOWED_SUITES = {"inventory"}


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
    return commit if result.returncode == 0 and len(commit) == 40 else None


def build_report(args: argparse.Namespace) -> dict[str, Any]:
    started = time.monotonic()
    inventory = collect_inventory(args.root)
    tests = inventory_results(inventory)
    duration_ms = max(0, int((time.monotonic() - started) * 1000))
    return {
        "schema_version": 1,
        "project": "TapeOS",
        "tapeos_version": _version(args.repo_root),
        "git_commit": _commit(args.repo_root),
        "edition": args.edition,
        "suite": args.suite,
        "timestamp_utc": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "duration_ms": duration_ms,
        "environment": {
            "kind": args.environment,
            "role": args.role,
            "firmware": args.firmware,
            "kernel": args.kernel or platform.release() or "unknown",
        },
        "device": inventory,
        "tests": tests,
        "summary": make_summary(tests),
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", required=True, help="Nombre de una suite permitida (por ahora: inventory)")
    parser.add_argument("--edition", choices=("free", "full", "unknown"), default="unknown")
    parser.add_argument("--environment", choices=("host", "qemu", "bare-metal"), default="host")
    parser.add_argument("--role", choices=("host", "guest"), default="host")
    parser.add_argument("--firmware", choices=("bios", "uefi", "unknown"), default="unknown")
    parser.add_argument("--kernel", help="Sobrescribe la versión de kernel detectada")
    parser.add_argument("--root", type=Path, default=Path("/"), help="Raíz Linux para leer /proc y /sys")
    parser.add_argument("--repo-root", type=Path, default=ROOT, help="Raíz del repositorio para versión y commit")
    parser.add_argument("--output", default="hvl-report.json", help="Ruta JSON de salida, o - para stdout")
    args = parser.parse_args(argv)
    if args.suite not in ALLOWED_SUITES:
        parser.error(f"suite no permitida: {args.suite!r}; permitidas: {', '.join(sorted(ALLOWED_SUITES))}")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        report = build_report(args)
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
