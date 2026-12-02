# UC-007: Pausar partida

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-007  
* **Title:** Pausar partida  
* **Actor(s):** Jugador, Entorno del Dispositivo (secundario)  
* **Goal:** Congelar temporalmente una partida activa y su cronómetro sin perder el avance actual.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-035.

**Preconditions:**

* Existe una partida activa en curso (no finalizada).

**Trigger:** El jugador pulsa "Pausa", o el Entorno del Dispositivo envía la aplicación a segundo plano.

**Main Success Scenario:**

1. El sistema detiene la interacción sobre el tablero y congela el cronómetro (si aplica).  
2. El sistema pausa la música de fondo.  
3. El sistema oculta el tablero y muestra el menú de pausa con las opciones: "Reanudar" (**UC-008**), "Ajustes" (**UC-018**) y "Salir" (**UC-009**). Mientras **UC-018** no exista, "Ajustes" se omite; "Salir" abandona la partida igual que la acción "Volver" (las variantes sin fin conservan su **SavedSession**).

**Alternate Flows:**

* **A1 (Paso 1 — Pausa durante resolución):** Si la pausa ocurre durante una resolución de jugada, el sistema completa la resolución atómica y entra en pausa inmediatamente después.  
* **A2 (Paso 1 — Segundo plano):** Al regresar la app a primer plano, la partida permanece pausada hasta que el jugador pulse "Reanudar".  
* **A3 (Paso 1 — Ya pausada):** Si la partida ya estaba pausada, el sistema no realiza cambios.

**Exception Flows:**

* **E1 (Paso 3 — Cierre abrupto del dispositivo):** El sistema operativo termina la app mientras está pausada. En variantes por niveles (`hexa_fit`) el avance parcial no se conserva; en variantes sin fin solo se conserva si el equipo implementó guardado de estado parcial (**UC-003 A1**).

**Postconditions:**

* **Success:** La partida está en estado pausado, el cronómetro detenido, el tablero bloqueado y el estado de juego intacto.  
* **Failure:** No aplica (pausar no puede fallar ni corromper el estado).

**Business Rules:**

* **BR-007-1:** El tiempo transcurrido en pausa nunca suma al cronómetro de `hexa_fit`.  
* **BR-007-2:** La pausa está disponible en las tres variantes mientras la partida está en curso, pero nunca en pantallas de victoria o derrota.
* **BR-007-3:** Mientras la partida está pausada, el sistema rechaza movimientos, deshacer y rehacer. Si una jugada enviada antes de pausar termina durante la pausa, la partida sigue pausada, salvo que esa jugada la finalice: entonces se muestra la pantalla de victoria o derrota.

**Acceptance Criteria:**

* **AC-007-1 (Cronómetro congelado en `hexa_fit` — Happy Path):**  
  * **Given** una partida activa de `hexa_fit` con el cronómetro en `00:25`  
  * **When** el jugador pulsa "Pausa" y espera 10 segundos  
  * **Then** el cronómetro sigue en `00:25`, la música de fondo está pausada y el menú de pausa está visible.  
* **AC-007-2 (Paso a segundo plano — A2):**  
  * **Given** una partida activa en cualquiera de las 3 variantes  
  * **When** la aplicación pasa a segundo plano y luego vuelve a primer plano  
  * **Then** la partida aparece en menú de pausa y el tablero no acepta movimientos hasta pulsar "Reanudar".
