# UC-010: Reintentar nivel o iniciar nueva partida tras finalizar

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-010  
* **Title:** Reintentar nivel o iniciar nueva partida tras finalizar  
* **Actor(s):** Jugador  
* **Goal:** Reiniciar de inmediato el mismo nivel o comenzar una nueva partida en una variante sin fin desde la pantalla de resultado.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-006, RF-007.

**Preconditions:**

* La partida acaba de finalizar (victoria o derrota) y se muestra la pantalla de resultado.

**Trigger:** El jugador pulsa "Reintentar" o "Nueva partida".

**Main Success Scenario:**

1. El sistema confirma que el resultado de la partida finalizada ya fue evaluado y guardado localmente respetando BR-G3.  
2. El sistema inicia una nueva partida limpia del mismo nivel o variante (**UC-003**).

**Alternate Flows:**

* **A1 (Paso 1 — Resultado inferior a récord previo):** El jugador completó el nivel con menos estrellas o menor puntaje que un intento previo. El sistema conserva el mejor resultado anterior.

**Exception Flows:**

* **E1 (Paso 2 — Error al recargar nivel):** El sistema muestra un mensaje de error localizado y redirige a **UC-002** (o **UC-001**).

**Postconditions:**

* **Success:** Se ha iniciado una partida limpia con puntaje `0` y el mejor progreso histórico permanece intacto.  
* **Failure:** El jugador vuelve a la pantalla anterior y el progreso histórico permanece intacto.

**Business Rules:**

* **BR-010-1:** Aplica BR-G3.

**Acceptance Criteria:**

* **AC-010-1 (Reintentar sin degradar estrellas — Happy Path \+ A1):**  
  * **Given** el jugador completó previamente el nivel 1 de `hexa_fit` con 3 estrellas y acaba de re-completarlo con 1 estrella  
  * **When** pulsa "Reintentar"  
  * **Then** el nivel 1 inicia limpio desde `00:00`  
  * **And** el progreso guardado del nivel 1 sigue registrando 3 estrellas.
