# UC-003: Iniciar partida

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-003  
* **Title:** Iniciar partida  
* **Actor(s):** Jugador  
* **Goal:** Comenzar una partida limpia (o retomar una partida sin fin pendiente, si el equipo decide soportar reanudación) con el tablero, piezas e indicadores inicializados.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-016, RF-018, RF-019, RF-021, RF-022, RF-029, RF-045, RF-046.

**Preconditions:**

* Se ha seleccionado una variante válida.  
* Si la variante es `hexa_fit`, el nivel seleccionado existe y está desbloqueado.

**Trigger:** El jugador selecciona un nivel en **UC-002** o una variante sin fin en **UC-001**.

**Main Success Scenario:**

1. El sistema construye el tablero correspondiente a la variante o nivel seleccionado.  
2. El sistema genera o carga las piezas o fichas iniciales según las reglas de la variante.  
3. El sistema inicializa el puntaje en `0`, el historial de movimientos vacío y, en `hexa_fit`, el cronómetro en `00:00`.  
4. El sistema muestra la pantalla de juego activa y habilita la interacción del jugador.

**Alternate Flows:**

* **A1 (Paso 1 — Partida sin fin guardada previamente):** Existe una partida sin fin guardada para `hexa_lines` o `hexa_merge`.  
  1. El sistema ofrece al jugador elegir entre "Continuar" o "Nueva partida".  
  2. Si elige "Continuar", el sistema restaura el tablero, la bandeja/fichas y el puntaje guardado y pasa al paso 4\.  
  3. Si elige "Nueva partida", el sistema descarta el estado guardado y continúa desde el paso 1\.

**Exception Flows:**

* **E1 (Paso 1 — Nivel corrupto o incompleto):** La definición del nivel seleccionado no cumple el esquema válido. El sistema informa que no fue posible abrir el nivel y regresa al jugador a **UC-002**.

**Postconditions:**

* **Success:** Existe una partida activa en estado jugable con tablero, piezas iniciales y métricas inicializadas conforme a la variante.  
* **Failure:** No se crea ninguna partida activa, el progreso histórico permanece intacto y el jugador vuelve a la pantalla anterior.

**Business Rules:**

* **BR-003-1 (`hexa_lines`):** Tablero hexagonal regular de radio $4$ ($61$ celdas vacías) y bandeja inicial de $3$ poli-hexágonos (de $1$ a $5$ celdas cada uno).  
* **BR-003-2 (`hexa_fit`):** Tablero con la figura cerrada exacta del nivel y el conjunto fijo de piezas cuya suma de celdas iguala el área de la figura.  
* **BR-003-3 (`hexa_merge`):** Tablero hexagonal regular de radio $2$ ($19$ celdas) con `2` fichas iniciales (valor $2$ o $4$) en celdas aleatorias distintas.  
* **BR-003-4 (Determinismo):** Toda generación aleatoria utiliza una fuente inyectable con semilla; dada la misma semilla y secuencia de movimientos, la partida produce exactamente las mismas piezas y posiciones.

**Acceptance Criteria:**

* **AC-003-1 (Inicio determinista de `hexa_lines` — Happy Path):**  
  * **Given** se selecciona `hexa_lines` con una semilla fija `S`  
  * **When** el jugador inicia una nueva partida  
  * **Then** el sistema muestra un tablero vacío de 61 celdas, puntaje `0` y 3 piezas en la bandeja  
  * **And** iniciar otra partida con la misma semilla `S` genera exactamente las mismas 3 piezas iniciales.  
* **AC-003-2 (Inicio de nivel en `hexa_fit` — Happy Path):**  
  * **Given** el nivel 1 de `hexa_fit` está desbloqueado y tiene una figura de 12 celdas  
  * **When** el jugador inicia el nivel 1  
  * **Then** el tablero muestra exactamente las 12 celdas de la figura vacías, la bandeja muestra todas las piezas del nivel (sumando 12 celdas) y el cronómetro inicia en `00:00`.  
* **AC-003-3 (Inicio de `hexa_merge` — Happy Path):**  
  * **Given** se selecciona `hexa_merge` sin partida pendiente y con semilla fija `S`  
  * **When** inicia la partida  
  * **Then** el tablero de 19 celdas contiene exactamente 2 fichas con valor 2 o 4 y puntaje `0`.  
* **AC-003-4 (Nivel con datos corruptos — E1):**  
  * **Given** el archivo de configuración del nivel 4 de `hexa_fit` está incompleto o corrupto  
  * **When** el jugador intenta iniciar el nivel 4  
  * **Then** el sistema muestra un mensaje de error localizado, no inicia partida y devuelve al jugador a la lista de niveles.
