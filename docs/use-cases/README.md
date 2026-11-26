# Casos de Uso — HexaBlock Suite

**Versión:** 3.1 (Recorte sin Hexa Sort — Trazabilidad RF corregida y Criterios Given/When/Then)  
**Estado general:** Reviewed — Pendiente de decisiones marcadas con `[DECISIÓN DEL EQUIPO]`  
**Proyecto:** HexaBlock Suite (`hexa_lines`, `hexa_fit`, `hexa_merge`)  
**Fuente consolidada:** [`USE_CASE_SPEC.md`](../../USE_CASE_SPEC.md)

Este directorio contiene la especificación dividida en un archivo por caso de uso, según la
nota de organización de AI Unified Process (Cap. 2 y Cap. 9). Cada archivo describe únicamente
el comportamiento observable del sistema; la arquitectura y los contratos internos viven en
`CLAUDE.md` / `AGENTS.md` y `REQUIREMENTS_CATALOG.md`.

- [1. Principios de Especificación y Convenciones](./00-principles-and-conventions.md)

## Índice de casos de uso

| ID | Caso de uso | Actor(es) | Estado |
| :---- | :---- | :---- | :---- |
| [UC-001](./UC-001-seleccionar-variante-de-juego.md) | Seleccionar variante de juego | Jugador | Reviewed |
| [UC-002](./UC-002-explorar-lista-de-niveles.md) | Explorar lista de niveles | Jugador | Reviewed |
| [UC-003](./UC-003-iniciar-partida.md) | Iniciar partida | Jugador | Reviewed |
| [UC-004](./UC-004-realizar-movimiento.md) | Realizar movimiento | Jugador | Reviewed |
| [UC-005](./UC-005-deshacer-movimiento.md) | Deshacer movimiento | Jugador | Reviewed |
| [UC-006](./UC-006-rehacer-movimiento.md) | Rehacer movimiento | Jugador | Reviewed |
| [UC-007](./UC-007-pausar-partida.md) | Pausar partida | Jugador, Entorno del Dispositivo (secundario) | Reviewed |
| [UC-008](./UC-008-reanudar-partida.md) | Reanudar partida | Jugador | Reviewed |
| [UC-009](./UC-009-abandonar-partida-en-curso.md) | Abandonar partida en curso | Jugador, Entorno del Dispositivo (secundario) | Reviewed |
| [UC-010](./UC-010-reintentar-nivel-o-iniciar-nueva-partida-tras-finalizar.md) | Reintentar nivel o iniciar nueva partida tras finalizar | Jugador | Reviewed |
| [UC-011](./UC-011-avanzar-al-siguiente-nivel.md) | Avanzar al siguiente nivel | Jugador | Reviewed |
| [UC-012](./UC-012-crear-cuenta-de-usuario.md) | Crear cuenta de usuario | Jugador | Reviewed |
| [UC-013](./UC-013-iniciar-sesion.md) | Iniciar sesión | Jugador, Administrador | Reviewed |
| [UC-014](./UC-014-cerrar-sesion.md) | Cerrar sesión | Jugador | Reviewed |
| [UC-015](./UC-015-inicializar-estado-local-al-abrir-la-aplicacion.md) | Inicializar estado local al abrir la aplicación *(Flujo de arranque del sistema)* | Jugador (al abrir la aplicación) | Reviewed |
| [UC-016](./UC-016-sincronizar-progreso.md) | Sincronizar progreso | Jugador | Reviewed |
| [UC-017](./UC-017-consultar-clasificacion-global.md) | Consultar clasificación global | Jugador | Reviewed |
| [UC-018](./UC-018-configurar-preferencias-de-la-aplicacion.md) | Configurar preferencias de la aplicación | Jugador | Reviewed |
| [UC-019](./UC-019-publicar-o-actualizar-definicion-de-nivel.md) | Publicar o actualizar definición de nivel | Administrador | Reviewed |

## Matriz de Trazabilidad

### Actores vs. Casos de Uso

| Actor | Casos de Uso |
| :---- | :---- |
| **Jugador** | UC-001 a UC-018 |
| **Administrador** | UC-013, UC-019 |
| **Entorno del Dispositivo** | UC-007, UC-009 |

### Cobertura de Requisitos Funcionales (sin variante C — Hexa Sort)

| Área Funcional | Requisitos Vinculados | Casos de Uso |
| :---- | :---- | :---- |
| Acceso y cuentas | RF-001, RF-002, RF-003, RF-010 | UC-012, UC-013, UC-014 |
| Navegación y selección | RF-004, RF-005, RF-016 | UC-001, UC-002 |
| Ciclo de partida y jugabilidad | RF-017 a RF-019, RF-021 a RF-034, RF-045 a RF-051 | UC-003, UC-004, UC-005, UC-006 |
| Pausa, salida y cierre de partida | RF-006, RF-020, RF-021, RF-035, RF-045 | UC-007, UC-008, UC-009, UC-010, UC-011 |
| Progreso, sincronización y ranking | RF-007, RF-011, RF-012, RF-015 | UC-015, UC-016, UC-017 |
| Preferencias (audio e idioma) | RF-008, RF-009 | UC-018 |
| Gestión remota de niveles | RF-013, RF-014, RF-015, RF-028, RF-029 | UC-019, UC-002 |
