# ADR-0007: Share `IRandomSource` and `IPieceSource` across factory setup and rules

- Status: accepted
- Date: 2026-11-27
- Requirements: RF-019, RF-023, RF-027, RF-044, BR-003-4

## Context

`IGameVariantFactory` initially exposed `createRules(IRandomSource rng)`,
`createPieceSource(IGameConfig cfg, IRandomSource rng)`, and
`createInitialState(IGameConfig cfg)`. `GameEngineAssembler.assemble` passed
`effectiveRng` only to `createRules`, called `createInitialState(config)` with no
randomness parameter, and never invoked `createPieceSource`.

When implementing the first concrete variant (`hexa_lines`), this exposed a generic seam
defect shared by every random-start variant (both `hexa_lines` dealing an initial 3-piece
tray and `hexa_merge` spawning 2 initial tiles):

1. Creating a fresh `SeededRandom(config.seed)` inside `createInitialState` leaves
   `effectiveRng` unadvanced, causing the first tray refill in `createRules` to replay
   the exact same sequence as the initial deal.
2. Any custom `IRandomSource` passed to `GameEngineAssembler.assemble(..., rng: ...)` is
   silently ignored during initial state creation.
3. Calling `createPieceSource` separately in setup and rules would duplicate stateful
   sources (such as `FixedPieceSource` or bag-based generators).

## Decision

Refine `IGameVariantFactory` and `GameEngineAssembler` once so all variants consume one
shared deterministic stream from initial state through every turn:

- `GameEngineAssembler.assemble` resolves `effectiveRng` and invokes
  `factory.createPieceSource(config, effectiveRng)` **once** per assembly.
- `IGameVariantFactory` accepts optional named dependencies:
  - `createRules(IRandomSource rng, {IPieceSource<Piece<TCell>>? pieceSource})`
  - `createInitialState(IGameConfig cfg, {IRandomSource? rng, IPieceSource<Piece<TCell>>? pieceSource})`
- `GameEngineAssembler` passes `pieceSource` to `createRules`, and both `rng: effectiveRng`
  and `pieceSource: pieceSource` to `createInitialState`.
- Variants that do not need randomness or a piece source ignore the unused optional
  parameters; variants called outside the assembler may fall back to defaults.

## Considered Options

- **Keep `IGameVariantFactory` / `GameEngineAssembler` untouched and salt the seed inside
  `HexaLinesFactory.createInitialState`** — rejected: ignores injected `rng` overrides in
  `assemble`, leaves `createPieceSource` unused by the assembler, and forces the same
  workaround into `hexa_merge`.
- **Pass only `IRandomSource` to `createInitialState` without wiring `IPieceSource`** —
  rejected: forces `createPieceSource` to be instantiated twice, breaking stateful
  `IPieceSource` implementations (e.g., `FixedPieceSource` in tests or bag shufflers).

## Consequences

- `hexa_lines` and `hexa_merge` honor `BR-003-4` deterministically across initial setup
  and subsequent turns with a single `IRandomSource` and `IPieceSource` instance.
- Existing `IGameVariantFactory` stubs/tests continue to work because the added parameters
  are optional named parameters.
- `docs/domain-engine-class-diagram.puml` must reflect the optional parameters on
  `IGameVariantFactory`.
