# UC-006: Rehacer movimiento

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-006  
* **Title:** Rehacer movimiento  
* **Actor(s):** Jugador  
* **Goal:** Reaplicar un movimiento previamente deshecho en una variante que admite deshacer (`hexa_fit`, `hexa_merge`).  
* **Status:** Reviewed  
* **Linked Requirements:** RF-032, RF-033.

**Preconditions:**

* La partida en curso corresponde a una variante que admite deshacer (`hexa_fit` o `hexa_merge`) y está activa.  
* Existe al menos un movimiento en el historial de rehacer sin invalidar.

**Trigger:** El jugador pulsa "Rehacer".

**Main Success Scenario:**

1. El sistema verifica que existe al menos un movimiento disponible para rehacer.  
2. El sistema reaplica el último movimiento deshecho sobre el tablero y actualiza la bandeja, el puntaje y, en `hexa_merge`, la ficha generada y el estado del generador aleatorio.  
3. El sistema verifica si la figura quedó cubierta por completo (disparando victoria si aplica).  
4. El sistema actualiza la vista del juego.

**Alternate Flows:**

* **A1 (Paso 1 — Sin movimientos para rehacer):** No se ha deshecho ningún movimiento o el historial de rehacer fue invalidado por un movimiento nuevo (BR-004-5). El botón "Rehacer" aparece deshabilitado.

**Exception Flows:**

* **E1 (Paso 1 — Partida pausada, en resolución o finalizada):** El sistema ignora la solicitud.

**Postconditions:**

* **Success:** El tablero y la bandeja coinciden exactamente con el estado que existía antes de deshacer el movimiento.  
* **Failure:** El estado de la partida permanece intacto.

**Business Rules:**

* **BR-006-1:** Disponible en las variantes que admiten deshacer: ilimitado en `hexa_fit` y de un paso en `hexa_merge`, mientras exista historial de rehacer. En `hexa_lines` el botón "Rehacer" no se muestra.
* **BR-006-2:** Rehacer no suma al contador de movimientos (**Par**): reproduce el conteo previo al deshacer.

**Acceptance Criteria:**

* **AC-006-1 (Rehacer tras deshacer — Happy Path):**  
  * **Given** el jugador colocó la pieza `A` en `(0, 0)` en `hexa_fit` y luego pulsó "Deshacer"  
  * **When** pulsa "Rehacer"  
  * **Then** la pieza `A` vuelve a quedar colocada en `(0, 0)` y desaparece de la bandeja.  
* **AC-006-2 (Invalidación tras nuevo movimiento — A1):**  
  * **Given** el jugador deshizo la pieza `A` y luego colocó la pieza `B` en otra posición  
  * **When** observa el botón "Rehacer"  
  * **Then** el botón "Rehacer" está deshabilitado y no puede reaplicar la pieza `A`.
* **AC-006-3 (`hexa_merge` — Rehacer de un paso):**  
  * **Given** el jugador deslizó en `hexa_merge` (se fusionaron fichas y apareció una ficha nueva) y luego pulsó "Deshacer"  
  * **When** pulsa "Rehacer"  
  * **Then** el tablero, el puntaje y la ficha generada coinciden exactamente con el estado posterior al deslizamiento, y "Rehacer" queda deshabilitado.
