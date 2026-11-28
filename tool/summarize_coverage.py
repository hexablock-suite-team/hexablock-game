#!/usr/bin/env python3
"""Informational line-coverage summary for HexaBlock Suite (ADR-0004).

Reads Dart VM JSON coverage files produced by `dart test --coverage=<dir>`
(and/or `lcov.info` produced by `flutter test --coverage`) and prints a
Markdown summary table grouped by Clean Architecture layer.

Always exits 0: coverage is informational with no hard percentage gate.
"""

from __future__ import annotations

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

PUBSPEC_NAME_RE = re.compile(r"^\s*name\s*:\s*([A-Za-z0-9_]+)\s*$", re.MULTILINE)


def read_package_name(repo_root: Path) -> str:
    pubspec = repo_root / "pubspec.yaml"
    if pubspec.is_file():
        match = PUBSPEC_NAME_RE.search(pubspec.read_text(encoding="utf-8"))
        if match:
            return match.group(1)
    return "hexa"


def normalize_lib_path(source: str, package_name: str) -> str | None:
    pkg_prefix = f"package:{package_name}/"
    if source.startswith(pkg_prefix):
        return "lib/" + source[len(pkg_prefix) :]
    if source.startswith("file://"):
        marker = "/lib/"
        idx = source.find(marker)
        if idx != -1:
            return "lib/" + source[idx + len(marker) :]
    if source.startswith("lib/"):
        return source
    return None


def layer_bucket(lib_path: str) -> str:
    parts = lib_path.split("/")
    if len(parts) >= 3 and parts[0] == "lib" and parts[1] in {
        "domain",
        "application",
        "adapters",
        "infrastructure",
    }:
        return f"lib/{parts[1]}"
    return "lib (other)"


def collect_vm_json_coverage(
    coverage_dir: Path, package_name: str, file_hits: dict[str, dict[int, int]]
) -> None:
    for json_file in sorted(coverage_dir.rglob("*.json")):
        try:
            payload = json.loads(json_file.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        entries = payload.get("coverage")
        if not isinstance(entries, list):
            continue
        for entry in entries:
            if not isinstance(entry, dict):
                continue
            source = entry.get("source")
            hits = entry.get("hits")
            if not isinstance(source, str) or not isinstance(hits, list):
                continue
            lib_path = normalize_lib_path(source, package_name)
            if lib_path is None:
                continue
            per_line = file_hits[lib_path]
            for i in range(0, len(hits) - 1, 2):
                line_no, count = hits[i], hits[i + 1]
                if isinstance(line_no, int) and isinstance(count, int):
                    per_line[line_no] = max(per_line.get(line_no, 0), count)


def collect_lcov_coverage(
    coverage_dir: Path, package_name: str, file_hits: dict[str, dict[int, int]]
) -> None:
    lcov_file = coverage_dir / "lcov.info"
    if not lcov_file.is_file():
        return
    current: str | None = None
    for raw_line in lcov_file.read_text(encoding="utf-8").splitlines():
        if raw_line.startswith("SF:"):
            source = raw_line[3:].strip().replace("\\", "/")
            current = normalize_lib_path(source, package_name)
        elif raw_line.startswith("DA:") and current is not None:
            parts = raw_line[3:].split(",")
            if len(parts) >= 2:
                try:
                    line_no = int(parts[0])
                    count = int(parts[1])
                except ValueError:
                    continue
                per_line = file_hits[current]
                per_line[line_no] = max(per_line.get(line_no, 0), count)
        elif raw_line == "end_of_record":
            current = None


def main() -> int:
    coverage_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("coverage")
    repo_root = Path(__file__).resolve().parent.parent
    package_name = read_package_name(repo_root)

    file_hits: dict[str, dict[int, int]] = defaultdict(dict)
    if coverage_dir.is_dir():
        collect_vm_json_coverage(coverage_dir, package_name, file_hits)
        collect_lcov_coverage(coverage_dir, package_name, file_hits)

    print("### Informational Line Coverage (ADR-0004 — no hard gate)")
    print()

    if not file_hits:
        print("_No coverage data collected for `lib/`._")
        return 0

    buckets: dict[str, list[int]] = defaultdict(lambda: [0, 0, 0])  # files, hit, total
    for lib_path, lines in file_hits.items():
        bucket = buckets[layer_bucket(lib_path)]
        bucket[0] += 1
        bucket[1] += sum(1 for c in lines.values() if c > 0)
        bucket[2] += len(lines)

    print("| Layer | Files | Lines Hit | Lines Found | Coverage |")
    print("|---|---:|---:|---:|---:|")

    total_files = 0
    total_hit = 0
    total_found = 0
    for layer in sorted(buckets):
        files_n, hit, found = buckets[layer]
        total_files += files_n
        total_hit += hit
        total_found += found
        pct = (hit / found * 100.0) if found else 0.0
        print(f"| `{layer}` | {files_n} | {hit} | {found} | {pct:.1f}% |")

    total_pct = (total_hit / total_found * 100.0) if total_found else 0.0
    print(f"| **Total** | **{total_files}** | **{total_hit}** | **{total_found}** | **{total_pct:.1f}%** |")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
