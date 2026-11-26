# UC-001: Seleccionar variante de juego

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-001  
* **Title:** Seleccionar variante de juego  
* **Actor(s):** Jugador  
* **Goal:** Acceder a la lista de niveles o iniciar una partida de una de las tres variantes disponibles.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-004, RF-016, RNF-15, RNF-16.

**Preconditions:**

* La aplicación se encuentra abierta en la pantalla de inicio.

**Trigger:** El jugador selecciona una de las tres variantes mostradas en el selector de juego.

**Main Success Scenario:**

1. El sistema muestra las tres variantes disponibles (`hexa_lines`, `hexa_fit`, `hexa_merge`) con su nombre localizado, vista previa y resumen del progreso o mejor puntaje del jugador.  
2. El jugador selecciona una variante.  
3. Si la variante es basada en niveles (`hexa_fit`), el sistema abre la pantalla de lista de niveles de dicha variante (**UC-002**).  
4. Si la variante es de partida sin fin (`hexa_lines` o `hexa_merge`), el sistema inicia el flujo de partida de dicha variante (**UC-003**).

**Alternate Flows:**

* **A1 (Paso 1 — Sin progreso previo):** El jugador no tiene progreso registrado en una variante. El sistema muestra el progreso en cero (o "Sin récord") y permite seleccionarla con normalidad.

**Exception Flows:**

* **E1 (Paso 1 — Error al leer progreso local):** El almacenamiento local no puede leerse. El sistema muestra las variantes con resumen vacío, avisa de forma no bloqueante que no se pudo cargar el progreso y permite continuar en el paso 2\.

**Postconditions:**

* **Success:** El jugador se encuentra en la pantalla de lista de niveles (**UC-002**) o en la pantalla de partida (**UC-003**) de la variante elegida, y el progreso almacenado permanece intacto.  
* **Failure:** El jugador permanece en la pantalla de inicio y ningún dato de progreso ha sido modificado.

**Business Rules:**

* **BR-001-1:** Aplican BR-G1 y BR-G2.  
* **BR-001-2:** Seleccionar una variante nunca crea, modifica ni elimina datos de progreso.

**Acceptance Criteria:**

* **AC-001-1 (Variante por niveles — Happy Path):**  
  * **Given** el jugador está en la pantalla de inicio con progreso previo en `hexa_fit`  
  * **When** selecciona `hexa_fit`  
  * **Then** el sistema muestra la pantalla de lista de niveles de `hexa_fit`  
  * **And** el progreso almacenado permanece sin cambios.  
* **AC-001-2 (Variante sin fin — Happy Path):**  
  * **Given** el jugador está en la pantalla de inicio sin conexión a internet  
  * **When** selecciona `hexa_lines`  
  * **Then** el sistema inicia el flujo de partida de `hexa_lines` sin errores de red.  
* **AC-001-3 (Sin progreso previo — A1):**  
  * **Given** el jugador nunca ha jugado `hexa_merge`  
  * **When** abre la pantalla de inicio  
  * **Then** el sistema muestra `hexa_merge` con puntaje máximo `0` (o indicador de sin récord) y habilita su selección.  
* **AC-001-4 (Fallo de lectura local — E1):**  
  * **Given** el almacenamiento local de progreso está ilegible  
  * **When** el jugador abre la pantalla de inicio  
  * **Then** el sistema muestra las tres variantes seleccionables con resumen vacío y un aviso no bloqueante.
