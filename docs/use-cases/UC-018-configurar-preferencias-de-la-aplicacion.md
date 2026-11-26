# UC-018: Configurar preferencias de la aplicación

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-018  
* **Title:** Configurar preferencias de la aplicación  
* **Actor(s):** Jugador  
* **Goal:** Cambiar el idioma de la interfaz y activar o silenciar de forma independiente la música de fondo y los efectos de sonido.  
* **Status:** Reviewed  
* **Linked Requirements:** RF-004, RF-008, RF-009, RNF-16.

**Preconditions:**

* La aplicación está abierta (desde pantalla de inicio o menú de pausa).

**Trigger:** El jugador abre la pantalla de Ajustes.

**Main Success Scenario:**

1. El sistema muestra las preferencias actuales: idioma (`es` o `en`), estado de música de fondo y estado de efectos de sonido.  
2. El jugador modifica una o más preferencias.  
3. El sistema aplica el cambio de inmediato (actualiza los textos visibles o activa/silencia el canal de audio correspondiente) y guarda las preferencias localmente.

**Alternate Flows:**

* **A1 (Paso 1 — Idioma del dispositivo no soportado):** El sistema selecciona inglés (`en`) por defecto.  
* **A2 (Paso 3 — Cambio desde menú de pausa):** El sistema aplica el cambio de idioma o audio sin reiniciar ni alterar la partida pausada.

**Exception Flows:**

* **E1 (Paso 3 — Error al persistir preferencias):** El sistema aplica el cambio durante la sesión actual y muestra un aviso indicando que podría no conservarse al reiniciar.

**Postconditions:**

* **Success:** Las preferencias quedan activas inmediatamente y persisten al reiniciar la aplicación.  
* **Failure:** Las preferencias permanecen activas solo en la sesión actual con aviso al usuario.

**Business Rules:**

* **BR-018-1:** Aplica BR-G2 (mínimo español e inglés, sin textos quemados en código).  
* **BR-018-2:** Música de fondo y efectos de sonido son controles independientes.

**Acceptance Criteria:**

* **AC-018-1 (Cambio de idioma en caliente y persistencia — Happy Path \+ A2):**  
  * **Given** el jugador está en el menú de pausa de `hexa_fit` con la interfaz en español  
  * **When** cambia el idioma a inglés  
  * **Then** los textos visibles cambian inmediatamente a inglés, la partida pausada mantiene su tablero y cronómetro intactos  
  * **And** al reiniciar la aplicación, la interfaz abre en inglés.  
* **AC-018-2 (Controles de audio independientes — BR-018-2):**  
  * **Given** música y efectos están activos  
  * **When** el jugador silencia únicamente la música de fondo  
  * **Then** la música se detiene pero los efectos de sonido continúan reproduciéndose al jugar.
