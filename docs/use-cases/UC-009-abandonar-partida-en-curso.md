# UC-009: Abandonar partida en curso

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-009  
* **Title:** Abandonar partida en curso  
* **Actor(s):** Jugador, Entorno del Dispositivo (secundario)  
* **Goal:** Salir de la partida actual hacia la pantalla anterior preservando el progreso correspondiente a la variante.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-007, RF-020, RF-021, RF-045, RNF-15.

**Preconditions:**

* El jugador se encuentra en una partida (activa, pausada o en pantalla de resultado).

**Trigger:** El jugador pulsa "Salir" desde el menú de pausa, el botón de retroceso o la pantalla de resultado.

**Main Success Scenario:**

1. Si la partida sigue en curso, el sistema pausa la partida (**UC-007**) y solicita confirmación de salida.  
2. El jugador confirma que desea salir.  
3. Si la variante es sin fin (`hexa_lines` o `hexa_merge`), el sistema actualiza el puntaje máximo local si el puntaje actual lo supera (y guarda el estado parcial si el equipo adoptó **UC-003 A1**), y dispara sincronización si hay sesión activa (**UC-016**).  
4. El sistema cierra la partida y navega a la pantalla anterior (lista de niveles en `hexa_fit` o pantalla de inicio en `hexa_lines`/`hexa_merge`).

**Alternate Flows:**

* **A1 (Paso 2 — Cancelar salida):** El jugador cancela la confirmación. El sistema mantiene la partida abierta en el menú de pausa.  
* **A2 (Paso 1 — Salida desde pantalla de resultado):** La partida ya finalizó; el sistema omite la confirmación y navega directamente a la pantalla anterior.

**Exception Flows:**

* **E1 (Paso 3 — Error al guardar localmente):** El sistema informa que no se pudo guardar el progreso local pero permite completar la salida para no atrapar al jugador.

**Postconditions:**

* **Success:** La partida está cerrada, el mejor récord histórico queda preservado (BR-G3) y el jugador está en la pantalla anterior.  
* **Failure:** Si cancela, la partida sigue intacta; si falla el guardado, el jugador logra salir igualmente con aviso visible.

**Business Rules:**

* **BR-009-1:** El avance parcial de un nivel inacabado en `hexa_fit` nunca se persiste al salir.

**Acceptance Criteria:**

* **AC-009-1 (Salir de `hexa_lines` con nuevo récord — Happy Path):**  
  * **Given** el jugador tiene un récord previo de `500` en `hexa_lines` y una partida en curso con `720` puntos  
  * **When** pulsa "Salir" y confirma  
  * **Then** el puntaje máximo local se actualiza a `720` y el sistema navega a la pantalla de inicio.  
* **AC-009-2 (Cancelar salida — A1):**  
  * **Given** el jugador pulsó "Salir" durante un nivel de `hexa_fit`  
  * **When** elige "Cancelar" en el diálogo de confirmación  
  * **Then** el diálogo se cierra y la partida continúa pausada con su tablero intacto.  
* **AC-009-3 (Salir de nivel inacabado — BR-009-1):**  
  * **Given** el jugador ha colocado 3 piezas en el nivel 2 de `hexa_fit` sin completarlo  
  * **When** confirma salir  
  * **Then** el nivel 2 sigue marcado como no completado y al abrirlo nuevamente inicia vacío.
