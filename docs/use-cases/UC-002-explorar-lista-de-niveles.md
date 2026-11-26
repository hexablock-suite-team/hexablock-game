# UC-002: Explorar lista de niveles

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-002  
* **Title:** Explorar lista de niveles  
* **Actor(s):** Jugador  
* **Goal:** Visualizar los niveles bloqueados, disponibles y completados de `hexa_fit` y elegir un nivel desbloqueado para jugar.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-005, RF-013, RF-028, RNF-15.

**Preconditions:**

* El jugador ha seleccionado la variante basada en niveles (`hexa_fit`) o regresa desde una partida de dicha variante.

**Trigger:** El jugador accede a la pantalla de selección de niveles.

**Main Success Scenario:**

1. El sistema carga el catálogo local de niveles de `hexa_fit` y, si hay conexión a internet, consulta y fusiona los niveles nuevos publicados en el servidor.  
2. El sistema combina cada nivel con el progreso del jugador (bloqueado, disponible o completado; estrellas obtenidas y mejor puntaje).  
3. El sistema muestra la lista ordenada por número de nivel junto con el indicador de progreso global de la variante.  
4. El jugador selecciona un nivel desbloqueado y el sistema inicia la partida (**UC-003**).

**Alternate Flows:**

* **A1 (Paso 1 — Sin conexión a internet):** El sistema muestra el catálogo local sin mensajes de error de red.  
* **A2 (Paso 4 — Nivel bloqueado):** El jugador selecciona un nivel bloqueado. El sistema muestra un aviso indicando que debe completar el nivel anterior y permanece en la lista de niveles.

**Exception Flows:**

* **E1 (Paso 1 — Niveles corruptos en catálogo):** Uno o más niveles contienen datos inválidos. El sistema omite únicamente los niveles inválidos y muestra el resto del catálogo válido.

**Postconditions:**

* **Success:** Se ha iniciado la partida del nivel desbloqueado elegido (**UC-003**) o se visualiza la lista actualizada sin alterar el progreso del jugador.  
* **Failure:** El jugador permanece en la lista de niveles y el progreso del jugador permanece intacto.

**Business Rules:**

* **BR-002-1:** `hexa_fit` debe incluir al menos $15$ niveles base ordenados por dificultad progresiva.  
* **BR-002-2:** El nivel 1 está siempre desbloqueado. El nivel `N + 1` se desbloquea únicamente cuando el nivel `N` ha sido completado.  
* **BR-002-3:** Los niveles nuevos descargados del servidor se agregan al final de la secuencia existente sin alterar los números de orden ni el progreso previo.

**Acceptance Criteria:**

* **AC-002-1 (Selección de nivel desbloqueado — Happy Path):**  
  * **Given** el jugador está en la lista de niveles de `hexa_fit` y completó el nivel 1 con 2 estrellas  
  * **When** visualiza la lista y selecciona el nivel 2  
  * **Then** el nivel 1 aparece completado con 2 estrellas, el nivel 2 aparece disponible, el nivel 3 aparece bloqueado  
  * **And** el sistema abre la partida del nivel 2\.  
* **AC-002-2 (Modo sin conexión — A1):**  
  * **Given** el dispositivo no tiene conexión a internet  
  * **When** el jugador abre la lista de niveles de `hexa_fit`  
  * **Then** el sistema muestra al menos los 15 niveles locales con su progreso actual y sin mostrar errores de conexión.  
* **AC-002-3 (Intento de abrir nivel bloqueado — A2):**  
  * **Given** el nivel 3 de `hexa_fit` está bloqueado porque el nivel 2 no ha sido completado  
  * **When** el jugador pulsa sobre el nivel 3  
  * **Then** el sistema muestra un aviso indicando que debe completar el nivel 2  
  * **And** no inicia ninguna partida.  
* **AC-002-4 (Nivel con datos inválidos — E1):**  
  * **Given** el catálogo recibido contiene 15 niveles válidos y 1 nivel con formato corrupto  
  * **When** el sistema carga la lista de niveles  
  * **Then** el sistema muestra únicamente los 15 niveles válidos sin bloquear la pantalla.
