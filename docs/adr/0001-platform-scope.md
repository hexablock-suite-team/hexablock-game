# ADR-0001: Android-first Flutter build, web as development target

- Status: accepted
- Date: 2026-11-26

## Context

The suite must ship as a mobile game, but it is a 2D hexagonal grid: touch input, a
canvas, local persistence and an HTTP client for sync. There are no platform-specific
needs (camera, sensors, push notifications, background services). The team is small, the
delivery is an APK, and every variant shares one engine, so a second codebase would
duplicate the most expensive part of the project.

## Decision

Build the game with Flutter in a single codebase.

- Primary target: **Android** (the deliverable).
- Secondary target: **web**, used to develop and preview without an emulator. It is not
  a release target.
- **iOS is out of scope for v1.** The code stays portable, but nothing is validated on
  iOS and no Apple toolchain is required.

## Considered Options

- **Native Android (Kotlin + Compose)** — rejected: a second codebase if iOS ever
  happens, and slower iteration for a team already writing Dart for the engine.
- **Flutter with iOS in scope** — rejected: requires macOS/Apple toolchain and signing,
  and no requirement asks for it.
- **A game engine (Godot/Unity)** — rejected: the game is a grid with pure-Dart rules;
  an engine adds a runtime and a testing story we do not need.

## Consequences

- One codebase and one test suite for the engine and all variants.
- No iOS store submission. iOS-only defects are not release blockers.
- The web build is best effort: plugins without web support are acceptable, and web-only
  layout issues are not release blockers.
- Platform channels and native plugins are avoided by default, because they break the web
  development target. Adding one requires justification.
- CI builds the Android APK; widget tests run on the host and the web build is used for
  quick manual checks.
