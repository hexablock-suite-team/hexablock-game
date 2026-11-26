# UC-008: Reanudar partida

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-008  
* **Title:** Reanudar partida  
* **Actor(s):** Jugador  
* **Goal:** Retomar una partida pausada exactamente desde el punto en que se detuvo.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-008, RF-035.

**Preconditions:**

* La partida se encuentra en estado de pausa.

**Trigger:** El jugador pulsa "Reanudar" en el menú de pausa.

**Main Success Scenario:**

1. El sistema cierra el menú de pausa.  
2. El sistema reanuda la música de fondo únicamente si no está silenciada en ajustes.  
3. El sistema reactiva el cronómetro (si aplica) desde el valor exacto en que se detuvo y habilita la interacción sobre el tablero.

**Alternate Flows:**

* Ninguno.

**Exception Flows:**

* **E1 (Paso 1 — Partida ya activa):** El sistema ignora la solicitud.

**Postconditions:**

* **Success:** La partida está activa con el mismo tablero, piezas, puntaje, historial y tiempo previo a la pausa.  
* **Failure:** El estado de la partida permanece sin cambios.

**Business Rules:**

* **BR-008-1:** Reanudar nunca modifica el puntaje ni el contador de movimientos.

**Acceptance Criteria:**

* **AC-008-1 (Reanudación limpia — Happy Path):**  
  * **Given** una partida de `hexa_fit` pausada en `00:25` con música silenciada en ajustes  
  * **When** el jugador pulsa "Reanudar"  
  * **Then** el menú de pausa desaparece, el cronómetro continúa desde `00:25`, el tablero acepta movimientos  
  * **And** la música permanece silenciada.
