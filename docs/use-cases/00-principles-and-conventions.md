# 1. Principios de Especificación y Convenciones

> [← Índice de casos de uso](./README.md)

Esta especificación describe exclusivamente el **comportamiento observable** del sistema desde la perspectiva de sus actores externos. No prescribe arquitectura interna, patrones de diseño, protocolos ni motores de base de datos (esos contratos viven en `CLAUDE.md` / `AGENTS.md` y `REQUIREMENTS_CATALOG.md`).

## 1.1 Actores Externos

* **Jugador:** Persona que interactúa con la aplicación móvil para jugar cualquiera de las tres variantes, gestionar su progreso, consultar la clasificación global y configurar preferencias. Opera como **Invitado** (sin cuenta) o como **Usuario Autenticado**.  
* **Administrador:** Persona autorizada para publicar o actualizar definiciones de niveles en la variante basada en niveles (`hexa_fit`) mediante la API (sin interfaz gráfica en la aplicación móvil).  
* **Entorno del Dispositivo (Actor Secundario):** Sistema operativo o eventos externos del dispositivo (llamadas entrantes, paso a segundo plano o cierre abrupto) que afectan el ciclo de vida de una partida activa.

## 1.2 Identificadores Canónicos de Variantes (`gameId`) y Resumen

| `gameId` | Nombre visible | Modelo de juego | Deshacer / Rehacer | Condición de fin de partida |
| :---- | :---- | :---- | :---- | :---- |
| `hexa_lines` | Hexa Lines | Partida sin fin (puntaje máximo) | No disponible | Ninguna pieza de la bandeja cabe en el tablero (Derrota) |
| `hexa_fit` | Hexa Fit | Niveles ($\geq 15$) con 1–3 estrellas | Deshacer y rehacer ilimitados | Figura completamente cubierta sin huecos ni piezas sobrantes (Victoria; sin derrota) |
| `hexa_merge` | Hexa Merge | Partida sin fin (puntaje máximo) | Deshacer 1 movimiento | Ficha objetivo alcanzada (Victoria) / Sin movimientos que alteren el tablero (Derrota) |

## 1.3 Reglas de Negocio Transversales (BR-G)

* **BR-G1 (Juego sin conexión y modo invitado):** Todas las variantes son completamente jugables sin cuenta y sin conexión a internet. Los fallos de conectividad nunca bloquean la jugabilidad.  
* **BR-G2 (Localización):** Todos los textos, mensajes de error y etiquetas visibles al jugador se muestran en el idioma configurado (mínimo español `es` e inglés `en`).  
* **BR-G3 (Monotonicidad del progreso):** El progreso acumulado (niveles completados, estrellas y puntajes máximos) nunca se degrada al reintentar un nivel ni al sincronizar; siempre prevalece el mejor resultado obtenido.  
* **BR-G4 (Autoridad de la clasificación):** La clasificación global se deriva exclusivamente del progreso sincronizado del jugador; el cliente no puede enviar puntuaciones independientes fuera del progreso de la variante.  
* **BR-G5 (Aislamiento de progreso por cuenta):** El progreso local de un usuario autenticado nunca se mezcla con el de otro usuario autenticado en el mismo dispositivo. Solo el progreso acumulado en modo invitado puede fusionarse hacia una cuenta al registrarse o iniciar sesión.
