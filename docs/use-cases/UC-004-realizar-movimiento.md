# UC-004: Realizar movimiento

> [← Índice de casos de uso](./README.md) · [Principios y convenciones](./00-principles-and-conventions.md)

* **ID:** UC-004  
* **Title:** Realizar movimiento  
* **Actor(s):** Jugador  
* **Goal:** Ejecutar una jugada válida sobre el tablero para resolver la mecánica de la variante, actualizar el puntaje y evaluar si la partida continúa o finaliza.  
* **Status:** Reviewed — `[RECOMENDACIÓN SDD: dividir en 3 archivos de especificación UC-004a..UC-004c por variante al pasar a agentes IA]`  
* **Linked Requirements:** RF-006, RF-007, RF-017, RF-018, RF-021 a RF-027, RF-030 a RF-034, RF-045, RF-047 a RF-049, RF-051, RNF-14.

**Preconditions:**

* Existe una partida activa en estado jugable (no pausada, no en resolución ni finalizada).

**Trigger:** El jugador ejecuta una acción de juego válida para la variante: arrastrar y soltar pieza (`hexa_lines`, `hexa_fit`), retirar o rotar pieza (`hexa_fit`), o deslizar en una de las 6 direcciones axiales (`hexa_merge`).

**Main Success Scenario:**

1. El jugador ejecuta la acción sobre el tablero o la bandeja.  
2. El sistema valida que el movimiento cumpla las reglas de la variante.  
3. El sistema bloquea temporalmente nuevas entradas del tablero mientras aplica y resuelve el movimiento.  
4. El sistema aplica el cambio sobre el tablero y ejecuta la resolución correspondiente:  
   * **`hexa_lines`:** Detecta todas las líneas completas en los $3$ ejes axiales antes de eliminarlas, elimina simultáneamente sus celdas, suma el puntaje de celdas colocadas \+ bonificación por líneas/combo/racha y, si la bandeja quedó vacía, genera $3$ piezas nuevas.  
   * **`hexa_fit`:** Coloca la pieza en la figura, la retira a la bandeja o la rota $6{0}^{\circ }$ en sentido horario.  
   * **`hexa_merge`:** Desplaza todas las fichas en la dirección axial elegida, fusiona pares adyacentes iguales (máximo una fusión por ficha por turno) sumando los valores producidos al puntaje, y genera una nueva ficha (`2` o `4`) en una celda vacía aleatoria.  
5. El sistema actualiza el puntaje, los contadores visibles y el historial de deshacer (si aplica), y reproduce la retroalimentación visual y sonora.  
6. El sistema evalúa las condiciones de fin de partida:  
   * Si la partida continúa, habilita nuevamente la interacción del jugador.  
   * Si se alcanza victoria o derrota, finaliza la partida, guarda el progreso local respetando BR-G3, solicita sincronización en segundo plano si hay sesión activa (**UC-016**) y muestra la pantalla de resultado final (**UC-009**, **UC-010**, **UC-011**).

**Alternate Flows:**

* **A1 (Paso 2 — Movimiento inválido):** La pieza no cabe, la celda destino está ocupada o fuera de la figura, o en `hexa_merge` el deslizamiento no desplaza ni fusiona ninguna ficha. El sistema rechaza la jugada, devuelve la pieza a su origen (si aplica), reproduce retroalimentación de error y mantiene tablero, bandeja, puntaje e historial sin cambios.  
* **A2 (Paso 3 — Entrada durante resolución):** El jugador intenta interactuar mientras el sistema está resolviendo una jugada o eliminación de líneas. El sistema ignora la entrada hasta que la resolución finalice.

**Exception Flows:**

* **E1 (Paso 4 — Fallo inesperado al procesar el movimiento):** Si ocurre un error interno durante la resolución, el sistema preserva el estado exacto previo al movimiento (sin mutaciones parciales) y muestra un aviso genérico localizado.

**Postconditions:**

* **Success:** El tablero, la bandeja, el puntaje, el historial y el estado de la partida (en curso, victoria o derrota) reflejan íntegramente el resultado determinista del movimiento. Si la partida terminó, el mejor progreso queda guardado localmente.  
* **Failure:** El tablero, la bandeja, el puntaje y el historial permanecen idénticos al estado previo a la acción.

**Business Rules:**

