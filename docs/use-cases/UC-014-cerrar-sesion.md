# UC-014: Cerrar sesión

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-014  
* **Title:** Cerrar sesión  
* **Actor(s):** Jugador  
* **Goal:** Finalizar la sesión autenticada actual y regresar al modo invitado de forma segura sin mezclar datos entre cuentas.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-004, RF-010, RNF-09.

**Preconditions:**

* El jugador tiene una sesión autenticada activa.

**Trigger:** El jugador pulsa "Cerrar sesión" en ajustes, o la sesión expira durante una operación autenticada.

**Main Success Scenario:**

1. Si hay conexión a internet, el sistema intenta sincronizar cualquier progreso pendiente de la cuenta antes de cerrar (**UC-016**).  
2. El sistema elimina las credenciales de sesión vigentes en el dispositivo y desvincula de la vista activa el perfil de la cuenta cerrada (respetando BR-G5).  
3. El sistema regresa al jugador a la pantalla de inicio en modo invitado.

**Alternate Flows:**

* **A1 (Paso 1 — Sin conexión con progreso pendiente):** El sistema advierte que hay progreso sin sincronizar y solicita confirmación; si el jugador confirma, cierra la sesión local igualmente.  
* **A2 (Paso 2 — Cierre por expiración de sesión):** El sistema muestra el aviso "Sesión expirada", finaliza la sesión y ofrece la opción de iniciar sesión nuevamente (**UC-013**).

**Exception Flows:**

* Ninguno: el cierre de sesión local siempre debe poder completarse.

**Postconditions:**

* **Success:** No existe sesión autenticada activa, las funciones autenticadas (como el leaderboard) requieren nuevo inicio de sesión y los datos de la cuenta cerrada no contaminan futuras sesiones de otro usuario (BR-G5).  
* **Failure:** No aplica.

**Business Rules:**

* **BR-014-1:** Aplica BR-G5. El progreso local del modo invitado se conserva separado del progreso asociado a cuentas autenticadas.

**Acceptance Criteria:**

* **AC-014-1 (Cierre de sesión con conexión — Happy Path):**  
  * **Given** un Jugador autenticado con progreso pendiente y conexión a internet  
  * **When** pulsa "Cerrar sesión"  
  * **Then** el sistema sincroniza el progreso pendiente, elimina la sesión local y regresa a la pantalla de inicio en modo invitado.  
* **AC-014-2 (Expiración de sesión — A2):**  
  * **Given** un Jugador cuya sesión ha expirado  
  * **When** intenta ejecutar una operación que requiere autenticación  
  * **Then** el sistema muestra "Sesión expirada", pasa a modo invitado y ofrece iniciar sesión.
