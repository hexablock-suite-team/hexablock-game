# UC-012: Crear cuenta de usuario

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-012  
* **Title:** Crear cuenta de usuario  
* **Actor(s):** Jugador  
* **Goal:** Registrar una cuenta nueva para respaldar el progreso en la nube y participar en la clasificación global.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-001, RF-002, RF-010, RNF-09, RNF-10.

**Preconditions:**

* El jugador no tiene una sesión autenticada activa.

**Trigger:** El jugador selecciona "Crear cuenta" desde la pantalla de bienvenida, ajustes o al intentar ver el leaderboard.

**Main Success Scenario:**

1. El sistema muestra el formulario solicitando nombre de usuario, correo electrónico y contraseña.  
2. El jugador ingresa los datos y envía el formulario.  
3. El sistema valida el formato de los campos y verifica que el nombre de usuario y el correo no estén registrados.  
4. El sistema crea la cuenta, inicia sesión automáticamente y sincroniza el progreso local de modo invitado hacia la nueva cuenta (**UC-016**).  
5. El sistema muestra confirmación de registro y navega a la pantalla principal (o la pantalla que motivó el registro).

**Alternate Flows:**

* **A1 (Paso 1 — Continuar como invitado):** El jugador cancela y selecciona "Jugar como invitado". El sistema cierra el formulario y abre la pantalla de inicio sin cuenta.

**Exception Flows:**

* **E1 (Paso 3 — Datos con formato inválido):** Correo inválido, usuario vacío o contraseña menor al mínimo (`8` caracteres). El sistema muestra errores específicos por campo y no crea la cuenta.  
* **E2 (Paso 3 — Cuenta duplicada):** El correo o nombre de usuario ya existe. El sistema informa el conflicto y mantiene el formulario editable.  
* **E3 (Paso 4 — Sin conexión o servidor no disponible):** El sistema informa que no es posible registrarse en este momento y permite continuar como invitado.

**Postconditions:**

* **Success:** La cuenta existe en el servidor, la sesión del jugador está autenticada y el progreso local de invitado quedó sincronizado con la cuenta.  
* **Failure:** No se crea ninguna cuenta, no hay sesión activa y el progreso local de invitado permanece intacto.

**Business Rules:**

* **BR-012-1:** Aplica BR-G1.  
* **BR-012-2:** La contraseña se almacena únicamente mediante hash seguro en el servidor y nunca se registra ni devuelve en respuestas.  
* **BR-012-3:** Nombre de usuario y correo electrónico son únicos en el sistema (insensibles a mayúsculas/minúsculas en el correo).

**Acceptance Criteria:**

* **AC-012-1 (Registro exitoso con migración de progreso invitado — Happy Path):**  
  * **Given** un invitado con puntaje máximo `300` en `hexa_lines` y conexión a internet  
  * **When** envía datos válidos y no registrados en "Crear cuenta"  
  * **Then** el sistema crea la cuenta, autentica al jugador y sincroniza `300` en `hexa_lines` hacia su cuenta.  
* **AC-012-2 (Correo duplicado — E2):**  
  * **Given** ya existe una cuenta registrada con `ana@example.com`  
  * **When** el jugador intenta registrarse con `ana@example.com`  
  * **Then** el sistema rechaza el registro indicando que el correo ya está en uso y no inicia sesión.  
* **AC-012-3 (Sin conexión — E3):**  
  * **Given** el dispositivo no tiene acceso a internet  
  * **When** el jugador envía el formulario de registro  
  * **Then** el sistema muestra un aviso de conectividad y ofrece continuar en modo invitado sin perder progreso local.
