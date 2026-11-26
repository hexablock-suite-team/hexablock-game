# Testing Architecture — HexaBlock Suite (Frontend Flutter/Dart)

> Documento **obligatorio**. Toda prueba de este repositorio DEBE seguir esta metodología.
> Decisión arquitectónica registrada en [ADR-0004](adr/0004-testing-strategy.md).
> Basado en los 4 pilares de Khorikov (*Unit Testing*, caps. 2–4), *The Test Boundary*
> (R. C. Martin) y los requisitos de prueba del proyecto (`RNF-04`–`RNF-07`, `RNF-12`).

---

## 0. Reglas no negociables

1. **Enfoque en comportamiento (Classical School):** prueba comportamientos observables, contratos públicos y casos borde requeridos; no escribas pruebas triviales para getters de una línea ni acoples tests a la estructura interna.
2. **Patrón AAA** en cada test, expresado como **Given / When / Then**.
3. **Convención de nombres:** `should_<expected_result>_when_<condition>` (en inglés), ej. `should_clear_three_lines_when_piece_completes_all_axes`.
4. **State over interaction:** verifica estado o resultado devuelto, NO llamadas internas. Usa mocks (`mocktail`) **solo** cuando la interacción ES el comportamiento observable (ej. llamadas a `IApiClient`, decoradores AOP de logging/métricas/auth, o despacho a `IGameObserver` / audio).
5. **Independencia del motor (`RNF-04`):** las pruebas de `GameEngine` y `UndoableEngine` deben usar un **tipo de celda fake (`FakeCell`) y reglas stub** para demostrar que el motor no depende de ninguna variante.
6. **Determinismo (`RF-019`):** toda aleatoriedad entra inyectada por `IRandomSource` con semilla fija (`SeededRandom`). Prohibido usar `Random()` o `DateTime.now()` en `domain/`.
7. **Resistencia al refactor:** un test no debe romperse al reestructurar la implementación interna. Si renombrar un detalle privado o refactorizar un caso de uso rompe 20 tests, el diseño de pruebas está mal.
8. **Sin base de datos real en pruebas:** la persistencia se prueba con fakes in-memory y round-trips de mappers/DTOs, sin levantar un motor SQLite real.

---

## 1. Los 4 pilares de un buen unit test (Khorikov)

Cada prueba debe balancear:
- **Protección ante regresiones**
- **Resistencia al refactor**
- **Feedback rápido** (milisegundos en Dart puro para `domain/`, `application/` y `adapters/`)
- **Mantenibilidad** (ceremonia proporcional a la complejidad de la capa)

Por eso esta suite adopta una **estrategia híbrida por capas**: un motor hexagonal puro e inmutable no se prueba igual que un caso de uso con múltiples puertos ni igual que una pantalla Flutter.

---

## 2. Arquitectura híbrida por capas

