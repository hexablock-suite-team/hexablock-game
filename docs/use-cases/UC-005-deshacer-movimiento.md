# UC-005: Deshacer movimiento

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-005  
* **Title:** Deshacer movimiento  
* **Actor(s):** Jugador  
* **Goal:** Revertir el último movimiento válido para restaurar exactamente el estado anterior del tablero, bandeja y puntaje.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-019, RF-032, RF-050.

**Preconditions:**

* La variante activa soporta deshacer (`hexa_fit` o `hexa_merge`).  
* Existe al menos un movimiento reversible disponible dentro del límite de la variante.  
* La partida está activa (o en pantalla de derrota inmediata de `hexa_merge` con el último movimiento reversible disponible).

**Trigger:** El jugador pulsa "Deshacer".

**Main Success Scenario:**

1. El sistema verifica que la variante permite deshacer y que existe un movimiento reversible disponible.  
2. El sistema restaura el tablero, la bandeja y el puntaje al estado exacto previo al último movimiento.  
3. Si la variante es `hexa_fit`, el sistema mueve esa acción al historial de rehacer (**UC-006**).  
4. Si la variante es `hexa_merge`, el sistema restaura también el estado del generador aleatorio al punto previo al movimiento y deshabilita un segundo deshacer consecutivo.  
5. El sistema actualiza la vista del juego con el estado restaurado.

**Alternate Flows:**

* **A1 (Paso 1 — Deshacer desde derrota en `hexa_merge`):** El jugador pulsa "Deshacer" tras el movimiento que causó la derrota. El sistema revierte el estado de derrota, restaura el tablero previo y reactiva la partida.  
* **A2 (Paso 1 — Sin movimientos reversibles):** El historial está vacío o ya se usó el único deshacer consecutivo en `hexa_merge`. El botón "Deshacer" aparece deshabilitado y no produce cambios.

**Exception Flows:**

* **E1 (Paso 1 — Partida pausada o en resolución):** El sistema ignora la solicitud.

**Postconditions:**

* **Success:** El tablero, las piezas y el puntaje coinciden exactamente con el estado previo al movimiento revertido.  
* **Failure:** El estado de la partida permanece sin cambios.

**Business Rules:**

* **BR-005-1:** `hexa_fit` soporta deshacer ilimitado dentro del nivel actual.  
* **BR-005-2:** `hexa_merge` soporta máximo $1$ deshacer consecutivo; deshacer restaura el estado de la semilla/RNG para impedir explotar la generación aleatoria.  
* **BR-005-3:** En `hexa_lines` la opción "Deshacer" no se muestra.

**Acceptance Criteria:**

* **AC-005-1 (`hexa_fit` — Deshacer múltiple):**  
  * **Given** el jugador ha realizado 3 movimientos válidos en `hexa_fit`  
  * **When** pulsa "Deshacer" 3 veces consecutivas  
  * **Then** el tablero vuelve a su estado inicial vacío, las 3 piezas vuelven a la bandeja y el historial de rehacer contiene 3 movimientos.  
* **AC-005-2 (`hexa_merge` — Límite de 1 movimiento y determinismo RNG):**  
  * **Given** el jugador realizó 2 movimientos en `hexa_merge`  
  * **When** pulsa "Deshacer" una vez  
  * **Then** el tablero y puntaje vuelven al estado tras el movimiento 1, el botón "Deshacer" queda deshabilitado  
  * **And** repetir exactamente el mismo deslizamiento genera la misma ficha nueva en la misma celda.  
* **AC-005-3 (`hexa_lines` — Opción no disponible):**  
  * **Given** una partida activa de `hexa_lines`  
  * **When** el jugador visualiza la pantalla de juego  
  * **Then** el control "Deshacer" no está visible ni accesible.