* **BR-004-1 (Sin gravedad):** En `hexa_lines` y `hexa_fit` las piezas se colocan libremente en cualquier celda válida sin gravedad.  
* **BR-004-2 (`hexa_lines` — Eliminación simultánea y puntuación):** Todas las líneas completas en los $3$ ejes se identifican antes de borrar ninguna celda. La derrota se declara cuando ninguna pieza restante de la bandeja (actual o recién repuesta) tiene al menos una posición válida en el tablero. Fórmula de puntaje: `[DECISIÓN DEL EQUIPO: ej. 1 pt/celda + 10 pts/línea * multiplicador combo * racha]`.  
* **BR-004-3 (`hexa_fit` — Victoria, estrellas y conteo de movimientos):** La victoria ocurre únicamente cuando el 100% de las celdas de la figura están cubiertas sin huecos ni solapamientos. No existe derrota. Umbrales de $1$, $2$ y $3$ estrellas (tiempo y movimientos) y si rotar/retirar cuenta como movimiento: `[DECISIÓN DEL EQUIPO]`.  
* **BR-004-4 (`hexa_merge` — Fusión única, spawn y victoria):** Cada ficha se fusiona como máximo una vez por movimiento (ej. `[2, 2, 4]` hacia la izquierda produce `[4, 4]`, no `[8]`). Probabilidad de nueva ficha tras movimiento válido: `[DECISIÓN DEL EQUIPO: ej. 90% valor 2, 10% valor 4]`. Un tablero lleno con al menos dos fichas adyacentes iguales *no* es derrota. Victoria al formar la ficha `2048`.  
* **BR-004-5 (Invalidación de rehacer):** En `hexa_fit`, cualquier movimiento nuevo tras haber deshecho vacía la pila de rehacer.

**Acceptance Criteria:**

* **AC-004-1 (`hexa_lines` — Eliminación simultánea en 3 ejes):**  
  * **Given** una partida activa de `hexa_lines` donde colocar la pieza `P` en `(q, r)` completa simultáneamente una línea en cada uno de los 3 ejes axiales  
  * **When** el jugador coloca `P` en `(q, r)`  
  * **Then** el sistema elimina las celdas de las 3 líneas simultáneamente, suma los puntos de la pieza más la bonificación de combo triple  
  * **And** las celdas fuera de esas 3 líneas permanecen intactas.  
* **AC-004-2 (`hexa_lines` — Derrota tras reponer bandeja):**  
  * **Given** una partida de `hexa_lines` con tablero casi lleno y 1 pieza restante en bandeja  
  * **When** el jugador coloca esa última pieza y ninguna de las 3 piezas nuevas generadas cabe en el tablero  
  * **Then** el sistema declara derrota, guarda el puntaje máximo si supera el récord previo y muestra la pantalla de derrota.  
* **AC-004-3 (`hexa_fit` — Victoria exacta con estrellas):**  
  * **Given** una partida activa de `hexa_fit` donde solo falta colocar la última pieza rotada $6{0}^{\circ }$ para cubrir la figura  
  * **When** el jugador rota la pieza $6{0}^{\circ }$ y la coloca en el hueco restante  
  * **Then** el sistema declara victoria, calcula las estrellas (1 a 3\) según los umbrales del nivel, desbloquea el siguiente nivel y muestra la pantalla de victoria.  
* **AC-004-4 (`hexa_merge` — Fusión única y spawn determinista):**  
  * **Given** una partida de `hexa_merge` con semilla fija `S` y una fila axial con `[2, 2, 4, vacío]`  
  * **When** el jugador desliza hacia el extremo de `[2, 2, 4]`  
  * **Then** el resultado de la fila antes del spawn es `[4, 4, vacío, vacío]`, el puntaje aumenta en `4` y aparece exactamente 1 nueva ficha (`2` o `4`) en una celda vacía.  
* **AC-004-5 (`hexa_merge` — Deslizamiento sin cambio rechazado — A1):**  
  * **Given** una partida de `hexa_merge` donde todas las fichas ya están pegadas al borde norte y ninguna pareja adyacente en ese eje es igual  
  * **When** el jugador desliza hacia el norte  
  * **Then** el movimiento es rechazado, no aparece ninguna ficha nueva y el puntaje y el tablero permanecen idénticos.  
* **AC-004-6 (Bloqueo durante resolución — A2):**  
  * **Given** una partida de `hexa_lines` actualmente ejecutando la eliminación de líneas completadas  
  * **When** el jugador intenta arrastrar otra pieza antes de que termine la resolución  
  * **Then** el sistema ignora la entrada hasta que la resolución concluya.