| Capa / Categoría | Runner | Estilo y colaboradores | Dobles y helpers permitidos |
|---|---|---|---|
| `domain/` — Primitivas (`Coord`, `HexTopology`, `Board`, `Piece`, `Score`, `BoundedUndoHistory`) | `package:test` | Unit tests directos AAA + **invariantes deterministas con semilla** (rotación 6×60°, simetría de vecinos, inmutabilidad, terminación). | Constructores directos permitidos para VOs simples (`Coord(1, 0)`, `Score(10)`, `Tile(2)`, movimientos). **Fluent Builders** (`BoardBuilder`, `PieceBuilder`) para tableros/piezas complejos. **Cero `mocktail`.** |
| `domain/` — Motor y variantes (`GameEngine`, `UndoableEngine`, `HexaLinesRules`, `HexaFitRules`, `HexaMergeRules`, factories, decoradores) | `package:test` | Unit tests basados en estado y secuencias multi-turno. Motor probado con `FakeCell` + `StubRules`. | Helper genérico **`EngineScenario<TCell, TMove, TState>`** + Builders/Mothers para estados de variante y `LevelConfig`. **Cero `mocktail`.** |
| `application/` — Casos de uso y decoradores AOP | `package:test` | **Sociables** con `domain/` real + **repositorios fake in-memory**. | **Test Harness / Testing API** ligero **solo** cuando el setup tiene múltiples puertos o escenarios repetidos. `mocktail` únicamente en fronteras no gestionadas / AOP (`IApiClient`, `ILogger`, `IAudioService`). |
| `adapters/presentation/` — ViewModels sin Flutter ([ADR-0003](adr/0003-presentation-mvvm.md)) | `package:test` | **Sociables** con casos de uso reales + `domain/` real + fakes in-memory (refactorizar casos de uso no rompe tests de ViewModel). | Harness pragmático cuando el cableado se repite. Cero imports de `flutter` o `flutter_riverpod`. |
| `adapters/` y `integration/` — Persistencia, mappers y carga de niveles (sin DB real) | `package:test` | Flujos completos de guardar/cargar/fusionar progreso (`BR-G3`, `BR-G5`) por `gameId` usando casos de uso reales + mappers/DTOs reales + **repositorios in-memory** (sin SQLite real). Validación real de los archivos JSON de todos los niveles de Hexa Fit (≥ 15). | Repositorios in-memory + round-trip de serialización/deserialización + fixtures JSON de niveles. |
| `contracts/` — Contrato cliente–backend | `package:test` | Pruebas ligeras contra **fixtures de contrato JSON/OpenAPI** que verifican payloads, respuestas, filtro obligatorio por `gameId` y formato de errores HTTP de `IApiClient` y sus DTOs. | Fixtures JSON compartidos + adaptador HTTP fake/stub (sin dependencia nativa `libpact_ffi`). |
| `infrastructure/ui/` — Widgets y navegación | `flutter_test` | Renderizado, interacciones de usuario y flujos de navegación (Inicio → Selector de variante → Selector de nivel → Partida → Pausa/Victoria/Derrota). Sin golden tests de píxeles. | **`ProviderScope(overrides: [...])`** con fakes in-memory + **Widget Robots** delgados. |

---

## 3. Herramientas en Dart/Flutter

- **Runner puro:** `package:test` para `domain/`, `application/`, `adapters/`, `integration/` y `contracts/` (corre en milisegundos, sin dispositivo ni widget pump).
- **Runner UI:** `flutter_test` para `widget/`.
- **Mocks:** `mocktail` (sin codegen) **solo** para verificar interacciones en fronteras no gestionadas y decoradores AOP. Prohibido en `domain/`.
- **Repositorios y puertos con estado:** **fakes in-memory escritos a mano** (nunca mocks, nunca DB real en tests).
- **Invariantes / propiedades:** bucles deterministas parametrizados en `package:test` con `SeededRandom` (sin librerías PBT adicionales).

---

## 4. Ubicación de archivos

```text
test/
  _support/
    builders/        # BoardBuilder, PieceBuilder, LevelConfigBuilder, variant state builders
    scenarios/       # EngineScenario<TCell, TMove, TState>
    harnesses/       # Multi-port harnesses para use cases / ViewModels (solo cuando aportan valor)
    fakes/           # FakeCell, StubRules, InMemoryProgressRepository, InMemoryLevelRepository, ...
    robots/          # Widget Robots delgados para pantallas y navegación
    fixtures/        # Fixtures JSON de contratos cliente-backend y niveles de prueba
  domain/            # Espeja lib/domain: primitivas, invariantes, motor genérico y reglas de variantes
  application/       # Casos de uso genéricos y decoradores AOP
  adapters/          # ViewModels puros y pruebas de round-trip de mappers/DTOs
  integration/       # Flujos de progreso/sincronización in-memory + carga real de niveles JSON
  contracts/         # Validación de contratos HTTP/JSON con el backend (incluyendo gameId)
  widget/            # Renderizado de pantallas, interacciones y navegación (flutter_test)
```

---

## 5. Plantillas concretas de HexaBlock

> Las firmas ilustran el diseño de [domain-engine-class-diagram.puml](domain-engine-class-diagram.puml); ajusta nombres exactos a los archivos reales en `lib/`.

