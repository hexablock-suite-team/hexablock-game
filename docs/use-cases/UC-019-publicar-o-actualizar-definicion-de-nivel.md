# UC-019: Publicar o actualizar definición de nivel

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-019  
* **Title:** Publicar o actualizar definición de nivel  
* **Actor(s):** Administrador  
* **Goal:** Crear o actualizar la definición de un nivel de `hexa_fit` en el servidor para distribuirlo a los clientes sin actualizar la app.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-013, RF-014, RF-015, RF-028, RF-029, RNF-09, RNF-10.

**Preconditions:**

* El administrador cuenta con una sesión autenticada válida con rol `ADMIN` (**UC-013**).

**Trigger:** El administrador envía una solicitud de creación (o actualización) de nivel a la API.

**Main Success Scenario:**

1. El administrador envía el `gameId` (`hexa_fit`) y la definición del nivel usando el esquema genérico común más la sección específica de la variante.  
2. El sistema verifica los permisos de rol `ADMIN`.  
3. El sistema valida el esquema de datos y las reglas estructurales de `hexa_fit`: la figura no está vacía, todas las coordenadas son válidas y la suma de celdas de las piezas coincide exactamente con el número de celdas de la figura *(nota: no se exige solver NP-completo en tiempo de petición)*.  
4. El sistema guarda el nivel en el catálogo de `hexa_fit` y devuelve confirmación con el nivel creado/actualizado.  
5. El nivel queda disponible de inmediato para los jugadores al consultar **UC-002**.

**Alternate Flows:**

* Ninguna.

**Exception Flows:**

* **E1 (Paso 2 — Sin autenticación o sin rol `ADMIN`):** El sistema rechaza la operación con HTTP `401` (no autenticado) o `403` (sin permisos) y no guarda cambios.  
* **E2 (Paso 3 — Esquema inválido o variante no basada en niveles como `hexa_lines`/`hexa_merge`):** El sistema rechaza la solicitud con HTTP `400` detallando los campos inválidos.  
* **E3 (Paso 3 — Regla estructural incumplida):** En `hexa_fit` el área de las piezas no coincide con la figura. El sistema rechaza con HTTP `400` indicando la causa.  
* **E4 (Paso 4 — Número de nivel duplicado en creación):** El sistema rechaza con HTTP `409` y conserva el nivel existente sin cambios.

**Postconditions:**

* **Success:** El nivel queda persistido en el servidor y disponible para descarga en **UC-002**, sin alterar el progreso de los jugadores.  
* **Failure:** El catálogo de niveles en el servidor permanece exactamente igual que antes de la solicitud.

**Business Rules:**

* **BR-019-1:** Únicamente la variante `hexa_fit` acepta definiciones de niveles.  
* **BR-019-2:** El esquema de nivel tiene una cabecera genérica (`gameId`, `levelNumber`, `difficulty`, `version`) y un objeto específico por variante (`config`).

**Acceptance Criteria:**

* **AC-019-1 (Publicación válida de nivel `hexa_fit` — Happy Path):**  
  * **Given** un Administrador autenticado con rol `ADMIN`  
  * **When** envía un nuevo nivel de `hexa_fit` cuya figura tiene 10 celdas y sus piezas suman 10 celdas  
  * **Then** el servidor responde HTTP `201`, persiste el nivel y lo incluye en el catálogo devuelto en **UC-002**.  
* **AC-019-2 (Acceso denegado a Jugador regular — E1):**  
  * **Given** un usuario autenticado con rol `PLAYER`  
  * **When** intenta publicar un nivel  
  * **Then** el servidor responde HTTP `403` y no crea ningún nivel.  
* **AC-019-3 (Área inconsistente en `hexa_fit` — E3):**  
  * **Given** un Administrador autenticado  
  * **When** envía un nivel de `hexa_fit` cuya figura tiene 10 celdas pero cuyas piezas suman 12 celdas  
  * **Then** el servidor responde HTTP `400` indicando el desajuste de área y no guarda el nivel.  
* **AC-019-4 (Variante sin fin rechazada — E2):**  
  * **Given** un Administrador autenticado  
  * **When** intenta publicar un nivel con `gameId: "hexa_lines"`  
  * **Then** el servidor responde HTTP `400` indicando que la variante no soporta niveles.
