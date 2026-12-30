"""HVL report construction and JSON Schema validation."""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path
from typing import Any


STATUS_KEYS = {
    "PASS": "pass",
    "FAIL": "fail",
    "WARN": "warn",
    "SKIP": "skip",
    "UNSUPPORTED": "unsupported",
    "ERROR": "error",
}
DEFAULT_SCHEMA = Path(__file__).resolve().parent / "schemas/hardware-report.schema.json"


def _validator(schema: dict[str, Any]):
    """Construye el validador JSON Schema 2020-12 con import diferido de jsonschema."""
    try:
        from jsonschema import Draft202012Validator
        from jsonschema.exceptions import SchemaError
    except ImportError as error:
        raise ValueError(
            "jsonschema no esta instalado; instala tests/hardware/requirements.txt "
            "o ejecuta el runner con --no-validate"
        ) from error
    try:
        return Draft202012Validator(schema)
    except SchemaError as error:
        raise ValueError(f"JSON Schema invalido: {error.message}") from error


def make_summary(tests: list[dict[str, Any]]) -> dict[str, int]:
    counts = Counter(test["status"] for test in tests)
    return {key: counts[status] for status, key in STATUS_KEYS.items()}


def validate_report(report: dict[str, Any], schema_path: str | Path = DEFAULT_SCHEMA) -> None:
    """Lanza ValueError si el informe no cumple el schema, la fecha o los contadores."""
    schema = json.loads(Path(schema_path).read_text(encoding="utf-8"))
    validator = _validator(schema)
    errors = sorted(validator.iter_errors(report), key=lambda error: (list(error.absolute_path), error.message))
    if errors:
        details = "; ".join(
            f"{'.'.join(str(part) for part in error.absolute_path) or '<root>'}: {error.message}"
            for error in errors
        )
        raise ValueError(f"HVL report does not match JSON Schema: {details}")
    timestamp = report.get("timestamp_utc")
    try:
        datetime.fromisoformat(str(timestamp).replace("Z", "+00:00"))
    except (TypeError, ValueError):
        raise ValueError(f"HVL report timestamp_utc no es una fecha valida: {timestamp!r}")
    expected = make_summary(report["tests"])
    if report["summary"] != expected:
        raise ValueError(f"HVL report summary does not match test results: expected {expected}")


def write_report(report: dict[str, Any], output: str | Path) -> None:
    Path(output).write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Valida un informe HVL contra JSON Schema y sus contadores.")
    parser.add_argument("report", type=Path, help="Informe JSON que se va a validar")
    args = parser.parse_args(argv)
    try:
        data = json.loads(args.report.read_text(encoding="utf-8"))
        validate_report(data)
    except (OSError, json.JSONDecodeError, ValueError) as error:
        print(f"HVL INVALID: {error}", file=sys.stderr)
        return 2
    print(f"HVL VALID: {args.report}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
