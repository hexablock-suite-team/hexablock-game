# ADR-0003: MVVM with Flutter-free ViewModels

- Status: accepted
- Date: 2026-11-26
- Requirements: RF-016

## Context

Flutter renders the game, but game rules must stay out of the widgets (ADR-0002). Screens
must be testable without pumping widgets, and the initial screen has to drive any variant
through one orchestrator (RF-016), so screen logic cannot be duplicated per variant.

`AGENTS.md` §1 places ViewModels in `adapters/`, and `adapters/` may import only `domain/`
and `application/`. That rules out Flutter and Riverpod types inside a ViewModel, which
decides how MVVM is split.

## Decision

Adopt MVVM, split across two layers:

- **Views** — widgets, layout, styling and navigation — live in `lib/infrastructure/ui/`.
  They contain no game rules and no state derivation.
- **ViewModels** live in `lib/adapters/presentation/` as plain Dart classes. A ViewModel
  exposes immutable view state, accepts intents (user actions), calls use cases and
  returns the next view state. No Flutter, no Riverpod types.
- **Riverpod providers** live in `infrastructure/` and are the only place that adapts a
  ViewModel to widgets. They own the ViewModel instance and rebuild the View on state
  changes.
- One ViewModel per screen. Variant differences come from the injected variant factory and
  rules, never from `if (variant == ...)`.

## Considered Options

- **ViewModel as a Riverpod `Notifier` inside `adapters/`** — rejected: Riverpod is a
  third-party package and `adapters/` may not import it. It would force an amendment to
  the layering rules with no benefit over a plain class plus a thin provider.
- **BLoC** — rejected: same layering benefit, but an extra package and more boilerplate;
  Riverpod already provides dependency injection and lifecycle.
- **Logic inside `StatefulWidget`s** — rejected: untestable without widget tests, and it
  duplicates turn logic across variants.

## Consequences

- ViewModels are unit-tested with `package:test`: no `flutter_test`, no widget pump.
- Views stay dumb: they map view state to widgets and forward intents.
- Every screen costs three artifacts (View, ViewModel, provider). The provider is thin by
  design; if it grows logic, that logic belongs in the ViewModel.
- View state exposed by a ViewModel is immutable, consistent with the immutability rule in
  AGENTS.md §7, so previews and undo stay safe.
- Enforcement: `lib/adapters/**` must not import `package:flutter` or
  `package:flutter_riverpod`; checked alongside the domain import check before merge.
