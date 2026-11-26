# Catálogo de Requisitos Clasificados (FR, NFR, C)

## Requerimientos Funcionales

**Cliente**

| ID | Descripción |
| :---: | ----- |
| RF-001 | Pantalla de iniciar sesión, crear cuenta o jugar como invitado |
| RF-002 | Pantalla de crear cuenta |
| RF-003 | Pantalla de inicio de sesión |
| RF-004 | Pantalla de inicio con nombre, ajustes. |
| RF-005 | Selección de niveles (Fit y Sort) con indicador de progreso y niveles bloqueados. |
| RF-006 | Pantalla de victoria (puntaje, siguiente nivel o nueva partida) y de derrota (reintentar). |
| RF-007 | Persistencia local del progreso por variante: niveles, estrellas y puntajes. |
| RF-008 | Efectos de sonido y música de fondo, con opción de silenciar. |
| RF-009 | Al menos dos idiomas: español e inglés. |

**Backend**

| ID | Descripción | Criterio de aceptación |
| :---: | ----- | ----- |
| RF-010 | Registro e inicio de sesión con JWT. |  |
| RF-011 | Sincronización de progreso con `gameId` obligatorio (una entrada por usuario y variante). |  |
| RF-012 | Leaderboard por `gameId` y, en variantes por niveles, por nivel. | Definir quién va primero en el ranking cuando dos o más jugadores tengan el mismo puntaje.  |
| RF-013 | Obtener y actualizar niveles de Fit y Sort desde el servidor, con un esquema genérico y una sección por `gameId`. |  |
| RF-014 | Documentación Swagger/OpenAPI. |  |
| RF-015 | Errores HTTP y respuestas consistentes. |  |

### Generales (Motor y ciclo de vida)

| ID | Descripción |
| :---: | ----- |
| RF-016 | La aplicación debe proveer una pantalla inicial con selector para inicializar cualquiera de las cuatro variantes (Hexa Lines, Hexa Fit, Hexa Sort, Hexa Merge) utilizando un único orquestador |
| RF-017 | El motor debe ejecutar la secuencia de turno de forma agnóstica a la variante: recibir movimiento, validar según IGameRules, aplicar cambio de estado, ejecutar resolución, acumular puntaje y evaluar condiciones de fin de partida. |
| RF-018 | El motor debe modelar la topología del tablero (HexBoard\<TCell\>) mediante coordenadas axiales (q, r), calculando de forma pura la vecindad en 6 direcciones, recorridos por ejes y rotación sin acoplamiento a componentes visuales |
| RF-019 | La generación aleatoria debe ser **inyectable y reproducible** (semilla) para poder probar el juego de forma determinista.  |
| RF-020 | Colocación de las piezas libre sin gravedad. En HexaMerge el deslizamiento de las piezas |
| RF-021 | Poder salir y que se guarde el progreso |

### Variante A — Hexa Lines (partida sin fin)

| ID | Descripción |
| :---: | ----- |
| RF-022 | Operar sobre un tablero hexagonal regular de radio 4 (61 celdas) en modo de partida continua con registro de puntuación máxima. |
| RF-023 | Generar y desplegar una bandeja con 3 piezas compuestas por agrupaciones de hexágonos para colocar en el tablero |
| RF-024 | Detectar y eliminar automáticamente líneas completas de celdas ocupadas en cualquiera de los 3 ejes hexagonales tras la colocación de una pieza. |
| RF-0025 | Calcular el puntaje sumando los hexágonos colocados y aplicando bonificaciones por eliminación simultánea de múltiples líneas o rachas consecutivas. |
| RF-026 | Declarar el fin de partida cuando ninguna de las piezas disponibles en la bandeja pueda ser ubicada en las casillas libres del tablero. |
| RF-027 | Al utilizar todas las piezas se genere una nueva bandeja aleatoria. |

### Variante B — Hexa Fit (encaje exacto)

| ID | Descripción |
| :---: | ----- |
| RF-028 | Presentar un menú de selección de al menos 15 niveles progresivos con tableros de figuras delimitadas cargados desde archivos de configuración JSON/YAML. |
| RF-029 | El motor debe encargarse de construir a partir de los archivos el tablero y las piezas del nivel seleccionado |
| RF-030 | Permitir al jugador colocar piezas en el tablero, retirarlas hacia la bandeja y rotarlas en ángulos de 60°. |
| RF-031 | Registrar cada acción en una pila de comandos (Command) para permitir revertir y rehacer movimientos de forma ilimitada dentro del nivel. |
| RF-032 | Evaluar la condición de victoria únicamente cuando todas las casillas del tablero delimitado estén cubiertas exactamente sin huecos ni piezas sobrantes. |
| RF-033 | Asignar de 1 a 3 estrellas al completar el nivel evaluando métricas como el tiempo transcurrido (ITimed) y el número de movimientos requeridos. |
| RF-034 | Permitir al jugador poner el nivel en pausa (por el tiempo) |

### Variante C — Hexa Sort (apilado y fusión por color) - [DEPRECATED - NO SE VA A IMPLEMENTAR]