### 5.1 Dominio — Primitiva + Invariante determinista (`package:test`)

Constructores directos para VOs simples (`Coord`, `HexDirection`) y bucles deterministas para invariantes matemáticos:

```dart
void main() {
  group('HexTopology', () {
    test('should_return_original_coord_when_rotated_six_times_by_60_degrees', () {
      // Given
      const topology = HexTopology();
      final rng = SeededRandom(42);
      final samples = List.generate(
        50,
        (_) => Coord(rng.nextInt(9) - 4, rng.nextInt(9) - 4),
      );

      // When / Then
      for (final coord in samples) {
        final rotated = topology.rotate(coord, 6);
        expect(rotated, equals(coord));
      }
    });
  });
}
```

### 5.2 Dominio — Fluent Builder + `EngineScenario` genérico con `FakeCell`

`BoardBuilder` mantiene legible la geometría hexagonal y `EngineScenario<TCell, TMove, TState>` prueba `GameEngine` y `UndoableEngine` sin acoplarse a ninguna variante:

```dart
void main() {
  group('GameEngine', () {
    test('should_terminate_resolution_loop_when_resolver_exceeds_max_steps', () {
      // Given
      final scenario = EngineScenario<FakeCell, FakeMove, FakeState>(
        rules: StubRules.withInfiniteResolution(),
        scoring: const ZeroScoringPolicy(),
        initialState: FakeState(
          board: BoardBuilder.hex<FakeCell>(radius: 2)
              .withCell(const Coord(0, 0), const FakeCell('A'))
              .build(),
        ),
      );

      // When
      final result = scenario.play(const FakeMove.noop());

      // Then
      expect(result.session.moveCount, equals(1));
      expect(scenario.resolutionStepsExecuted, equals(GameEngine.maxResolutionSteps));
    });
  });
}
```

### 5.3 Aplicación y ViewModels — Sociable con Fakes in-memory + Harness pragmático

Los casos de uso corren contra `domain/` real y repositorios in-memory; los ViewModels corren contra casos de uso reales y los mismos fakes. Solo se crea un Harness cuando varios tests comparten el mismo cableado multi-puerto:

```dart
class ProgressSyncHarness {
  final progressRepo = InMemoryProgressRepository();
  final apiClient = MockApiClient(); // frontera externa: interacción observable

  late final syncProgress = SyncProgressUseCase(
    progressRepository: progressRepo,
    apiClient: apiClient,
  );

  void givenLocalHighScore(String gameId, int score) {
    progressRepo.seed(gameId, Progress.highScore(score));
  }
}

void main() {
  test('should_keep_higher_score_when_remote_progress_is_lower', () async {
    // Given
    final harness = ProgressSyncHarness()
      ..givenLocalHighScore('hexa_lines', 1500);
    when(() => harness.apiClient.fetchProgress('hexa_lines'))
        .thenAnswer((_) async => ProgressDto(gameId: 'hexa_lines', bestScore: 900));

    // When
    await harness.syncProgress('hexa_lines');

    // Then (estado resultante + verificación de frontera externa)
    final saved = await harness.progressRepo.getByGameId('hexa_lines');
    expect(saved.bestScore, equals(1500));
    verify(() => harness.apiClient.putProgress(any(that: hasGameId('hexa_lines'))))
        .called(1);
  });
}
```

### 5.4 Integración sin DB real — Round-trip de persistencia y validación de niveles JSON

```dart
void main() {
  test('should_validate_all_bundled_hexa_fit_levels_when_loaded_from_json', () {
    // Given
    final loader = JsonLevelLoader(builder: HexaFitLevelBuilder());

    // When
    final levels = loader.loadAll(bundledHexaFitLevelsJson);

    // Then
    expect(levels.length, greaterThanOrEqualTo(15));
    for (final level in levels) {
      final pieceArea = level.pieces.fold<int>(0, (sum, p) => sum + p.cellCount);
      expect(pieceArea, equals(level.shape.cells().length));
    }
  });
}
```

### 5.5 Widgets y navegación (`flutter_test`) — Widget Robot + `ProviderScope`

