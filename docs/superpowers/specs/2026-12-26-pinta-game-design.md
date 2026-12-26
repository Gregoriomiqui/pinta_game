# Pinta Game — Documento de diseño (spec)

Fecha: 2026-12-26. Fuente: conversación de diseño "Modo La Pinta en Flutter + Flame" y reglas tradicionales chilenas de la pinta.

## 1. Qué construimos

Un party game **original** de rondas eliminatorias basado en el juego infantil chileno **la pinta** (tiña / pilla). Un jugador humano compite contra bots en una arena 2D cenital/oblicua. Cada ronda elimina a la mitad hasta que queda un ganador.

Los party battle royale del mercado se usan solo como referencia de **género** (rondas eliminatorias, ruleta de modo, HUD, salto + dive). No se copian nombres, mapas, personajes, arte ni música de ningún juego existente: arenas, nombres y estética son propios y de inspiración chilena (plaza, patio de colegio, cancha).

## 2. Alcance

**Dentro de v1 (planes 1–6):** juego local, 1 humano + bots, torneo de 3 rondas, 6 variantes de pinta, power-ups, audio y VFX, móvil (táctil) y desktop/web (teclado).

**Fuera de v1:** multijugador online, matchmaking, tienda, pase de temporada, skins, misiones, ranked, editor de mapas. La arquitectura (núcleo de reglas puro y determinista) los deja posibles, pero no se planifican.

## 3. Reglas base de la pinta

- Se sortea al azar quién "la lleva". Hay 1 perseguidor por cada 5–6 jugadores vivos: `taggers = max(1, round(vivos / 5.5))` (16→3, 12→2, 8→1, 4→1).
- Quien la lleva persigue; al tocar a otro jugador se la traspasa ("¡pinta!").
- **Anti-devolución:** quien acaba de traspasarla queda inmune 3.0 s, parpadea y recibe un boost de escape de ×1.15.
- **Boli (tregua):** zonas seguras circulares. Dentro no te pueden pintar, máximo 3 s; al salir o expirar hay 10 s de cooldown. Quien la lleva no puede usar boli.
- **Desgaste:** quien la lleva pierde 5 HP/s (100 HP iniciales → 20 s acumulados llevándola). A 0 HP queda eliminado y la pinta se reasigna al azar entre los vivos.
- **Corte por reloj:** la ronda dura 75 s (rango 60–90). Al acabar el tiempo se elimina hasta alcanzar el cupo de clasificados: primero quienes la llevan, luego los de menor vida.
- La ronda termina apenas los vivos igualan el cupo de clasificados.
- Quien la lleva corre ×1.07.

## 4. Formato de torneo

16 jugadores (1 humano + 15 bots): **16 → 8 → 4 → 1**. Antes de cada ronda, una ruleta elige la variante. Entre rondas, cuadrícula de clasificados (verde) y eliminados (rojo). Si el humano cae, pasa a modo espectador. Al final, podio y resumen.

## 5. Variantes (sub-modos de ronda)

| Variante | Dinámica | Fin / eliminación | Arena |
|---|---|---|---|
| Clásica (desgaste) | Traspaso de la pinta, desgaste de vida | 0 HP o corte por reloj | Plaza abierta con bancas y kiosco |
| Mitosis / cadena | El pintado también pasa a perseguir (no hay traspaso) | Clasifican los últimos N sin pintar | Laberinto con atajos |
| Colores | Cada 12 s se anuncia un color (3.5 s de aviso + 8.5 s activo); solo ese color protege | Como clásica | Grilla 9×6 de baldosas |
| Balón por equipos | Atacantes se pasan un balón; solo el portador pinta (elimina) | Atacantes ganan si eliminan a todos; defensores si sobreviven al reloj | Cancha simétrica |
| Parkour (relámpago) | Ronda corta (45 s), más obstáculos saltables | Como clásica | Circuito compacto |
| Congelada | El pintado queda congelado; un compañero libre lo descongela tocándolo | Perseguidores ganan si congelan a todos; si no, se eliminan los congelados al reloj | Patio abierto |

"Pinta en altura" y "pinta con base" no son variantes sino elementos de arena: ambas se modelan como zonas boli (una plataforma elevada o un poste), con el mismo límite de 3 s.