| ID | Descripción |
| :---: | ----- |
| RF-035 | Cargar al menos 10 niveles configurables donde la victoria requiere completar un número determinado de pilas de color. |
| RF-036 | El motor debe encargarse de construir a partir de los archivos las piezas en el tablero del nivel seleccionado |
| RF-037 | El motor debe encargarse de generar las piezas aleatoriamente que irán en la bandeja y poner otra cuando esta se utilice |
| RF-038 | Permitir al jugador seleccionar y ubicar una nueva pila de fichas proveniente de la bandeja dentro de una celda vacía del tablero (radio 2 / 19 celdas) |
| RF-039 | Ejecutar la transferencia automática de fichas del mismo color ubicadas en la cima de pilas adyacentes hacia la pila receptora que posea la mayor cantidad de ese color, iterando en cascada. |
| RF-040 | Desintegrar automáticamente una pila del tablero cuando acumule 10 o más fichas del mismo color, contabilizándola como una meta alcanzada para el nivel. |
| RF-041 | Anunciar la victoria al llegar al número de metas cumplidas del nivel |
| RF-042 | Declarar la derrota cuando todas las celdas del tablero queden ocupadas sin posibilidad de generar transferencias en cascada. |

### Variante D — Hexa Merge (fusión numérica en 6 direcciones)

| ID | Descripción |
| :---: | ----- |
| RF-043 | Operar sobre un tablero hexagonal regular de radio 2 en modo de partida continua con registro de puntuación máxima. |
| RF-044 | Generar piezas aleatorias (potencias de 2\) y posiciones para iniciar la partida |
| RF-045 | Permitir deslizar todas las fichas numéricas (potencias de 2\) simultáneamente en cualquiera de las 6 direcciones axiales hasta alcanzar el borde o chocar con otra ficha. |
| RF-046 | Fusionar en una sola ficha de valor doble ($2x$) dos fichas de igual valor ($x$) que colisionen durante el desplazamiento en la misma dirección.  |
| RF-047 | Generar automáticamente una nueva ficha con valor 2 o 4 en una casilla vacía aleatoria tras cada movimiento válido que modifique el estado del tablero. |
| RF-048 | Permitir revertir únicamente el último movimiento ejecutado para restaurar el estado anterior del tablero. |
| RF-049 | Declarar victoria al generar la ficha objetivo (ej. 2048\) y derrota cuando no existan movimientos posibles que alteren el tablero. |

## Requerimientos No Funcionales

| ID | Cualidad | Requisito | Verificación |
| ----- | ----- | ----- | ----- |
| RNF-01 | Extensibilidad | Agregar una quinta variante solo exige clases o configuración nuevas, sin tocar el motor | `EXTENSIBILITY.md` y prueba oral en la defensa |
| RNF-02 | Mantenibilidad | Clean Architecture con dependencias sólo hacia el dominio | Diagrama de capas y regla de importación en CI \[P\] |
| RNF-03 | Mantenibilidad | SOLID aplicado, con un ejemplo concreto por principio en el README | Revisión del README |
| RNF-04 | Testabilidad | El motor se prueba con una celda de prueba (test double), sin depender de ninguna variante | Pruebas unitarias del dominio |
| RNF-05 | Testabilidad | Pruebas unitarias con patrón AAA y nombres `should_X_when_Y`, repositorios y semilla simulados  Suite de pruebas |
| RNF-06 | Testabilidad | Pruebas de integración (casos de uso con BD en memoria, endpoints con filtro por `gameId`) y de widget/navegación | Suite de pruebas |
| RNF-07 | Interoperabilidad | Pruebas de contrato cliente-backend con Pact (recomendado) | Contratos en CI |
| RNF-08 | Observabilidad | Al menos un aspecto transversal (logging, caché, seguridad, etc.) implementado con decoradores o proxies, sin librerías AOP y documentado en el README | El aspecto aplica a las cuatro variantes |
| RNF-09 | Seguridad | JWT, sin credenciales ni claves en el repo ni en los prompts de IA | Revisión del repo |
| RNF-10 | Seguridad | Contraseñas con hash y validación de entradas en la API | Pruebas de integración |
| RNF-11 | Instalabilidad | Ejecutable funcional (Android o iOS) con las cuatro variantes, publicado como Release \[E 8\] | Release en GitHub |
| RNF-12 | Deployability | Pruebas automáticas en cada pull request con GitHub Actions | Pipeline en verde |
| RNF-14 | Rendimiento | Resolución de cascadas y líneas sin retrasos perceptibles en un celular de gama media | Prueba manual o perfilado |
| RNF-15 | Disponibilidad offline | Se puede jugar y guardar progreso sin conexión, y sincronizar después | Prueba manual con modo avión |
| RNF-16 | Localización | Textos fuera del código, con español e inglés | Cambio de idioma en ajustes |
| RNF-17 | Documentación | README en inglés en ambos repos, diagramas con imagen y fuente editable, `AI_USAGE.md` | Lista de entregables |
| RNF-18 | Trazabilidad | Commits frecuentes para identificar el código asistido por IA | Historial de Git |

## Restricciones

| ID | Descripción |
| :---: | ----- |
| C-001 | Flutter con Dart 3.3+ para el cliente. |
| C-002 | NestJS con PostgreSQL en el servidor y SQLite en local. |
| C-003 | Clean Architecture y lenguaje con genéricos (`GameEngine<TCell, TMove, TState>`). |
| C-004 | Trabajo en equipo, con aportes de todos los integrantes |
| C-005 | Uso de IA permitido solo con documentación; hay que poder explicar todo el código en la defensa |
| C-006 | Fecha de entrega: lunes 14 de diciembre de 2026 |
