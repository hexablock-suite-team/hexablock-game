# UC-016: Sincronizar progreso

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-016  
* **Title:** Sincronizar progreso  
* **Actor(s):** Jugador  
* **Goal:** Unificar el progreso local y remoto de cada variante conservando siempre el mejor resultado y actualizar la clasificación global.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-007, RF-011, RF-012, RF-015, RNF-15.

**Preconditions:**

* El jugador tiene una sesión autenticada activa.

**Trigger:** Registro (**UC-012**), inicio de sesión (**UC-013**), finalización de partida (**UC-004**), abandono con nuevo récord (**UC-009**), cierre de sesión (**UC-014**) o recuperación de conectividad tras jugar sin conexión.

**Main Success Scenario:**

1. El sistema reúne el progreso local del jugador por cada `gameId`.  
2. El sistema envía el progreso por `gameId` al servidor y obtiene el estado remoto de la cuenta.  
3. El sistema fusiona ambos registros por variante conservando el mejor valor por campo (unión de niveles completados, mayor cantidad de estrellas y puntaje máximo).  
4. El sistema persiste el resultado combinado tanto en el servidor como en el dispositivo.  
5. El servidor actualiza la posición del jugador en la clasificación global para las variantes y niveles afectados.

**Alternate Flows:**

* **A1 (Paso 3 — Valores locales inferiores o iguales):** El servidor conserva los valores mayores ya almacenados y los devuelve al dispositivo para mantener consistencia.

**Exception Flows:**

* **E1 (Paso 2 — Sin conexión o fallo del servidor):** El progreso permanece guardado localmente como pendiente y se reintentará al recuperar conexión, sin interrumpir al jugador.  
* **E2 (Paso 2 — Sesión expirada):** El sistema conserva el progreso local y dispara el cierre por expiración (**UC-014 A2**).  
* **E3 (Paso 2 — Datos fuera de dominio o `gameId` inválido):** El servidor rechaza la entrada inválida con error de validación y no altera el progreso ni el leaderboard.

**Postconditions:**

* **Success:** El progreso local y el remoto son idénticos para todas las variantes sincronizadas, ningún valor se degradó (BR-G3) y el leaderboard refleja los nuevos récords.  
* **Failure:** El progreso local se conserva íntegro para reintento posterior y el estado remoto no sufre corrupción.

**Business Rules:**

* **BR-016-1:** Aplican BR-G3 y BR-G4.  
* **BR-016-2:** `gameId` es obligatorio; existe exactamente una entrada de progreso por combinación `(userId, gameId)`.  
* **BR-016-3 (Idempotencia):** Sincronizar los mismos datos repetidas veces produce exactamente el mismo estado final sin duplicados.

**Acceptance Criteria:**

* **AC-016-1 (Fusión sin degradación — Happy Path):**  
  * **Given** el jugador tiene en la nube `hexa_fit` nivel 1 con 3 estrellas y puntaje `400`, y localmente completó el nivel 1 con 1 estrella y el nivel 2 con 2 estrellas (`350`)  
  * **When** se ejecuta la sincronización con conexión  
  * **Then** tanto local como nube quedan con nivel 1 (3 estrellas, `400`) y nivel 2 (2 estrellas, `350`).  
* **AC-016-2 (Rechazo sin `gameId` — E3):**  
  * **Given** un cliente autenticado envía una solicitud de sincronización sin `gameId` o con un `gameId` desconocido  
  * **When** el servidor procesa la solicitud  
  * **Then** el servidor responde con error de validación HTTP `400` y no persiste ningún cambio.  
* **AC-016-3 (Fallo de red no bloqueante — E1):**  
  * **Given** el jugador gana un nivel en modo avión  
  * **When** el sistema intenta sincronizar  
  * **Then** el progreso queda guardado localmente como pendiente, no bloquea la pantalla y se sincroniza automáticamente al reconectar.