## 6. Personaje y controles

- Movimiento 360°: joystick virtual (móvil) / WASD o flechas (desktop). Velocidad base 260 px/s.
- **Salto** (Espacio / botón SALTO): eje Z simulado, velocidad inicial 320, gravedad 980. Permite pasar sobre obstáculos saltables si `zHeight >= 24`.
- **Dive** (Shift o K / botón DIVE): impulso de 0.28 s a ×1.9 en la dirección de movimiento, cooldown 1.6 s.
- Personajes dibujados por código (sin sprites): cuerpo circular, pies y manos animados por velocidad, ojos orientados, squash & stretch, sombra.
- Power-ups (plan 6): speedBoost ×1.5 por 5 s; shield 10 s o 1 toque; slowTrap ×0.5 por 4 s. Hasta 5 en arena, uno nuevo cada 6 s.

## 7. Bots

FSM con 5 estados (`chase`, `flee`, `seekBoli`, `inBoli`, `wander`) + steering: intercepción predictiva (0.25 s), repulsión 1/d² de perseguidores, sesgo al centro, evasión de muros y obstáculos con salto. Personalidad configurable (`threatRadius`, `diveChance`, `boliPreference`, `reactionInterval`). `Random` inyectable para tests deterministas.

## 8. Decisiones de arquitectura

1. **Núcleo de reglas puro** en `lib/game/core/`: sin imports de Flame ni de Flutter. Estado de jugador, controlador de modo y controlador de ronda son testeables con `flutter test` sin motor. Es la única autoridad sobre quién la lleva, vida, boli y fin de ronda.
2. **Flame solo presenta y mueve:** `PintaGame` (FlameGame) contiene mundo, cámara y componentes. Los componentes no deciden reglas.
3. **Detección de toques por distancia**, no con `HasCollisionDetection`/hitboxes: un barrido O(n²) con n ≤ 16 es trivial, es determinista, considera la altura (`zHeight`) y evita el doble callback de `onCollisionStart`. Un jugador participa como máximo en un traspaso por frame (no hay cadenas instantáneas).
4. **Colisiones físicas círculo vs AABB** propias contra `RectObstacle`.
5. **HUD y pantallas en widgets Flutter** vía `overlayBuilderMap`, sincronizados con `ValueNotifier<PintaHudData>` a 10 Hz.
6. **Material vive en `package:material_ui/material_ui.dart`** en este SDK (Flutter ≥ 3.47), no en `package:flutter/material.dart`. El código de juego usa `Color` de `dart:ui` con constantes propias; solo `lib/ui/` y `main.dart` importan `material_ui`.
7. `dt` se acota a 0.1 s por paso para que volver de segundo plano no elimine jugadores de golpe.
8. Reinicio de ronda recreando `PintaGame` con `ValueKey('round_$n')` en `GameWidget`.

## 9. Estructura de carpetas objetivo

```
lib/
├── main.dart
├── game/
│   ├── pinta_game.dart
│   ├── core/          # reglas puras: config, estado, modo, ronda, torneo
│   ├── arena/         # definición de arenas y obstáculos
│   ├── physics/       # geometría círculo-AABB
│   ├── systems/       # toques, boli, colisiones sobre componentes
│   ├── input/         # mezcla teclado + joystick
│   ├── components/    # player, arena, boli, coleccionables, grilla, balón
│   ├── ai/            # pinta_bot_brain.dart
│   ├── audio/         # sound_manager.dart
│   └── effects/       # vfx_factory.dart
└── ui/
    ├── hud/           # pinta_hud_data.dart, pinta_hud_overlay.dart
    └── screens/       # ruleta, resultado de ronda, resumen, home
```

## 10. Requisitos no funcionales

- 60 FPS estables con 16 jugadores en un móvil de gama media.
- Sin assets gráficos obligatorios; audio en `assets/audio/*.wav` (plan 6).
- Textos de UI en español de Chile: "TÚ LA LLEVAS", "EN BOLI", "ESCAPA", "SALTO", "DIVE".
- Todo lo aleatorio recibe un `Random` inyectable.
