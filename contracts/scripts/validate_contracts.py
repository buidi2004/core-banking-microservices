#!/usr/bin/env python3
"""Validate contracts/ (JSON Schema, OpenAPI YAML, shared testdata, golden fixtures)."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
CONTRACTS = ROOT / "contracts"


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def validate_json_schemas() -> int:
    files = sorted((CONTRACTS / "events").glob("*.schema.json"))
    if not files:
        fail("No event schemas found in contracts/events/")
    for path in files:
        data = json.loads(path.read_text(encoding="utf-8"))
        for key in ("$schema", "$id", "title"):
            if key not in data:
                fail(f"{path.name}: missing required key '{key}'")
    return len(files)


def validate_openapi() -> int:
    files = sorted((CONTRACTS / "openapi").glob("*.yaml"))
    if not files:
        fail("No OpenAPI specs found in contracts/openapi/")
    for path in files:
        spec = yaml.safe_load(path.read_text(encoding="utf-8"))
        if not isinstance(spec, dict) or not str(spec.get("openapi", "")).startswith("3.0"):
            fail(f"{path.name}: must declare openapi 3.0.x")
        if "paths" not in spec or not spec["paths"]:
            fail(f"{path.name}: missing paths")
    return len(files)


def validate_testdata_and_golden() -> tuple[int, int]:
    testdata_files = sorted((CONTRACTS / "testdata").rglob("*.json"))
    golden_files = sorted((CONTRACTS / "golden").rglob("*.json"))
    for path in testdata_files + golden_files:
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, (dict, list)):
            fail(f"{path}: unexpected root JSON type")
    return len(testdata_files), len(golden_files)


def optional_strict_validation() -> None:
    try:
        import jsonschema  # type: ignore
    except ImportError:
        return
    for path in sorted((CONTRACTS / "events").glob("*.schema.json")):
        schema = json.loads(path.read_text(encoding="utf-8"))
        jsonschema.Draft202012Validator.check_schema(schema)


def validate_proto_sync() -> None:
    pairs = [
        (
            CONTRACTS / "proto" / "risk" / "v1" / "risk.proto",
            ROOT / "backend" / "services" / "payment-service" / "src" / "main" / "proto" / "risk" / "v1" / "risk.proto",
            "payment-service risk.proto",
        ),
        (
            CONTRACTS / "proto" / "ekyc" / "v1" / "ekyc_inference.proto",
            ROOT / "backend" / "services" / "ekyc-service" / "src" / "main" / "proto" / "ekyc" / "v1" / "ekyc_inference.proto",
            "ekyc-service ekyc_inference.proto",
        ),
        (
            CONTRACTS / "proto" / "card" / "v1" / "card.proto",
            ROOT / "backend" / "services" / "card-auth-switch" / "proto" / "card" / "v1" / "card.proto",
            "card-auth-switch card.proto",
        ),
        (
            CONTRACTS / "proto" / "card" / "v1" / "switch.proto",
            ROOT / "backend" / "services" / "card-auth-switch" / "proto" / "card" / "v1" / "switch.proto",
            "card-auth-switch switch.proto",
        ),
    ]
    for src, dst, label in pairs:
        if dst.exists() and src.read_text(encoding="utf-8") != dst.read_text(encoding="utf-8"):
            fail(f"{label} is out of sync with {src.relative_to(ROOT)}")


def main() -> None:
    n_schemas = validate_json_schemas()
    n_openapi = validate_openapi()
    n_test, n_golden = validate_testdata_and_golden()
    validate_proto_sync()
    optional_strict_validation()
    print(
        f"Contracts valid: {n_schemas} event schemas, {n_openapi} OpenAPI specs, "
        f"{n_test} testdata files, {n_golden} golden files."
    )


if __name__ == "__main__":
    main()