```dart
void main() {
  testWidgets('should_open_hexa_lines_board_when_user_selects_variant', (tester) async {
    // Given
    final app = AppRobot(tester);
    await app.pumpWithFakes(
      overrides: [
        progressRepoProvider.overrideWithValue(InMemoryProgressRepository()),
      ],
    );

    // When
    await app.selectVariant('hexa_lines');

    // Then
    app.expectBoardVisible();
    app.expectScore(0);
  });
}
```

---

## 6. Casos borde e invariantes obligatorios

- **Motor y tablero genéricos:** tablero vacío, tablero lleno, pieza que encaja exactamente en el borde / sobresale del borde, rotación en múltiplos de 60° con wraparound (invariante 6×60° = identidad), simetría de vecinos, inmutabilidad tras `withCell`/`place`, terminación del bucle de resolución (`MAX_RESOLUTION_STEPS`), motor probado con `FakeCell`.
- **Undo / Redo:** deshacer con historial vacío, deshacer/rehacer tras spawn aleatorio restaurando `RandomSnapshot`, límite 1 en Hexa Merge vs ilimitado en Hexa Fit, Hexa Lines sin capacidad `IUndoable`.
- **Hexa Lines:** eliminación simultánea en los 3 ejes (combos), recarga de bandeja tras consumir las 3 piezas, derrota cuando ninguna pieza cabe.
- **Hexa Fit:** cobertura exacta de la figura (victoria), huecos o solapamientos rechazados, rotación y retiro de piezas, cálculo de 1–3 estrellas por movimientos y tiempo, validación de área al cargar los ≥ 15 niveles JSON.
- **Hexa Merge:** orden de cadena de fusiones en un solo deslizamiento (sin doble fusión en el mismo turno), movimiento que no altera el tablero rechazado (sin spawn), victoria al alcanzar la ficha objetivo, derrota sin movimientos válidos.
- **Progreso y sincronización (`BR-G1`–`BR-G5`):** modo invitado offline, monotonicidad del progreso, aislamiento entre cuentas, fusión invitado → cuenta, dimensión `gameId` obligatoria en contratos y persistencia.

---

## 7. CI y política de cobertura

- **En cada PR (GitHub Actions):**
  1. Ejecutar todas las suites (`domain`, `application`, `adapters`, `integration`, `contracts`, `widget`).
  2. Verificar pureza de imports en `lib/domain/**` ([ADR-0002](adr/0002-domain-purity.md)) y `lib/adapters/**` ([ADR-0003](adr/0003-presentation-mvvm.md)).
- **Cobertura informativa:** CI reporta la cobertura de líneas como métrica visible, **sin umbral numérico duro** (evita incentivar pruebas cosméticas de getters). El criterio de completitud es conductual: todo camino generado por IA y todo caso borde/requisito relevante debe tener prueba.

---

## 8. Checklist antes de dar por hecho un test

- [ ] ¿Sigue AAA (Given / When / Then) y se lee claramente en lenguaje del problema?
- [ ] ¿El nombre sigue `should_<expected_result>_when_<condition>` en inglés?
- [ ] ¿Verifica estado/resultado (y solo usa `mocktail` en fronteras no gestionadas o AOP)?
- [ ] ¿Usa builders/scenarios/harnesses cuando reducen ruido, sin sobre-ingeniería en VOs simples?
- [ ] ¿No depende de `Random()`, `DateTime.now()`, Flutter (en capas puras) ni DB real?
- [ ] ¿Sobreviviría a un refactor interno sin romperse?

---

## 9. Referencias

- V. Khorikov, *Unit Testing: Principles, Practices, and Patterns*, caps. 2–4.
- R. C. Martin, *Clean Architecture*, cap. 28 (*The Test Boundary*).
- [ADR-0002: Domain layer is pure Dart](adr/0002-domain-purity.md)
- [ADR-0003: MVVM with Flutter-free ViewModels](adr/0003-presentation-mvvm.md)
- [ADR-0004: Hybrid layered testing strategy without real DB](adr/0004-testing-strategy.md)
