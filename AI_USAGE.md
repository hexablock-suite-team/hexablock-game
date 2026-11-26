# AI Usage Documentation

**Repository:** hexablock-game — HexaBlock Suite Game (Flutter client)
**Course:** Desarrollo de Software NRC 15671
**Last updated:** 2026-11-27

---

## Tools Used


| Tool                    | Model             | Role                                                                                                             |
| ----------------------- | ----------------- | ---------------------------------------------------------------------------------------------------------------- |
| OpenCode                | DeepSeek V4.1 Flash Free | Split and reorganize the use case specification into per-use-case files.                                  |
| OpenCode                | DeepSeek V4.1 Flash Free | Review, rewrite and index the architecture decision records.                                              |
| Antigravity             | Gemini 4 Neon (High) | Critically evaluate and redesign the frontend testing architecture across all Clean Architecture layers. |

---

## Usage Log Template

### Entry XXX — Task overview title

**Task:** description of the asked task.

**Session Prompts (paraphrase):** paraphrasing of the session user's prompts to complete the task at hand.

**Result obtained:** tangible results obtained. Files/Folders, code, tests, compilation. 

**Team modifications:** description for the team's asked modifications to the provided implementation. There could be none.

**Lessons learned:** what is the lesson learned behind the session?

## Usage Log

### Entry 001 — Split the use case specification into one file per use case

**Task:** Segregate `USE_CASE_SPEC.md` (consolidated v3.1) into `docs/use-cases/`, creating one file per use case and a separate first file for the specification principles and conventions.

**Session Prompts (paraphrase):** "Segregate into individual files for each use case from USE_CASE_SPEC.md into docs/use-cases/. Include the principles and conventions as the first separate file."

**Result obtained:** Created `docs/use-cases/README.md` (index of the 19 use cases plus the traceability matrix), `docs/use-cases/00-principles-and-conventions.md` (actors, canonical `gameId` table and transversal BR-G rules) and 19 files `UC-001-<slug>.md` through `UC-019-<slug>.md`. Each file keeps the original ID, actors, goal, status, requirements, preconditions, flows, postconditions, business rules and Given/When/Then acceptance criteria. Content was split mechanically from the source and verified: all 19 bodies match the original, all 54 acceptance criteria are present and every index link resolves.

**Team modifications:** None.

**Lessons learned:** Splitting documentation mechanically from the canonical source avoids transcription drift, and a per-directory index keeps the traceability matrix discoverable. The SDD recommendation to split UC-004 into `UC-004a`–`UC-004c` per variant remains recorded in its status line but was not applied, because the request was one file per use case.

### Entry 002 — Review and rewrite the ADRs

**Task:** Assess whether the three ADRs in `docs/adr/` were well specified, explain how to detail them, and apply the proposed rewrites.

**Session Prompts (paraphrase):** "Are the ADRs under docs/adr/ well specified? How to detail them?" and then "Apply the rewrites."

**Result obtained:** Reviewed the three ADRs against `ADR-FORMAT.md`, `AGENTS.md` and `REQUIREMENTS_CATALOG.md`. Found missing rationale, consequences that restated the decision instead of following from it, no rejected alternatives, an ambiguous iOS scope, an undefined meaning of "pure Dart", and a contradiction between ADR-0003 and the layering table in AGENTS.md. Rewrote `0001-platform-scope.md`, renamed `0002-domain-limitation.md` to `0002-domain-purity.md`, and renamed `0003-presentation-layer-infrastructure.md` to `0003-presentation-mvvm.md`, each now with Context, a falsifiable Decision, Considered Options and Consequences that include an enforcement mechanism. Added `docs/adr/README.md` as an index with the pending ADR candidates. No code or tests changed.

**Team modifications:** None.

**Lessons learned:** An ADR that only states the decision cannot be used to defend it or to detect a violation. Two checks keep them useful: every consequence must stop making sense if the decision is removed, and every deliberate deviation from the obvious path must name the rejected alternative. Reviewing the ADRs against the layering rules also surfaced an undecided question (whether a ViewModel may be a Riverpod `Notifier`), which is exactly the kind of trade-off that belongs in an ADR.

### Entry 003 — Revisit and redesign the testing architecture

**Task:** Evaluate whether the uniform 3-level Testing Architecture in `docs/TESTING_ARCHITECTURE.md` fits the pure-Dart, non-DDD game engine in `docs/domain-engine-class-diagram.puml`, explore alternatives through a structured design interview, and update the testing documentation, agent rules, and ADRs.

**Session Prompts (paraphrase):** "Check AGENTS.md, docs/TESTING_ARCHITECTURE.md, and docs/domain-engine-class-diagram.puml. Knowing the diagram covers only the domain layer and the domain does not follow DDD, is this the best testing option and what are the alternatives? Grill me on the design decisions." Follow-up: "Avoid using a real DB for persistence and level loading tests, then apply the agreed decisions to the docs."

**Result obtained:** Rewrote `docs/TESTING_ARCHITECTURE.md` with a hybrid layered testing strategy (Classical-school unit tests + fluent board/piece builders + generic `EngineScenario` + deterministic seeded invariants in `domain/`; sociable use-case and ViewModel tests with in-memory fakes, pragmatic harnesses, and `mocktail` strictly at unmanaged boundaries/AOP; in-memory integration + JSON level validation without a real DB; lightweight JSON/OpenAPI contract fixtures; Widget Robots in `flutter_test`; informational CI coverage). Synced §4 of both `AGENTS.md` and `CLAUDE.md`, created `docs/adr/0004-testing-strategy.md`, and indexed it in `docs/adr/README.md`. No application code changed.

**Team modifications:** Directed the strategy away from using an in-memory SQLite database (`sqflite_common_ffi`) for persistence and level loading tests in favor of pure in-memory fakes, mapper round-trips, and real JSON level loading.

**Lessons learned:** Importing a backend DDD 3-level testing framework wholesale onto an immutable hexagonal game engine adds ceremony to pure value objects and obscures spatial setups. Matching test abstractions to each layer's real complexity (while keeping the written project spec's AAA, naming, fake-cell, and determinism guarantees) gives higher refactor resistance with less boilerplate.
