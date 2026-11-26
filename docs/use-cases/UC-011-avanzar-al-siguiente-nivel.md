# UC-011: Avanzar al siguiente nivel

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-011  
* **Title:** Avanzar al siguiente nivel  
* **Actor(s):** Jugador  
* **Goal:** Abrir inmediatamente el nivel `N + 1` tras ganar el nivel `N` en `hexa_fit`.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-005, RF-006, RF-028.

**Preconditions:**

* El jugador acaba de ganar el nivel `N` de `hexa_fit`.  
* Existe el nivel `N + 1` en el catálogo de la variante.

**Trigger:** El jugador pulsa "Siguiente nivel" en la pantalla de victoria.

**Main Success Scenario:**

1. El sistema verifica que el nivel `N` está marcado como completado y `N + 1` está desbloqueado.  
2. El sistema inicia la partida del nivel `N + 1` (**UC-003**).

**Alternate Flows:**

* **A1 (Paso 1 — Último nivel del catálogo):** No existe nivel `N + 1`. El sistema oculta "Siguiente nivel", muestra un mensaje indicando que todos los niveles disponibles fueron completados y ofrece "Reintentar" o "Salir".

**Exception Flows:**

* **E1 (Paso 2 — Nivel `N + 1` inválido):** El sistema notifica el error y redirige a **UC-002**.

**Postconditions:**

* **Success:** El nivel `N + 1` está activo en pantalla de juego.  
* **Failure:** El jugador regresa a **UC-002** con el nivel `N` marcado como completado y `N + 1` desbloqueado.

**Business Rules:**

* **BR-011-1:** Aplica exclusivamente a `hexa_fit`.

**Acceptance Criteria:**

* **AC-011-1 (Avance al nivel siguiente — Happy Path):**  
  * **Given** el jugador acaba de ganar el nivel 5 de `hexa_fit` y existe el nivel 6  
  * **When** pulsa "Siguiente nivel"  
  * **Then** el nivel 6 queda desbloqueado y se abre en estado jugable.  
* **AC-011-2 (Último nivel completado — A1):**  
  * **Given** el jugador acaba de ganar el último nivel disponible (ej. nivel 15 de `hexa_fit`)  
  * **When** se muestra la pantalla de victoria  
  * **Then** la opción "Siguiente nivel" no aparece y se muestran "Reintentar" y "Salir".
