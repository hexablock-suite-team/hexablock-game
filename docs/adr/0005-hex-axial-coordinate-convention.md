# ADR-0005: Pointy-top axial hex coordinates with screen-down `+r` and clockwise rotation

- Status: accepted
- Date: 2026-11-27
- Requirements: RF-018, RF-022, RF-029, RF-030, RF-043, RF-045

## Context

Every board shape, piece catalog, Hexa Fit JSON level, Hexa Merge slide direction, and
Flutter hex renderer depends on a shared hexagonal coordinate convention. Axial `(q, r)`
coordinates (with implied cube coordinate `s = -q - r`) still leave three incompatible
forks open: flat-top vs. pointy-top hex orientation, screen-down vs. math-up `+r`, and
clockwise vs. counter-clockwise positive rotation steps. Leaving any of these implicit
would cause silent drift between pure-Dart domain rules, level assets, and canvas
rendering.

## Decision

Standardize `HexTopology` and `Coord(q, r)` on:

- **Orientation:** **pointy-top** hexagons, giving the six cardinal/diagonal directions
  `E, SE, SW, W, NW, NE` in clockwise order.
- **Axis sign (screen-down `+r`):**
  - `E  = (+1,  0)`
  - `SE = ( 0, +1)`
  - `SW = (-1, +1)`
  - `W  = (-1,  0)`
  - `NW = ( 0, -1)`
  - `NE = (+1, -1)`
- **Rotation:** positive `steps` in `rotate(coord, steps)` rotate **clockwise** by
  `steps * 60°` around `Coord(0, 0)` (matching `UC-004` clockwise rotation in Hexa Fit);
  negative `steps` rotate counter-clockwise. One 60° clockwise step maps
  `(q, r) -> (-r, q + r)` (`(-r, -s, -q)` in cube coordinates), wrapping modulo `6`.
- **Lines:** `IBoardTopology.lines(IBoardShape shape)` enumerates finite `Line` objects
  scoped to a `Shape`, grouping all `Coord`s sharing a constant `q`, `r`, or `s` axis
  coordinate in monotonic order along the axis.

## Considered Options

- **Flat-top hexagons (`N, NE, SE, S, SW, NW`)** — rejected: contradicts `HexDirection`
  in `docs/domain-engine-class-diagram.puml` (`E, NE, NW, W, SW, SE`).
- **Math-up `+r` (`NE = (0, +1)`)** — rejected: requires inverting `y` in every Flutter
  canvas projection and mental mapping against Flutter's top-left origin.
- **Counter-clockwise positive rotation** — rejected: conflicts with `UC-004`, where
  Hexa Fit rotates pieces 60° clockwise per tap.
- **`IBoardTopology.lines()` without a `Shape` parameter** — rejected: an infinite
  topology has no finite lines; passing `IBoardShape` keeps `Topology` stateless and
  decoupled from any particular `Board` instance.

## Consequences

- `HexagonShape(radius)` uses `max(|q|, |r|, |s|) <= radius`, yielding 19 cells at
  `radius = 2` (Hexa Merge) and 61 cells at `radius = 4` (Hexa Lines).
- All Hexa Fit JSON level definitions, piece offsets, and tests must author coordinates
  in this pointy-top screen-down frame.
- `HexTopology` stays 100% pure Dart with zero pixel math; pixel projection belongs
  exclusively to the Flutter canvas adapter in `infrastructure/ui/`.
