#!/usr/bin/env python3
"""Clean Architecture import & test hygiene checker for HexaBlock Suite.

Enforces:
- ADR-0002: lib/domain/** imports only dart:core, dart:collection, dart:math,
  and intra-domain files; zero Random() or DateTime.now().
- AGENTS.md §1: lib/application/** depends only inward (domain + application,
  no Flutter/UI/adapters/infrastructure).
- ADR-0003: lib/adapters/** has zero imports of Flutter, Riverpod, dart:ui,
  or infrastructure.
- ADR-0004 & AGENTS.md §4: test/domain/** has zero mocktail/mockito/Flutter
  imports, and all test() / testWidgets() names follow
  `should_<expected_result>_when_<condition>`.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

DOMAIN_ALLOWED_DART_LIBS = {"dart:core", "dart:collection", "dart:math"}
FORBIDDEN_UI_DART_LIBS = {"dart:ui", "dart:html", "dart:js", "dart:js_interop"}

DIRECTIVE_RE = re.compile(
    r"""\b(?:import|export)\s+(['"])([^'"]+)\1""",
    re.MULTILINE,
)
PUBSPEC_NAME_RE = re.compile(r"^\s*name\s*:\s*([A-Za-z0-9_]+)\s*$", re.MULTILINE)
RANDOM_CALL_RE = re.compile(r"\bRandom(?:\.secure)?\s*\(")
DATETIME_NOW_RE = re.compile(r"\bDateTime\.now\s*\(")
TEST_CALL_RE = re.compile(
    r"""\b(?:test|testWidgets)\s*\(\s*(['"])([^'"]+)\1""",
    re.MULTILINE,
)
TEST_NAME_RE = re.compile(r"^should_[a-z0-9_]+_when_[a-z0-9_]+$")

# Matches block comments, line comments, raw strings, triple-quoted strings,
# and single/double-quoted strings so stripping comments never gets confused
# by `//` or `/*` inside strings (e.g. `package:foo/bar.dart`).
DART_TOKEN_RE = re.compile(
    r"""
    (?P<block_comment>/\*[\s\S]*?\*/)
    |(?P<line_comment>//[^\n]*)
    |(?P<raw_triple_sq>r'''[\s\S]*?''')
    |(?P<raw_triple_dq>r\"\"\"[\s\S]*?\"\"\")
    |(?P<triple_sq>'''[\s\S]*?''')
    |(?P<triple_dq>\"\"\"[\s\S]*?\"\"\")
    |(?P<raw_sq>r'[^'\n]*')
    |(?P<raw_dq>r"[^"\n]*")
    |(?P<sq>'(?:\\.|[^'\\\n])*')
    |(?P<dq>"(?:\\.|[^"\\\n])*")
    """,
    re.VERBOSE,
)


def strip_comments(source: str, *, blank_strings: bool = False) -> str:
    """Remove Dart comments while preserving line numbers.

    When `blank_strings` is True, string literal contents are also blanked out
    so regex checks for code calls (like `Random(`) ignore string contents.
    """

    def _replace(match: re.Match[str]) -> str:
        text = match.group(0)
        kind = match.lastgroup
        if kind in ("block_comment", "line_comment"):
            return "\n" * text.count("\n")
        if blank_strings:
            return "\n" * text.count("\n")
        return text

    return DART_TOKEN_RE.sub(_replace, source)


def line_number_at(text: str, offset: int) -> int:
    return text.count("\n", 0, offset) + 1


def read_package_name(repo_root: Path) -> str:
    pubspec = repo_root / "pubspec.yaml"
    if pubspec.is_file():
        match = PUBSPEC_NAME_RE.search(pubspec.read_text(encoding="utf-8"))
        if match:
            return match.group(1)
    return "hexa"


def layer_of(path: Path, lib_root: Path) -> str | None:
    try:
        rel = path.resolve().relative_to(lib_root.resolve())
    except ValueError:
        return None
    if not rel.parts:
        return None
    return rel.parts[0]


def check_domain_file(
    file_path: Path,
    repo_root: Path,
    lib_root: Path,
    package_name: str,
) -> list[str]:
    violations: list[str] = []
    rel_file = file_path.relative_to(repo_root).as_posix()
    raw = file_path.read_text(encoding="utf-8")
    no_comments = strip_comments(raw, blank_strings=False)
    code_only = strip_comments(raw, blank_strings=True)

    for match in DIRECTIVE_RE.finditer(no_comments):
        uri = match.group(2)
        line = line_number_at(no_comments, match.start())

        if uri.startswith("dart:"):
            if uri not in DOMAIN_ALLOWED_DART_LIBS:
                violations.append(
                    f"{rel_file}:{line}: forbidden dart library '{uri}' in lib/domain/ "
                    f"(ADR-0002 allows only {sorted(DOMAIN_ALLOWED_DART_LIBS)})"
                )
        elif uri.startswith("package:"):
            allowed_prefix = f"package:{package_name}/domain/"
            if not uri.startswith(allowed_prefix):
                violations.append(
                    f"{rel_file}:{line}: forbidden package import '{uri}' in lib/domain/ "
                    "(ADR-0002 forbids Flutter, third-party packages, and outer layers)"
                )
        else:
            target = (file_path.parent / uri).resolve()
            if layer_of(target, lib_root) != "domain":
                violations.append(
                    f"{rel_file}:{line}: relative import '{uri}' escapes lib/domain/ (ADR-0002)"
                )

    for match in RANDOM_CALL_RE.finditer(code_only):
        line = line_number_at(code_only, match.start())
        violations.append(
            f"{rel_file}:{line}: unseeded Random() call forbidden in lib/domain/ "
            "(inject IRandomSource / SeededRandom per ADR-0002 & RF-019)"
        )

    for match in DATETIME_NOW_RE.finditer(code_only):
        line = line_number_at(code_only, match.start())
        violations.append(
            f"{rel_file}:{line}: DateTime.now() forbidden in lib/domain/ "
            "(inject IClock per ADR-0002 & RF-019)"
        )

    return violations


def check_outer_pure_layer_file(
    file_path: Path,
    repo_root: Path,
    lib_root: Path,
    package_name: str,
    *,
    layer_name: str,
    allowed_internal_layers: set[str],
    forbidden_packages: tuple[str, ...],
    adr_ref: str,
) -> list[str]:
    violations: list[str] = []
    rel_file = file_path.relative_to(repo_root).as_posix()
    raw = file_path.read_text(encoding="utf-8")
    no_comments = strip_comments(raw, blank_strings=False)

    for match in DIRECTIVE_RE.finditer(no_comments):
        uri = match.group(2)
        line = line_number_at(no_comments, match.start())

        if uri.startswith("dart:"):
            if uri in FORBIDDEN_UI_DART_LIBS:
                violations.append(
                    f"{rel_file}:{line}: forbidden UI dart library '{uri}' in lib/{layer_name}/ ({adr_ref})"
                )
        elif uri.startswith("package:"):
            pkg_root = uri[len("package:") :].split("/", 1)[0]
            if pkg_root in forbidden_packages:
                violations.append(
                    f"{rel_file}:{line}: forbidden package '{uri}' in lib/{layer_name}/ ({adr_ref})"
                )
            elif pkg_root == package_name:
                rest = uri[len(f"package:{package_name}/") :]
                target_layer = rest.split("/", 1)[0]
                if target_layer not in allowed_internal_layers:
                    violations.append(
                        f"{rel_file}:{line}: forbidden inward-violation import '{uri}' "
                        f"in lib/{layer_name}/ ({adr_ref})"
                    )
        else:
            target = (file_path.parent / uri).resolve()
            target_layer = layer_of(target, lib_root)
            if target_layer not in allowed_internal_layers:
                violations.append(
                    f"{rel_file}:{line}: relative import '{uri}' escapes allowed layers "
                    f"{sorted(allowed_internal_layers)} from lib/{layer_name}/ ({adr_ref})"
                )

    return violations


def check_domain_test_file(file_path: Path, repo_root: Path) -> list[str]:
    violations: list[str] = []
    rel_file = file_path.relative_to(repo_root).as_posix()
    raw = file_path.read_text(encoding="utf-8")
    no_comments = strip_comments(raw, blank_strings=False)

    forbidden_test_pkgs = ("mocktail", "mockito", "flutter", "flutter_test")
    for match in DIRECTIVE_RE.finditer(no_comments):
        uri = match.group(2)
        line = line_number_at(no_comments, match.start())
        if uri.startswith("package:"):
            pkg_root = uri[len("package:") :].split("/", 1)[0]
            if pkg_root in forbidden_test_pkgs:
                violations.append(
                    f"{rel_file}:{line}: forbidden import '{uri}' in test/domain/ "
                    "(ADR-0004 forbids mocktail/mockito/Flutter in domain tests)"
                )

    return violations


def check_test_names(file_path: Path, repo_root: Path) -> list[str]:
    violations: list[str] = []
    rel_file = file_path.relative_to(repo_root).as_posix()
    raw = file_path.read_text(encoding="utf-8")
    no_comments = strip_comments(raw, blank_strings=False)

    for match in TEST_CALL_RE.finditer(no_comments):
        name = match.group(2)
        line = line_number_at(no_comments, match.start())
        if not TEST_NAME_RE.match(name):
            violations.append(
                f"{rel_file}:{line}: test name '{name}' does not match "
                "'should_<expected_result>_when_<condition>' (AGENTS.md §4)"
            )

    return violations


def run_checks(repo_root: Path) -> tuple[list[str], dict[str, int]]:
    package_name = read_package_name(repo_root)
    lib_root = repo_root / "lib"
    test_root = repo_root / "test"

    violations: list[str] = []
    counts = {
        "domain_files": 0,
        "application_files": 0,
        "adapters_files": 0,
        "domain_test_files": 0,
        "named_test_files": 0,
    }

    domain_dir = lib_root / "domain"
    if domain_dir.is_dir():
        for path in sorted(domain_dir.rglob("*.dart")):
            counts["domain_files"] += 1
            violations.extend(check_domain_file(path, repo_root, lib_root, package_name))

    application_dir = lib_root / "application"
    if application_dir.is_dir():
        for path in sorted(application_dir.rglob("*.dart")):
            counts["application_files"] += 1
            violations.extend(
                check_outer_pure_layer_file(
                    path,
                    repo_root,
                    lib_root,
                    package_name,
                    layer_name="application",
                    allowed_internal_layers={"domain", "application"},
                    forbidden_packages=(
                        "flutter",
                        "flutter_riverpod",
                        "riverpod",
                        "sqflite",
                        "path",
                        "audioplayers",
                        "http",
                    ),
                    adr_ref="AGENTS.md §1 & ADR-0012",
                )
            )

    adapters_dir = lib_root / "adapters"
    if adapters_dir.is_dir():
        for path in sorted(adapters_dir.rglob("*.dart")):
            counts["adapters_files"] += 1
            violations.extend(
                check_outer_pure_layer_file(
                    path,
                    repo_root,
                    lib_root,
                    package_name,
                    layer_name="adapters",
                    allowed_internal_layers={"domain", "application", "adapters"},
                    forbidden_packages=(
                        "flutter",
                        "flutter_riverpod",
                        "riverpod",
                        "sqflite",
                        "path",
                        "audioplayers",
                        "http",
                    ),
                    adr_ref="ADR-0003, ADR-0009, ADR-0012 & AGENTS.md §1",
                )
            )

    domain_test_dir = test_root / "domain"
    if domain_test_dir.is_dir():
        for path in sorted(domain_test_dir.rglob("*.dart")):
            counts["domain_test_files"] += 1
            violations.extend(check_domain_test_file(path, repo_root))

    if test_root.is_dir():
        for path in sorted(test_root.rglob("*_test.dart")):
            counts["named_test_files"] += 1
            violations.extend(check_test_names(path, repo_root))

    return violations, counts


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Verify Clean Architecture import boundaries and test hygiene."
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Repository root directory (defaults to parent of tool/).",
    )
    args = parser.parse_args()
    repo_root = args.root.resolve()

    violations, counts = run_checks(repo_root)
    if violations:
        print("Architecture & test hygiene check FAILED:\n", file=sys.stderr)
        for item in violations:
            print(f"  - {item}", file=sys.stderr)
        print(f"\nFound {len(violations)} violation(s).", file=sys.stderr)
        return 1

    print(
        "Architecture & test hygiene check PASSED "
        f"(domain: {counts['domain_files']}, "
        f"application: {counts['application_files']}, "
        f"adapters: {counts['adapters_files']}, "
        f"domain tests: {counts['domain_test_files']}, "
        f"test suites checked: {counts['named_test_files']})."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
