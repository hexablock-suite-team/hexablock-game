# ADR-0002: Domain layer is pure Dart

- Status: accepted
- Date: 2026-11-26
- Requirements: RF-017, RF-018, RF-019

## Context

The engine (board, rules, scoring, turn resolution) is the longest-lived and most
valuable part of the suite. Three variants depend on it, and its behaviour must be
verifiable without a device: a placement bug or a scoring bug has to be reproducible in a
test that runs in milliseconds, not in a widget pump.

## Decision

Everything under `lib/domain/**` may import only:

- `dart:core`, `dart:collection`, `dart:math`, and
- other files under `lib/domain/`.

It must not import `package:flutter`, `dart:io`, `dart:ui`, `dart:isolate` or any
third-party package. Every outside need (persistence, randomness, time, logging) enters
through a port declared in `domain/` and implemented in `adapters/` or `infrastructure/`.

## Considered Options

- **Allow `package:flutter/foundation.dart` in domain** (common in Flutter projects) —
  rejected: it couples domain tests to the Flutter test harness and invites
  `ChangeNotifier` into business rules.
- **Allow `dart:io` for level loading** — rejected: parsing level files is an adapter
  concern; the domain receives already-parsed level objects.
- **Allow third-party collections/utility packages** — rejected: `dart:collection` and
  `dart:math` cover the needs; each extra package is a dependency the domain cannot
  swap out.

## Consequences

- Domain tests run under `package:test` in milliseconds, with no device and no widget
  pump.
- Randomness and time must be injected: no `Random()` and no `DateTime.now()` in
  `domain/`. This is why determinism is a requirement (RF-019).
- Every new domain dependency costs a port plus an adapter. That is a deliberate,
  accepted cost, not an oversight.
- The engine can be reused by a fourth variant, a CLI or a server without a rewrite.
- Enforcement: an import check over `lib/domain/` runs before merge (AGENTS.md §1).
