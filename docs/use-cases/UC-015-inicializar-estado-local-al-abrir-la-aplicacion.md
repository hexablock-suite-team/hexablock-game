# UC-015: Inicializar estado local al abrir la aplicación *(Flujo de arranque del sistema)*

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-015  
* **Title:** Inicializar estado local al abrir la aplicación  
* **Actor(s):** Jugador (al abrir la aplicación)  
* **Goal:** Dejar disponibles las preferencias y el progreso local correspondiente al perfil activo (invitado o cuenta con sesión vigente) antes de mostrar la pantalla de inicio.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-007, RNF-15.

**Preconditions:**

* La aplicación ha sido lanzada en el dispositivo.

**Trigger:** Apertura de la aplicación.

**Main Success Scenario:**

1. El sistema carga las preferencias locales (idioma y audio) y verifica si existe una sesión autenticada vigente.  
2. El sistema carga el progreso local de las tres variantes correspondiente al perfil activo (invitado o usuario autenticado).  
3. El sistema presenta la pantalla de inicio (**UC-001**).

**Alternate Flows:**

* **A1 (Paso 2 — Primera ejecución):** No existen datos previos; el sistema inicializa progreso vacío para las tres variantes sin errores.

**Exception Flows:**

* **E1 (Paso 2 — Datos locales corruptos):** Si hay sesión activa y conexión, el sistema restaura el progreso desde el servidor (**UC-016**); de lo contrario, inicializa progreso vacío y permite jugar.

**Postconditions:**

* **Success:** La pantalla de inicio muestra las preferencias aplicadas y el progreso válido de las tres variantes.  
* **Failure:** La aplicación abre en estado limpio funcional sin bloquearse.

**Business Rules:**

* **BR-015-1:** Aplican BR-G1 y BR-G5.

**Acceptance Criteria:**

* **AC-015-1 (Primera ejecución — A1):**  
  * **Given** la aplicación se instala por primera vez sin datos locales  
  * **When** el jugador abre la aplicación  
  * **Then** el sistema muestra la pantalla de inicio con progreso en cero para las 3 variantes y sin errores.  
* **AC-015-2 (Recuperación ante corrupción con sesión activa — E1):**  
  * **Given** los datos locales de progreso están corruptos pero el jugador tiene sesión activa y conexión  
  * **When** abre la aplicación  
  * **Then** el sistema recupera el progreso desde la nube y lo muestra en la pantalla de inicio.
