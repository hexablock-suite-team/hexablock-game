# UC-013: Iniciar sesión

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-013  
* **Title:** Iniciar sesión  
* **Actor(s):** Jugador, Administrador  
* **Goal:** Autenticarse con una cuenta existente para sincronizar progreso y consultar el leaderboard (Jugador) o gestionar niveles (Administrador).  
* **Status:** Reviewed  
* **Linked Requirements:** RF-001, RF-003, RF-010, RF-015, RNF-09, RNF-10.

**Preconditions:**

* Existe una cuenta previamente registrada.  
* No hay sesión activa actualmente.

**Trigger:** El jugador envía sus credenciales desde la pantalla de inicio de sesión, o el administrador envía sus credenciales al endpoint de autenticación.

**Main Success Scenario:**

1. El actor ingresa identificador (correo o nombre de usuario) y contraseña y solicita iniciar sesión.  
2. El sistema valida las credenciales y determina el rol de la cuenta (`PLAYER` o `ADMIN`).  
3. El sistema establece la sesión autenticada.  
4. Si el actor es un Jugador, el sistema sincroniza su progreso local de invitado (si existe) con el progreso de su cuenta (**UC-016**) y lo dirige a la pantalla principal.  
5. Si el actor es un Administrador, el sistema confirma la autenticación habilitando las operaciones de administración (**UC-019**).

**Alternate Flows:**

* **A1 (Paso 1 — Sesión ya activa):** El actor ya tiene sesión vigente; el sistema redirige directamente a la pantalla principal.

**Exception Flows:**

* **E1 (Paso 2 — Credenciales inválidas):** El sistema rechaza el acceso con un mensaje genérico ("Credenciales inválidas") sin indicar si falló el usuario o la contraseña.  
* **E2 (Paso 2 — Sin conexión o servidor no disponible):** El sistema informa que no es posible iniciar sesión; si es Jugador, le permite continuar como invitado.

**Postconditions:**

* **Success:** El actor tiene una sesión autenticada válida con su rol. Para el Jugador, el progreso local refleja el progreso combinado de su cuenta.  
* **Failure:** No se establece sesión y ningún progreso de cuenta es expuesto ni modificado.

**Business Rules:**

* **BR-013-1:** Aplica BR-G5 (solo el progreso de invitado puede fusionarse al iniciar sesión; nunca el progreso residual de otra cuenta).  
* **BR-013-2:** Las sesiones tienen vigencia limitada; al expirar requieren nueva autenticación (**UC-014**).  
* **BR-013-3:** Los errores de autenticación nunca revelan si el identificador existe o no.

**Acceptance Criteria:**

* **AC-013-1 (Login de Jugador con sincronización — Happy Path):**  
  * **Given** existe un Jugador registrado con nivel 5 completado en la nube y progreso invitado en nivel 1  
  * **When** inicia sesión con credenciales válidas  
  * **Then** el sistema autentica la sesión y el dispositivo refleja hasta el nivel 5 completado.  
* **AC-013-2 (Credenciales incorrectas — E1):**  
  * **Given** el correo existe pero la contraseña ingresada es incorrecta  
  * **When** el actor intenta iniciar sesión  
  * **Then** el sistema rechaza el acceso con un mensaje genérico sin revelar si el correo existe.  
* **AC-013-3 (Aislamiento entre cuentas — BR-G5):**  
  * **Given** el Jugador A inició sesión, obtuvo `9000` puntos en `hexa_lines` y cerró sesión  
  * **When** el Jugador B (con `0` puntos) inicia sesión en el mismo dispositivo  
  * **Then** el Jugador B ve `0` puntos en `hexa_lines` y los `9000` puntos de A no se copian a la cuenta de B.
