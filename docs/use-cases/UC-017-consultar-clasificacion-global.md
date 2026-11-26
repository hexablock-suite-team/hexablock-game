# UC-017: Consultar clasificación global

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-017  
* **Title:** Consultar clasificación global  
* **Actor(s):** Jugador  
* **Goal:** Visualizar el ranking global de una variante (y nivel, si aplica) y la posición propia del jugador.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-012, RF-015, RNF-15.

**Preconditions:**

* El jugador tiene una sesión autenticada activa.

**Trigger:** El jugador abre la pantalla de Clasificación Global (Leaderboard).

**Main Success Scenario:**

1. El jugador selecciona una variante (`gameId`).  
2. Si la variante es `hexa_fit`, el jugador selecciona además el número de nivel.  
3. El sistema solicita y muestra el ranking ordenado por puntaje descendente (y en empate, por fecha de logro ascendente), indicando posición, nombre de usuario y puntaje.  
4. El sistema destaca la fila del jugador autenticado si figura en la clasificación.

**Alternate Flows:**

* **A1 (Paso 3 — Sin puntuaciones registradas):** El sistema muestra un estado vacío invitando al jugador a ser el primero en clasificar.

**Exception Flows:**

* **E1 (Paso 1 — Modo invitado):** El jugador no tiene sesión activa. El sistema informa que la clasificación global requiere cuenta y ofrece "Iniciar sesión" (**UC-013**) o "Crear cuenta" (**UC-012**).  
* **E2 (Paso 3 — Sin conexión o fallo del servidor):** Si existen datos consultados previamente en el dispositivo, el sistema los muestra con un aviso de "Datos sin actualizar"; si no, muestra un mensaje de error con botón "Reintentar".

**Postconditions:**

* **Success:** Se muestra el ranking solicitado correctamente ordenado sin alterar ningún progreso.  
* **Failure:** Se muestra el aviso correspondiente (invitado o sin conexión) sin alterar ningún progreso.

**Business Rules:**

* **BR-017-1:** Aplica BR-G4.  
* **BR-017-2:** En `hexa_lines` y `hexa_merge` el ranking se filtra por `gameId`; en `hexa_fit` se filtra por `gameId` y `levelNumber`.  
* **BR-017-3 (Desempate):** Ante igualdad exacta de puntaje, ocupa la posición superior el jugador cuya marca temporal de logro (`achievedAt`) sea anterior.

**Acceptance Criteria:**

* **AC-017-1 (Orden y desempate por marca temporal — Happy Path \+ BR-017-3):**  
  * **Given** en `hexa_lines` el jugador `Ana` logró `1000` puntos el `2026-12-01T10:00Z` y `Luis` logró `1000` puntos el `2026-12-01T12:00Z`, y `Carlos` logró `1500` puntos  
  * **When** un jugador autenticado consulta el leaderboard de `hexa_lines`  
  * **Then** el orden mostrado es: 1\. `Carlos` (1500), 2\. `Ana` (1000), 3\. `Luis` (1000).  
* **AC-017-2 (Filtro por nivel en `hexa_fit` — BR-017-2):**  
  * **Given** existen puntajes registrados en el nivel 1 y el nivel 2 de `hexa_fit`  
  * **When** el jugador consulta el leaderboard de `hexa_fit` para el nivel 2  
  * **Then** el sistema muestra únicamente los puntajes pertenecientes al nivel 2 de `hexa_fit`.  
* **AC-017-3 (Acceso bloqueado para invitado — E1):**  
  * **Given** el jugador opera en modo invitado  
  * **When** selecciona "Clasificación Global"  
  * **Then** el sistema explica que requiere cuenta y ofrece las opciones "Iniciar sesión" y "Crear cuenta".
