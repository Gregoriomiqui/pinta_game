# Plan 2 — Slice jugable de pinta clásica — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Una ronda de pinta clásica jugable de principio a fin: un humano (teclado o joystick) contra 7 muñecos que deambulan, en una arena con obstáculos y zonas boli, con HUD y botón para volver a jugar.

**Architecture:** `PintaGame` (FlameGame) crea el mundo y en cada frame: aplica input, mueve componentes, avanza el `RoundController` del plan 1 y corre tres sistemas puros sobre la lista de jugadores (colisiones con la arena, toques, boli). Las reglas siguen viviendo en `lib/game/core/`; Flame solo mueve y dibuja. El HUD es un widget Flutter alimentado por un `ValueNotifier<PintaHudData>` a 10 Hz.

**Tech Stack:** Flutter 3.47, Dart 3.14, Flame ≥ 1.36, `flame_test` (dev), `material_ui` para widgets.

**Spec:** `docs/superpowers/specs/2026-12-26-pinta-game-design.md`

**Requisito previo:** Plan 1 completo (`docs/superpowers/plans/2026-12-26-01-nucleo-reglas.md`).

## Global Constraints

- Los widgets importan `package:material_ui/material_ui.dart`. **Nunca** `package:flutter/material.dart` (no existe en este SDK).
- El código bajo `lib/game/` no importa `material_ui`; usa `Color` de `dart:ui` con constantes `Color(0xAARRGGBB)`.
- No se usa `HasCollisionDetection` ni hitboxes: los toques se detectan por distancia en `lib/game/systems/`.
- Ningún componente llama a `PintaModeController.updatePlayer`: solo `RoundController.update` lo hace.
- Valores de la spec: velocidad base 260, radio del cuerpo 19, salto 320, gravedad 980, altura para pasar obstáculos 24, dive 0.28 s a ×1.9 con cooldown 1.6 s, resolución lógica 960×540, HUD a 10 Hz.
- Textos de UI exactos: `TÚ LA LLEVAS`, `EN BOLI`, `ESCAPA`, `ELIMINADO`, `SALTO`, `DIVE`, `¡CLASIFICASTE!`, `QUEDASTE FUERA`, `Jugar de nuevo`.
- Las comparaciones de posiciones en tests usan `closeTo(valor, 0.01)`.
- Si una API de Flame no existe con el nombre usado aquí, revisa la documentación de la versión instalada (`flutter pub deps | grep flame`) y usa el equivalente; no cambies el comportamiento.
- Comando de tests: `flutter test`. Análisis: `flutter analyze` sin issues.

## Review Focus

1. **Dive sin dirección de entrada** (jugador quieto): el dive sale hacia donde mira el personaje, no queda en el lugar. → Test en Tarea 2.
2. **Teclado y joystick a la vez:** la dirección combinada nunca supera magnitud 1 (no hay doble velocidad). → Test en Tarea 5.
3. **Cadena de traspasos en un frame** (A toca a B y B ya está tocando a C): solo ocurre el primer traspaso. → Test en Tarea 3.
4. **Saltar por encima del perseguidor:** con más de 30 px de diferencia de altura no hay toque. → Test en Tarea 3.
5. **Obstáculo pegado al borde:** el empuje del obstáculo nunca saca al jugador de la arena. → Test en Tarea 3.

## Estructura de archivos

| Archivo | Responsabilidad |
|---|---|
| `lib/game/arena/arena_definition.dart` | `RectObstacle`, `BoliZone`, `ArenaDefinition` y la arena "Plaza" |
| `lib/game/physics/circle_rect.dart` | Geometría círculo vs AABB y límites de arena |
| `lib/game/components/player_component.dart` | Movimiento, salto, dive y dibujo del personaje |
| `lib/game/components/arena_component.dart` | Dibujo de piso, obstáculos y zonas boli |
| `lib/game/systems/match_systems.dart` | Colisiones con arena, detección de toques, entrada/salida de boli |
| `lib/game/input/input_mixer.dart` | Combina teclado y joystick |
| `lib/game/ai/dummy_driver.dart` | Muñecos que deambulan (se reemplaza en el plan 3) |
| `lib/game/pinta_game.dart` | FlameGame: mundo, cámara, input, bucle |
| `lib/ui/hud/pinta_hud_data.dart` | Snapshot inmutable para el HUD |
| `lib/ui/hud/pinta_hud_overlay.dart` | Widget del HUD |
| `lib/main.dart` | App, pantalla de juego y reinicio |

---

### Task 1: Arena y geometría

**Files:**
- Create: `lib/game/arena/arena_definition.dart`
- Create: `lib/game/physics/circle_rect.dart`
- Test: `test/game/arena/arena_definition_test.dart`
- Test: `test/game/physics/circle_rect_test.dart`

**Interfaces:**
- Consumes: `Vector2` de `package:flame/components.dart`.
- Produces:
  - `class RectObstacle { RectObstacle(Vector2 center, Vector2 halfSize, {bool isJumpable}); double get left, right, top, bottom; bool containsPoint(Vector2 p); }`
  - `class BoliZone { BoliZone(Vector2 center, double radius); bool contains(Vector2 p); }`
  - `class ArenaDefinition { name, size, obstacles, boliZones; Vector2 get center; List<Vector2> spawnPoints(int count); factory ArenaDefinition.plaza(); }`
  - `Vector2? resolveCircleVsRect(Vector2 center, double radius, RectObstacle obs)` — vector de empuje o `null`.
  - `Vector2 clampCircleToArena(Vector2 center, double radius, Vector2 arenaSize)` — posición corregida (vector nuevo).

- [ ] **Step 1: Escribir los tests que fallan**

`test/game/physics/circle_rect_test.dart`:

```dart
import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/physics/circle_rect.dart';

void main() {
  // Rectángulo de x 50..150, y 80..120.
  final obs = RectObstacle(Vector2(100, 100), Vector2(50, 20));

  group('resolveCircleVsRect', () {
    test('sin contacto devuelve null', () {
      expect(resolveCircleVsRect(Vector2(0, 0), 19, obs), isNull);
    });

    test('tocando el lado izquierdo empuja hacia la izquierda', () {
      final push = resolveCircleVsRect(Vector2(40, 100), 19, obs)!;
      expect(push.x, closeTo(-9, 0.01));
      expect(push.y, closeTo(0, 0.01));
    });

    test('tocando una esquina empuja en diagonal', () {
      final push = resolveCircleVsRect(Vector2(40, 70), 19, obs)!;
      expect(push.length, closeTo(19 - sqrt(200), 0.01));
      expect(push.x, lessThan(0));
      expect(push.y, lessThan(0));
    });

    test('con el centro dentro sale por el borde más cercano', () {
      final push = resolveCircleVsRect(Vector2(100, 95), 19, obs)!;
      expect(push.x, closeTo(0, 0.01));
      expect(push.y, closeTo(-34, 0.01));
    });
  });

  group('clampCircleToArena', () {
    test('mantiene el círculo completo dentro de la arena', () {
      final p = clampCircleToArena(Vector2(-5, 2000), 19, Vector2(1600, 1000));
      expect(p.x, closeTo(19, 0.01));
      expect(p.y, closeTo(981, 0.01));
    });

    test('no mueve un círculo que ya está dentro', () {
      final p = clampCircleToArena(Vector2(300, 400), 19, Vector2(1600, 1000));
      expect(p.x, closeTo(300, 0.01));
      expect(p.y, closeTo(400, 0.01));
    });
  });
}
```

`test/game/arena/arena_definition_test.dart`:

```dart
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/physics/circle_rect.dart';

void main() {
  test('RectObstacle.containsPoint incluye el borde', () {
    final obs = RectObstacle(Vector2(100, 100), Vector2(50, 20));
    expect(obs.containsPoint(Vector2(150, 120)), isTrue);
    expect(obs.containsPoint(Vector2(151, 100)), isFalse);
  });

  test('BoliZone.contains usa distancia al centro', () {
    final zone = BoliZone(Vector2(0, 0), 70);
    expect(zone.contains(Vector2(70, 0)), isTrue);
    expect(zone.contains(Vector2(50, 50)), isFalse);
  });

  group('ArenaDefinition.plaza', () {
    final arena = ArenaDefinition.plaza();

    test('mide 1600 x 1000 y tiene dos zonas boli', () {
      expect(arena.size.x, 1600);
      expect(arena.size.y, 1000);
      expect(arena.boliZones, hasLength(2));
    });

    test('tiene al menos un obstáculo saltable y uno sólido', () {
      expect(arena.obstacles.any((o) => o.isJumpable), isTrue);
      expect(arena.obstacles.any((o) => !o.isJumpable), isTrue);
    });

    for (final n in [1, 8, 16]) {
      test('los $n puntos de spawn son válidos', () {
        final spawns = arena.spawnPoints(n);
        expect(spawns, hasLength(n));
        for (final s in spawns) {
          expect(s.x, inInclusiveRange(19, arena.size.x - 19));
          expect(s.y, inInclusiveRange(19, arena.size.y - 19));
          for (final obs in arena.obstacles) {
            expect(resolveCircleVsRect(s, 19, obs), isNull);
          }
        }
        for (var i = 0; i < n; i++) {
          for (var j = i + 1; j < n; j++) {
            expect(spawns[i].distanceTo(spawns[j]), greaterThan(42));
          }
        }
      });
    }
  });
}
```

- [ ] **Step 2: Correr y verificar que fallan**

Run: `flutter test test/game/arena test/game/physics`
Expected: FAIL de compilación, `Error when reading 'lib/game/arena/arena_definition.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/arena/arena_definition.dart`:

```dart
import 'dart:math';

import 'package:flame/components.dart';

class RectObstacle {
  RectObstacle(this.center, this.halfSize, {this.isJumpable = false});

  final Vector2 center;
  final Vector2 halfSize;
  final bool isJumpable;

  double get left => center.x - halfSize.x;
  double get right => center.x + halfSize.x;
  double get top => center.y - halfSize.y;
  double get bottom => center.y + halfSize.y;

  bool containsPoint(Vector2 p) =>
      (p.x - center.x).abs() <= halfSize.x &&
      (p.y - center.y).abs() <= halfSize.y;
}

class BoliZone {
  BoliZone(this.center, this.radius);

  final Vector2 center;
  final double radius;

  bool contains(Vector2 p) => p.distanceToSquared(center) <= radius * radius;
}

class ArenaDefinition {
  ArenaDefinition({
    required this.name,
    required this.size,
    required this.obstacles,
    required this.boliZones,
  });

  /// Plaza abierta: kiosco sólido al centro, cuatro bancas saltables y dos
  /// postes de boli en los costados.
  factory ArenaDefinition.plaza() {
    return ArenaDefinition(
      name: 'Plaza',
      size: Vector2(1600, 1000),
      obstacles: [
        RectObstacle(Vector2(800, 500), Vector2(70, 50)),
        RectObstacle(Vector2(300, 200), Vector2(60, 18), isJumpable: true),
        RectObstacle(Vector2(1300, 200), Vector2(60, 18), isJumpable: true),
        RectObstacle(Vector2(300, 800), Vector2(60, 18), isJumpable: true),
        RectObstacle(Vector2(1300, 800), Vector2(60, 18), isJumpable: true),
      ],
      boliZones: [
        BoliZone(Vector2(150, 500), 70),
        BoliZone(Vector2(1450, 500), 70),
      ],
    );
  }

  final String name;
  final Vector2 size;
  final List<RectObstacle> obstacles;
  final List<BoliZone> boliZones;

  Vector2 get center => size / 2;

  /// Reparte [count] posiciones sobre una elipse alrededor del centro.
  List<Vector2> spawnPoints(int count) {
    final c = center;
    return [
      for (var i = 0; i < count; i++)
        Vector2(
          c.x + cos(2 * pi * i / count) * size.x * 0.26,
          c.y + sin(2 * pi * i / count) * size.y * 0.28,
        ),
    ];
  }
}
```

`lib/game/physics/circle_rect.dart`:

```dart
import 'dart:math';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';

/// Devuelve cuánto hay que mover el círculo para que deje de solaparse con
/// [obs], o null si no se tocan.
Vector2? resolveCircleVsRect(Vector2 center, double radius, RectObstacle obs) {
  final nearestX = center.x.clamp(obs.left, obs.right).toDouble();
  final nearestY = center.y.clamp(obs.top, obs.bottom).toDouble();
  final dx = center.x - nearestX;
  final dy = center.y - nearestY;
  final distSq = dx * dx + dy * dy;

  if (distSq >= radius * radius) return null;

  if (distSq > 1e-9) {
    final dist = sqrt(distSq);
    final overlap = radius - dist;
    return Vector2(dx / dist * overlap, dy / dist * overlap);
  }

  // El centro está dentro del rectángulo: salir por el borde más cercano.
  final toLeft = center.x - obs.left;
  final toRight = obs.right - center.x;
  final toTop = center.y - obs.top;
  final toBottom = obs.bottom - center.y;
  final nearest = min(min(toLeft, toRight), min(toTop, toBottom));

  if (nearest == toLeft) return Vector2(-(toLeft + radius), 0);
  if (nearest == toRight) return Vector2(toRight + radius, 0);
  if (nearest == toTop) return Vector2(0, -(toTop + radius));
  return Vector2(0, toBottom + radius);
}

/// Devuelve [center] corregido para que el círculo quede dentro de la arena.
Vector2 clampCircleToArena(Vector2 center, double radius, Vector2 arenaSize) {
  return Vector2(
    center.x.clamp(radius, arenaSize.x - radius).toDouble(),
    center.y.clamp(radius, arenaSize.y - radius).toDouble(),
  );
}
```

- [ ] **Step 4: Correr y verificar que pasan**

Run: `flutter test test/game/arena test/game/physics`
Expected: PASS, 13 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/arena lib/game/physics test/game/arena test/game/physics
git commit -m "feat: arena Plaza y geometría círculo-rectángulo"
```

---

### Task 2: PlayerComponent (movimiento, salto, dive, dibujo)

**Files:**
- Create: `lib/game/components/player_component.dart`
- Test: `test/game/components/player_component_test.dart`

**Interfaces:**
- Consumes: `PintaPlayerState`, `PintaVariantConfig` (plan 1).
- Produces:
  - `class PlayerComponent extends PositionComponent`
  - Constructor: `PlayerComponent({required PintaPlayerState state, required PintaVariantConfig config, required String displayName, required Color baseColor, bool isHuman = false, Vector2? position})`
  - Constantes: `baseSpeed = 260`, `bodyRadius = 19`, `jumpVelocity = 320`, `gravity = 980`, `diveDurationSec = 0.28`, `diveCooldownSec = 1.6`, `diveSpeedFactor = 1.9`
  - Campos: `state`, `config`, `displayName`, `baseColor`, `isHuman`, `final Vector2 moveInput`, `final Vector2 velocity`, `double zHeight`
  - Getters: `bool isAirborne`, `bool isDiving`, `double speedMultiplier`
  - Métodos: `bool triggerJump()`, `bool triggerDive()` — devuelven `true` si la acción se ejecutó.

- [ ] **Step 1: Escribir el test que falla**

`test/game/components/player_component_test.dart`:

```dart
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

PlayerComponent crear({PintaPlayerState? state}) {
  return PlayerComponent(
    state: state ?? PintaPlayerState(id: 'a'),
    config: const PintaVariantConfig(variant: PintaVariant.clasica),
    displayName: 'A',
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(100, 100),
  );
}

/// Simula [segundos] a 60 FPS.
void simular(PlayerComponent p, double segundos) {
  final pasos = (segundos * 60).round();
  for (var i = 0; i < pasos; i++) {
    p.update(1 / 60);
  }
}

void main() {
  group('movimiento', () {
    test('corre a 260 px/s en la dirección de entrada', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(230, 0.01));
      expect(p.position.y, closeTo(100, 0.01));
    });

    test('la entrada diagonal no corre más rápido', () {
      final p = crear()..moveInput.setValues(1, 1);
      p.update(1);
      expect(p.position.distanceTo(Vector2(100, 100)), closeTo(260, 0.01));
    });

    test('sin entrada se queda quieto', () {
      final p = crear();
      p.update(1);
      expect(p.position.x, closeTo(100, 0.01));
      expect(p.velocity.length, closeTo(0, 0.01));
    });

    test('quien la lleva corre 7 % más rápido', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isIt = true)
        ..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(100 + 260 * 1.07 * 0.5, 0.01));
    });

    test('con inmunidad recibe el boost de escape de 15 %', () {
      final p = crear(state: PintaPlayerState(id: 'a')..immunityTimer = 2)
        ..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(100 + 260 * 1.15 * 0.5, 0.01));
    });

    test('un eliminado no se mueve', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true)
        ..moveInput.setValues(1, 0);
      p.update(1);
      expect(p.position.x, closeTo(100, 0.01));
    });
  });

  group('salto', () {
    test('sube, supera los 24 px y vuelve al suelo', () {
      final p = crear();
      expect(p.triggerJump(), isTrue);

      var altura = 0.0;
      for (var i = 0; i < 60; i++) {
        p.update(1 / 60);
        if (p.zHeight > altura) altura = p.zHeight;
      }

      expect(altura, greaterThan(24));
      expect(p.zHeight, 0);
      expect(p.isAirborne, isFalse);
    });

    test('no hay doble salto en el aire', () {
      final p = crear()..triggerJump();
      simular(p, 0.2);
      expect(p.isAirborne, isTrue);
      expect(p.triggerJump(), isFalse);
      simular(p, 0.5);
      expect(p.zHeight, 0);
    });

    test('un eliminado no salta', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true);
      expect(p.triggerJump(), isFalse);
    });
  });

  group('dive', () {
    test('impulsa a 1.9x en la dirección de entrada', () {
      final p = crear()..moveInput.setValues(0, 1);
      expect(p.triggerDive(), isTrue);
      expect(p.isDiving, isTrue);
      p.update(0.1);
      expect(p.position.y, closeTo(100 + 260 * 1.9 * 0.1, 0.01));
    });

    test('dura 0.28 s', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.triggerDive();
      simular(p, 0.2);
      expect(p.isDiving, isTrue);
      simular(p, 0.15);
      expect(p.isDiving, isFalse);
    });

    test('sin entrada sale hacia donde mira el personaje', () {
      final p = crear()..moveInput.setValues(0, -1);
      simular(p, 0.1);
      final yAntes = p.position.y;
      p.moveInput.setZero();

      expect(p.triggerDive(), isTrue);
      p.update(0.1);

      expect(p.position.y, closeTo(yAntes - 260 * 1.9 * 0.1, 0.01));
    });

    test('tiene cooldown de 1.6 s', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.triggerDive();
      simular(p, 1.0);
      expect(p.triggerDive(), isFalse);
      simular(p, 0.7);
      expect(p.triggerDive(), isTrue);
    });

    test('un eliminado no hace dive', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true);
      expect(p.triggerDive(), isFalse);
    });
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/game/components/player_component_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/components/player_component.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/components/player_component.dart`:

```dart
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart' show TextStyle, FontWeight;

import '../core/pinta_config.dart';
import '../core/pinta_player_state.dart';

class PlayerComponent extends PositionComponent {
  PlayerComponent({
    required this.state,
    required this.config,
    required this.displayName,
    required this.baseColor,
    this.isHuman = false,
    super.position,
  }) : super(size: Vector2.all(42), anchor: Anchor.center);

  static const double baseSpeed = 260;
  static const double bodyRadius = 19;
  static const double jumpVelocity = 320;
  static const double gravity = 980;
  static const double diveDurationSec = 0.28;
  static const double diveCooldownSec = 1.6;
  static const double diveSpeedFactor = 1.9;

  static const Color _itColor = Color(0xFFE53935);
  static const Color _itRingColor = Color(0x73FF5252);
  static const Color _safeRingColor = Color(0x9940C4FF);
  static const Color _shadowColor = Color(0x40000000);
  static const Color _footColor = Color(0xDD000000);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _black = Color(0xFF000000);

  final PintaPlayerState state;
  final PintaVariantConfig config;
  final String displayName;
  final Color baseColor;
  final bool isHuman;

  /// Dirección deseada. La escribe el input del humano o el driver del bot.
  final Vector2 moveInput = Vector2.zero();
  final Vector2 velocity = Vector2.zero();

  /// Altura simulada sobre el suelo (eje Z).
  double zHeight = 0;

  double _zVelocity = 0;
  double _diveTimer = 0;
  double _diveCooldown = 0;
  final Vector2 _diveDir = Vector2(1, 0);
  final Vector2 _facing = Vector2(1, 0);

  double _walkPhase = 0;
  double _scaleX = 1;
  double _scaleY = 1;
  double _blinkClock = 0;
  bool _wasInAir = false;

  late final TextPaint _namePaint = TextPaint(
    style: TextStyle(
      color: isHuman ? const Color(0xFFFFEB3B) : _white,
      fontSize: 12,
      fontWeight: FontWeight.bold,
    ),
  );

  bool get isAirborne => zHeight > 0;
  bool get isDiving => _diveTimer > 0;

  double get speedMultiplier =>
      (state.isIt ? config.taggerSpeedMultiplier : 1.0) *
      (state.immunityTimer > 0 ? config.escapeBoostMultiplier : 1.0);

  bool triggerJump() {
    if (state.isEliminated || isAirborne) return false;
    _zVelocity = jumpVelocity;
    _scaleX = 0.80;
    _scaleY = 1.25;
    return true;
  }

  bool triggerDive() {
    if (state.isEliminated || _diveCooldown > 0) return false;
    if (moveInput.length2 > 0.0001) {
      _diveDir
        ..setFrom(moveInput)
        ..normalize();
    } else {
      _diveDir.setFrom(_facing);
    }
    _diveTimer = diveDurationSec;
    _diveCooldown = diveCooldownSec;
    _scaleX = 1.32;
    _scaleY = 0.72;
    return true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (state.isEliminated) {
      velocity.setZero();
      return;
    }

    _blinkClock += dt;
    if (_diveCooldown > 0) _diveCooldown = max(0.0, _diveCooldown - dt);

    _updateJump(dt);
    _updateSquash(dt);

    if (_diveTimer > 0) {
      _diveTimer -= dt;
      velocity
        ..setFrom(_diveDir)
        ..scale(baseSpeed * diveSpeedFactor);
    } else if (moveInput.length2 > 0.0001) {
      velocity
        ..setFrom(moveInput)
        ..normalize()
        ..scale(baseSpeed * speedMultiplier);
    } else {
      velocity.setZero();
    }

    position += velocity * dt;

    final speed = velocity.length;
    if (speed > 10) {
      _walkPhase += dt * (speed / 24);
      _facing
        ..setFrom(velocity)
        ..normalize();
    } else {
      _walkPhase = 0;
    }
  }

  void _updateJump(double dt) {
    if (zHeight > 0 || _zVelocity > 0) {
      zHeight += _zVelocity * dt;
      _zVelocity -= gravity * dt;
      if (zHeight <= 0) {
        zHeight = 0;
        _zVelocity = 0;
      }
    }
    if (_wasInAir && zHeight == 0) {
      _scaleX = 1.25;
      _scaleY = 0.78;
    }
    _wasInAir = zHeight > 0;
  }

  void _updateSquash(double dt) {
    final t = (10 * dt).clamp(0.0, 1.0);
    _scaleX += (1 - _scaleX) * t;
    _scaleY += (1 - _scaleY) * t;
  }

  @override
  void render(Canvas canvas) {
    if (state.isEliminated) return;

    final center = Offset(size.x / 2, size.y / 2);

    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 14),
        width: bodyRadius * 1.8,
        height: bodyRadius * 0.8,
      ),
      Paint()..color = _shadowColor,
    );

    if (state.isIt) {
      _drawRing(canvas, center, bodyRadius + 7, _itRingColor, 4);
    } else if (state.isInBoli || state.immunityTimer > 0) {
      _drawRing(canvas, center, bodyRadius + 6, _safeRingColor, 3);
    }

    // Parpadeo mientras dura la inmunidad anti-devolución.
    final blinkOff =
        state.immunityTimer > 0 && (_blinkClock * 10).floor().isOdd;
    final alpha = blinkOff ? 0.35 : 1.0;
    final bodyColor = (state.isIt ? _itColor : baseColor).withValues(
      alpha: alpha,
    );

    final stride = sin(_walkPhase) * 6;

    canvas.save();
    canvas.translate(center.dx, center.dy - zHeight * 0.4);
    canvas.scale(_scaleX, _scaleY);

    final footPaint = Paint()..color = _footColor;
    canvas.drawCircle(
      Offset(-7, bodyRadius * 0.85 + stride * 0.5),
      5,
      footPaint,
    );
    canvas.drawCircle(
      Offset(7, bodyRadius * 0.85 - stride * 0.5),
      5,
      footPaint,
    );

    final bodyPaint = Paint()..color = bodyColor;
    canvas.drawCircle(Offset.zero, bodyRadius, bodyPaint);
    canvas.drawCircle(Offset(-bodyRadius - 2, -stride * 0.6), 5.5, bodyPaint);
    canvas.drawCircle(Offset(bodyRadius + 2, stride * 0.6), 5.5, bodyPaint);

    final eye = Offset(_facing.x * 6, _facing.y * 4);
    final eyeWhite = Paint()..color = _white;
    final pupil = Paint()..color = _black;
    canvas.drawCircle(eye + const Offset(-5, -4), 4, eyeWhite);
    canvas.drawCircle(eye + const Offset(5, -4), 4, eyeWhite);
    canvas.drawCircle(eye + const Offset(-4.5, -4), 2, pupil);
    canvas.drawCircle(eye + const Offset(5.5, -4), 2, pupil);

    canvas.restore();

    _namePaint.render(
      canvas,
      displayName,
      Vector2(size.x / 2, -6 - zHeight * 0.4),
      anchor: Anchor.bottomCenter,
    );
  }

  void _drawRing(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double width,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

Run: `flutter test test/game/components/player_component_test.dart`
Expected: PASS, 14 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/components/player_component.dart test/game/components/player_component_test.dart
git commit -m "feat: PlayerComponent con movimiento, salto y dive"
```

---

### Task 3: Sistemas de partida (colisiones, toques, boli)

**Files:**
- Create: `lib/game/systems/match_systems.dart`
- Test: `test/game/systems/match_systems_test.dart`

**Interfaces:**
- Consumes: `PlayerComponent` (Tarea 2), `ArenaDefinition`, `resolveCircleVsRect`, `clampCircleToArena` (Tarea 1), `RoundController.reportContact`, `RoundController.requestBoli`, `RoundController.mode.leaveBoli` (plan 1).
- Produces:
  - `const double jumpClearance = 24;`
  - `const double maxTagHeightGap = 30;`
  - `void resolveArenaCollisions(PlayerComponent p, ArenaDefinition arena)`
  - `List<(PlayerComponent, PlayerComponent)> detectTags(List<PlayerComponent> players, RoundController round)` — pares que produjeron un traspaso este frame.
  - `void updateBoli(List<PlayerComponent> players, ArenaDefinition arena, RoundController round)`

- [ ] **Step 1: Escribir el test que falla**

`test/game/systems/match_systems_test.dart`:

```dart
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/systems/match_systems.dart';

const config = PintaVariantConfig(variant: PintaVariant.clasica);

PlayerComponent jugador(String id, double x, double y) {
  return PlayerComponent(
    state: PintaPlayerState(id: id),
    config: config,
    displayName: id,
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(x, y),
  );
}

RoundController crearRonda(List<PlayerComponent> ps) {
  return RoundController(
    mode: const PintaModeController(config),
    players: [for (final p in ps) p.state],
    qualifyTarget: 1,
    rng: Random(1),
  );
}

/// Ronda ya en fase de juego y sin nadie llevándola: cada test decide quién.
RoundController rondaEnJuego(List<PlayerComponent> ps) {
  final r = crearRonda(ps);
  for (var i = 0; i < 62; i++) {
    r.update(0.05);
  }
  expect(r.phase, RoundPhase.playing);
  for (final p in ps) {
    p.state.isIt = false;
  }
  return r;
}

void main() {
  final plaza = ArenaDefinition.plaza();

  group('resolveArenaCollisions', () {
    test('un obstáculo sólido empuja al jugador hacia afuera', () {
      // Kiosco: x 730..870, y 450..550.
      final p = jugador('a', 725, 500);
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(711, 0.01));
      expect(p.position.y, closeTo(500, 0.01));
    });

    test('una banca saltable bloquea a quien va por el suelo', () {
      final p = jugador('a', 300, 200);
      resolveArenaCollisions(p, plaza);
      expect(plaza.obstacles[1].containsPoint(p.position), isFalse);
    });

    test('una banca saltable deja pasar a quien va sobre 24 px', () {
      final p = jugador('a', 300, 200)..zHeight = 30;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(300, 0.01));
      expect(p.position.y, closeTo(200, 0.01));
    });

    test('el kiosco sólido bloquea aunque el jugador vaya saltando', () {
      final p = jugador('a', 725, 500)..zHeight = 40;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(711, 0.01));
    });

    test('nadie sale de la arena', () {
      final p = jugador('a', -50, 5000);
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(19, 0.01));
      expect(p.position.y, closeTo(981, 0.01));
    });

    test('un obstáculo pegado al borde no saca al jugador de la arena', () {
      final arena = ArenaDefinition(
        name: 'test',
        size: Vector2(400, 400),
        obstacles: [RectObstacle(Vector2(30, 200), Vector2(20, 50))],
        boliZones: [],
      );
      final p = jugador('a', 12, 200);
      resolveArenaCollisions(p, arena);
      expect(p.position.x, greaterThanOrEqualTo(19));
      expect(p.position.x, lessThanOrEqualTo(381));
    });

    test('un eliminado no se toca', () {
      final p = jugador('a', -50, 500)..state.isEliminated = true;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(-50, 0.01));
    });
  });

  group('detectTags', () {
    test('dos jugadores que se tocan traspasan la pinta', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      final tags = detectTags([a, b], r);

      expect(tags, hasLength(1));
      expect(b.state.isIt, isTrue);
      expect(a.state.isIt, isFalse);
    });

    test('a más de dos radios de distancia no hay toque', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 150, 100);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });

    test('saltando por encima del perseguidor no hay toque', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100)..zHeight = 40;
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });

    test('no hay cadena de traspasos en el mismo frame', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final c = jugador('c', 160, 100);
      final r = rondaEnJuego([a, b, c]);
      a.state.isIt = true;

      final tags = detectTags([a, b, c], r);

      expect(tags, hasLength(1));
      expect(b.state.isIt, isTrue);
      expect(c.state.isIt, isFalse);
    });

    test('los eliminados no participan', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final c = jugador('c', 900, 900);
      final r = rondaEnJuego([a, b, c]);
      a.state.isIt = true;
      b.state.isEliminated = true;

      expect(detectTags([a, b, c], r), isEmpty);
    });

    test('durante la cuenta regresiva no hay toques', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final r = crearRonda([a, b]);
      for (final p in [a, b]) {
        p.state.isIt = false;
      }
      a.state.isIt = true;

      expect(r.phase, RoundPhase.countdown);
      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });
  });

  group('updateBoli', () {
    test('entrar a la zona activa el boli', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isTrue);
      expect(b.state.isInBoli, isFalse);
    });

    test('salir de la zona termina el boli y dispara el cooldown', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);
      updateBoli([a, b], plaza, r);

      a.position = Vector2(400, 500);
      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
      expect(a.state.boliCooldown, 10.0);
    });

    test('quedarse dentro con cooldown no vuelve a activar el boli', () {
      final a = jugador('a', 150, 500)..state.boliCooldown = 5;
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
    });

    test('quien la lleva no obtiene boli aunque esté en la zona', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
    });
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/game/systems/match_systems_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/systems/match_systems.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/systems/match_systems.dart`:

```dart
import '../arena/arena_definition.dart';
import '../components/player_component.dart';
import '../core/round_controller.dart';
import '../physics/circle_rect.dart';

/// Altura mínima para pasar por encima de un obstáculo saltable.
const double jumpClearance = 24;

/// Diferencia de altura máxima para que dos jugadores se toquen.
const double maxTagHeightGap = 30;

/// Saca al jugador de los obstáculos y lo mantiene dentro de la arena.
void resolveArenaCollisions(PlayerComponent p, ArenaDefinition arena) {
  if (p.state.isEliminated) return;
  const radius = PlayerComponent.bodyRadius;

  for (final obs in arena.obstacles) {
    if (obs.isJumpable && p.zHeight >= jumpClearance) continue;
    final push = resolveCircleVsRect(p.position, radius, obs);
    if (push != null) p.position += push;
  }

  p.position = clampCircleToArena(p.position, radius, arena.size);
}

/// Informa a la ronda los pares de jugadores que se tocan. Cada jugador
/// participa como máximo en un traspaso por frame.
List<(PlayerComponent, PlayerComponent)> detectTags(
  List<PlayerComponent> players,
  RoundController round,
) {
  const reach = PlayerComponent.bodyRadius * 2;
  final tags = <(PlayerComponent, PlayerComponent)>[];
  final used = <PlayerComponent>{};

  for (var i = 0; i < players.length; i++) {
    final a = players[i];
    if (a.state.isEliminated) continue;

    for (var j = i + 1; j < players.length; j++) {
      final b = players[j];
      if (b.state.isEliminated) continue;
      if (used.contains(a) || used.contains(b)) continue;
      if ((a.zHeight - b.zHeight).abs() > maxTagHeightGap) continue;
      if (a.position.distanceToSquared(b.position) > reach * reach) continue;

      if (round.reportContact(a.state, b.state)) {
        tags.add((a, b));
        used
          ..add(a)
          ..add(b);
      }
    }
  }
  return tags;
}

/// Activa el boli al entrar a una zona y lo termina al salir.
void updateBoli(
  List<PlayerComponent> players,
  ArenaDefinition arena,
  RoundController round,
) {
  for (final p in players) {
    if (p.state.isEliminated) continue;
    final inside = arena.boliZones.any((z) => z.contains(p.position));
    if (inside && !p.state.isInBoli) {
      round.requestBoli(p.state);
    } else if (!inside && p.state.isInBoli) {
      round.mode.leaveBoli(p.state);
    }
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

Run: `flutter test test/game/systems/match_systems_test.dart`
Expected: PASS, 17 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/systems test/game/systems
git commit -m "feat: sistemas de colisión con arena, toques y boli"
```

---

### Task 4: HUD (datos y overlay)

**Files:**
- Create: `lib/ui/hud/pinta_hud_data.dart`
- Create: `lib/ui/hud/pinta_hud_overlay.dart`
- Test: `test/ui/hud/pinta_hud_test.dart`

**Interfaces:**
- Consumes: `RoundController`, `RoundPhase`, `PintaPlayerState` (plan 1).
- Produces:
  - `enum HudRole { laLlevas, enBoli, escapa, eliminado }`
  - `class PintaHudData` con campos `role`, `health`, `timeRemaining`, `countdownRemaining`, `alive`, `qualifyTarget`, `phase`; constructor `const PintaHudData({...})` con todos opcionales; `factory PintaHudData.fromRound(RoundController round, PintaPlayerState local)`; `bool get localQualified`.
  - `class PintaHudOverlay extends StatelessWidget` con `const PintaHudOverlay({required ValueListenable<PintaHudData> hud, required VoidCallback onJump, required VoidCallback onDive, required VoidCallback onRestart})`

- [ ] **Step 1: Escribir el test que falla**

`test/ui/hud/pinta_hud_test.dart`:

```dart
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/ui/hud/pinta_hud_data.dart';
import 'package:pinta_game/ui/hud/pinta_hud_overlay.dart';

RoundController crearRonda(List<PintaPlayerState> players) {
  return RoundController(
    mode: const PintaModeController(
      PintaVariantConfig(variant: PintaVariant.clasica),
    ),
    players: players,
    qualifyTarget: 2,
    rng: Random(1),
  );
}

void main() {
  group('PintaHudData.fromRound', () {
    late List<PintaPlayerState> players;
    late RoundController round;
    late PintaPlayerState local;

    setUp(() {
      players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
      round = crearRonda(players);
      for (final p in players) {
        p.isIt = false;
      }
      local = players[0];
    });

    test('copia reloj, vivos, cupo y fase', () {
      final d = PintaHudData.fromRound(round, local);
      expect(d.timeRemaining, 75);
      expect(d.countdownRemaining, 3);
      expect(d.alive, 4);
      expect(d.qualifyTarget, 2);
      expect(d.phase, RoundPhase.countdown);
      expect(d.health, 100);
    });

    test('rol escapa por defecto', () {
      expect(PintaHudData.fromRound(round, local).role, HudRole.escapa);
    });

    test('rol laLlevas', () {
      local.isIt = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.laLlevas);
    });

    test('rol enBoli', () {
      local.isInBoli = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.enBoli);
    });

    test('rol eliminado tiene prioridad', () {
      local
        ..isIt = true
        ..isEliminated = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.eliminado);
    });

    test('localQualified solo con ronda terminada y jugador vivo', () {
      const jugando = PintaHudData(phase: RoundPhase.playing);
      const gano = PintaHudData(phase: RoundPhase.finished);
      const perdio = PintaHudData(
        phase: RoundPhase.finished,
        role: HudRole.eliminado,
      );
      expect(jugando.localQualified, isFalse);
      expect(gano.localQualified, isTrue);
      expect(perdio.localQualified, isFalse);
    });
  });

  group('PintaHudOverlay', () {
    late ValueNotifier<PintaHudData> hud;
    late int saltos;
    late int dives;
    late int reinicios;

    Future<void> montar(WidgetTester tester, PintaHudData data) async {
      hud = ValueNotifier(data);
      saltos = 0;
      dives = 0;
      reinicios = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PintaHudOverlay(
              hud: hud,
              onJump: () => saltos++,
              onDive: () => dives++,
              onRestart: () => reinicios++,
            ),
          ),
        ),
      );
    }

    testWidgets('muestra el rol, el reloj y los vivos', (tester) async {
      await montar(
        tester,
        const PintaHudData(
          role: HudRole.laLlevas,
          phase: RoundPhase.playing,
          timeRemaining: 42.3,
          alive: 6,
          qualifyTarget: 4,
        ),
      );
      expect(find.text('TÚ LA LLEVAS'), findsOneWidget);
      expect(find.text('43 s'), findsOneWidget);
      expect(find.text('Vivos 6 / 4'), findsOneWidget);
    });

    testWidgets('muestra cada etiqueta de rol', (tester) async {
      await montar(
        tester,
        const PintaHudData(role: HudRole.enBoli, phase: RoundPhase.playing),
      );
      expect(find.text('EN BOLI'), findsOneWidget);

      hud.value = const PintaHudData(
        role: HudRole.escapa,
        phase: RoundPhase.playing,
      );
      await tester.pump();
      expect(find.text('ESCAPA'), findsOneWidget);

      hud.value = const PintaHudData(
        role: HudRole.eliminado,
        phase: RoundPhase.playing,
      );
      await tester.pump();
      expect(find.text('ELIMINADO'), findsOneWidget);
    });

    testWidgets('muestra la cuenta regresiva redondeada hacia arriba', (
      tester,
    ) async {
      await montar(
        tester,
        const PintaHudData(
          phase: RoundPhase.countdown,
          countdownRemaining: 2.4,
        ),
      );
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('los botones SALTO y DIVE disparan sus acciones', (
      tester,
    ) async {
      await montar(tester, const PintaHudData(phase: RoundPhase.playing));
      await tester.tap(find.text('SALTO'));
      await tester.tap(find.text('DIVE'));
      expect(saltos, 1);
      expect(dives, 1);
    });

    testWidgets('al clasificar ofrece jugar de nuevo', (tester) async {
      await montar(tester, const PintaHudData(phase: RoundPhase.finished));
      expect(find.text('¡CLASIFICASTE!'), findsOneWidget);
      await tester.tap(find.text('Jugar de nuevo'));
      expect(reinicios, 1);
    });

    testWidgets('al quedar eliminado lo informa', (tester) async {
      await montar(
        tester,
        const PintaHudData(
          phase: RoundPhase.finished,
          role: HudRole.eliminado,
        ),
      );
      expect(find.text('QUEDASTE FUERA'), findsOneWidget);
      expect(find.text('¡CLASIFICASTE!'), findsNothing);
    });
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/ui/hud/pinta_hud_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/ui/hud/pinta_hud_data.dart'`.

- [ ] **Step 3: Implementar los datos**

`lib/ui/hud/pinta_hud_data.dart`:

```dart
import '../../game/core/pinta_player_state.dart';
import '../../game/core/round_controller.dart';

enum HudRole { laLlevas, enBoli, escapa, eliminado }

/// Snapshot inmutable de lo que el HUD necesita dibujar.
class PintaHudData {
  const PintaHudData({
    this.role = HudRole.escapa,
    this.health = 100,
    this.timeRemaining = 0,
    this.countdownRemaining = 0,
    this.alive = 0,
    this.qualifyTarget = 0,
    this.phase = RoundPhase.countdown,
  });

  factory PintaHudData.fromRound(
    RoundController round,
    PintaPlayerState local,
  ) {
    final HudRole role;
    if (local.isEliminated) {
      role = HudRole.eliminado;
    } else if (local.isIt) {
      role = HudRole.laLlevas;
    } else if (local.isInBoli) {
      role = HudRole.enBoli;
    } else {
      role = HudRole.escapa;
    }
    return PintaHudData(
      role: role,
      health: local.health,
      timeRemaining: round.timeRemaining,
      countdownRemaining: round.countdownRemaining,
      alive: round.aliveCount,
      qualifyTarget: round.qualifyTarget,
      phase: round.phase,
    );
  }

  final HudRole role;
  final double health;
  final double timeRemaining;
  final double countdownRemaining;
  final int alive;
  final int qualifyTarget;
  final RoundPhase phase;

  bool get localQualified =>
      phase == RoundPhase.finished && role != HudRole.eliminado;
}
```

- [ ] **Step 4: Implementar el overlay**

`lib/ui/hud/pinta_hud_overlay.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/core/round_controller.dart';
import 'pinta_hud_data.dart';

class PintaHudOverlay extends StatelessWidget {
  const PintaHudOverlay({
    super.key,
    required this.hud,
    required this.onJump,
    required this.onDive,
    required this.onRestart,
  });

  final ValueListenable<PintaHudData> hud;
  final VoidCallback onJump;
  final VoidCallback onDive;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PintaHudData>(
      valueListenable: hud,
      builder: (context, data, _) {
        return SafeArea(
          child: Stack(
            children: [
              Positioned(top: 12, left: 12, child: _RoleCard(data: data)),
              Positioned(top: 12, right: 12, child: _RoundCard(data: data)),
              if (data.phase == RoundPhase.countdown)
                Center(child: _BigText('${data.countdownRemaining.ceil()}')),
              if (data.phase == RoundPhase.finished)
                Center(
                  child: _FinishedPanel(
                    qualified: data.localQualified,
                    onRestart: onRestart,
                  ),
                ),
              if (data.phase != RoundPhase.finished)
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: Row(
                    children: [
                      _ActionButton(label: 'DIVE', onPressed: onDive),
                      const SizedBox(width: 16),
                      _ActionButton(label: 'SALTO', onPressed: onJump),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.data});

  final PintaHudData data;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (data.role) {
      HudRole.laLlevas => ('TÚ LA LLEVAS', const Color(0xFFE53935)),
      HudRole.enBoli => ('EN BOLI', const Color(0xFF039BE5)),
      HudRole.escapa => ('ESCAPA', const Color(0xFF43A047)),
      HudRole.eliminado => ('ELIMINADO', const Color(0xFF616161)),
    };
    return _Panel(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: _textStyle(18)),
          const SizedBox(height: 6),
          SizedBox(
            width: 150,
            child: LinearProgressIndicator(
              value: (data.health / 100).clamp(0.0, 1.0),
              minHeight: 8,
              color: const Color(0xFFFFFFFF),
              backgroundColor: const Color(0x55000000),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundCard extends StatelessWidget {
  const _RoundCard({required this.data});

  final PintaHudData data;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      color: const Color(0xCC263238),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${data.timeRemaining.ceil()} s', style: _textStyle(22)),
          Text(
            'Vivos ${data.alive} / ${data.qualifyTarget}',
            style: _textStyle(14),
          ),
        ],
      ),
    );
  }
}

class _FinishedPanel extends StatelessWidget {
  const _FinishedPanel({required this.qualified, required this.onRestart});

  final bool qualified;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BigText(qualified ? '¡CLASIFICASTE!' : 'QUEDASTE FUERA'),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: onRestart,
          child: const Text('Jugar de nuevo'),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onPressed(),
      child: Container(
        width: 84,
        height: 84,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0x99FFFFFF),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF263238),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class _BigText extends StatelessWidget {
  const _BigText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 64,
        fontWeight: FontWeight.w900,
        shadows: [Shadow(blurRadius: 12, color: Color(0xAA000000))],
      ),
    );
  }
}

TextStyle _textStyle(double size) => TextStyle(
  color: const Color(0xFFFFFFFF),
  fontSize: size,
  fontWeight: FontWeight.bold,
);
```

- [ ] **Step 5: Correr y verificar que pasa**

Run: `flutter test test/ui/hud/pinta_hud_test.dart`
Expected: PASS, 12 tests.

- [ ] **Step 6: Commit**

```bash
git add lib/ui/hud test/ui/hud
git commit -m "feat: HUD con rol, vida, reloj y botones de acción"
```

---

### Task 5: PintaGame, entrada y pantalla principal

**Files:**
- Create: `lib/game/input/input_mixer.dart`
- Create: `lib/game/ai/dummy_driver.dart`
- Create: `lib/game/components/arena_component.dart`
- Create: `lib/game/pinta_game.dart`
- Modify: `lib/main.dart` (reemplazo completo de la plantilla del contador)
- Modify: `test/widget_test.dart` (reemplazo completo)
- Modify: `pubspec.yaml` (dev dependency `flame_test`)
- Test: `test/game/input/input_mixer_test.dart`
- Test: `test/game/pinta_game_test.dart`

**Interfaces:**
- Consumes: todo lo producido en las Tareas 1–4 y `RoundController`, `PintaModeController`, `PintaVariantConfig`, `PintaPlayerState` del plan 1.
- Produces:
  - `Vector2 combineInput(Vector2 keyboard, Vector2 joystick)` — suma acotada a magnitud 1.
  - `class DummyDriver { DummyDriver(PlayerComponent player, Random rng); void update(double dt, {required bool playing}); }`
  - `class ArenaComponent extends Component { ArenaComponent(ArenaDefinition arena); }`
  - `class PintaGame extends FlameGame with KeyboardEvents` con constructor `PintaGame({int playerCount = 8, int qualifyTarget = 4, PintaVariantConfig config, ArenaDefinition? arena, Random? rng})`; campos `players`, `localPlayer`, `round`, `arena`, `ValueNotifier<PintaHudData> hud`; métodos `void jump()`, `void dive()`.
  - `class PintaApp extends StatelessWidget` y `class PintaGameScreen extends StatefulWidget` en `lib/main.dart`.

- [ ] **Step 1: Agregar flame_test**

Run: `flutter pub add --dev flame_test`
Expected: `Changed N dependencies!`

- [ ] **Step 2: Escribir los tests que fallan**

`test/game/input/input_mixer_test.dart`:

```dart
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/input/input_mixer.dart';

void main() {
  test('sin entrada devuelve cero', () {
    expect(combineInput(Vector2.zero(), Vector2.zero()).length, 0);
  });

  test('solo teclado pasa tal cual', () {
    final v = combineInput(Vector2(1, 0), Vector2.zero());
    expect(v.x, closeTo(1, 0.01));
    expect(v.y, closeTo(0, 0.01));
  });

  test('solo joystick conserva la inclinación parcial', () {
    final v = combineInput(Vector2.zero(), Vector2(0, 0.5));
    expect(v.y, closeTo(0.5, 0.01));
  });

  test('teclado y joystick juntos no superan magnitud 1', () {
    final v = combineInput(Vector2(1, 0), Vector2(1, 0));
    expect(v.length, closeTo(1, 0.01));
  });

  test('entradas opuestas se cancelan', () {
    final v = combineInput(Vector2(1, 0), Vector2(-1, 0));
    expect(v.length, closeTo(0, 0.01));
  });

  test('no modifica los vectores de entrada', () {
    final k = Vector2(1, 0);
    final j = Vector2(1, 0);
    combineInput(k, j);
    expect(k.x, 1);
    expect(j.x, 1);
  });
}
```

`test/game/pinta_game_test.dart`:

```dart
import 'dart:math';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/ui/hud/pinta_hud_data.dart';

void simular(PintaGame game, double segundos) {
  final pasos = (segundos / 0.05).ceil();
  for (var i = 0; i < pasos; i++) {
    game.update(0.05);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWithGame<PintaGame>(
    'crea 8 jugadores, un humano y un perseguidor',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      expect(game.players, hasLength(8));
      expect(game.players.where((p) => p.isHuman), hasLength(1));
      expect(game.localPlayer.isHuman, isTrue);
      expect(game.players.where((p) => p.state.isIt), hasLength(1));
      expect(game.round.phase, RoundPhase.countdown);
    },
  );

  testWithGame<PintaGame>(
    'nadie se mueve durante la cuenta regresiva',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      final inicio = [for (final p in game.players) p.position.clone()];
      simular(game, 2.0);
      for (var i = 0; i < game.players.length; i++) {
        expect(game.players[i].position.distanceTo(inicio[i]), closeTo(0, 0.01));
      }
    },
  );

  testWithGame<PintaGame>(
    'el salto y el dive solo funcionan en fase de juego',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      game.jump();
      game.update(0.05);
      expect(game.localPlayer.isAirborne, isFalse);

      simular(game, 3.2);
      game.jump();
      game.update(0.05);
      expect(game.localPlayer.isAirborne, isTrue);
    },
  );

  testWithGame<PintaGame>(
    'el HUD se actualiza mientras se juega',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      simular(game, 5.0);
      expect(game.hud.value.phase, RoundPhase.playing);
      expect(game.hud.value.alive, 8);
      expect(game.hud.value.timeRemaining, lessThan(75));
    },
  );

  testWithGame<PintaGame>(
    'una ronda completa termina con 4 clasificados dentro de la arena',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      simular(game, 90);

      expect(game.round.phase, RoundPhase.finished);
      expect(game.round.aliveCount, 4);
      expect(game.hud.value.phase, RoundPhase.finished);
      expect(game.hud.value.role, isIn(HudRole.values));

      const r = PlayerComponent.bodyRadius;
      for (final p in game.players) {
        expect(p.position.x, inInclusiveRange(r - 0.01, game.arena.size.x - r + 0.01));
        expect(p.position.y, inInclusiveRange(r - 0.01, game.arena.size.y - r + 0.01));
      }
    },
  );
}
```

Reemplazar `test/widget_test.dart` completo por:

```dart
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/main.dart';

void main() {
  testWidgets('la app arranca y muestra el juego', (tester) async {
    await tester.pumpWidget(const PintaApp());
    expect(find.byType(GameWidget<PintaGame>), findsOneWidget);
  });
}
```

- [ ] **Step 3: Correr y verificar que fallan**

Run: `flutter test test/game/input test/game/pinta_game_test.dart test/widget_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/input/input_mixer.dart'` y `'lib/game/pinta_game.dart'`.

- [ ] **Step 4: Implementar la mezcla de entrada**

`lib/game/input/input_mixer.dart`:

```dart
import 'package:flame/components.dart';

/// Suma teclado y joystick. El resultado nunca supera magnitud 1.
Vector2 combineInput(Vector2 keyboard, Vector2 joystick) {
  final sum = keyboard + joystick;
  if (sum.length2 > 1) sum.normalize();
  return sum;
}
```

- [ ] **Step 5: Implementar los muñecos**

`lib/game/ai/dummy_driver.dart`:

```dart
import 'dart:math';

import '../components/player_component.dart';

/// Rival sin inteligencia: cambia de dirección al azar cada ~1 s.
/// El plan 3 lo reemplaza por bots con IA.
class DummyDriver {
  DummyDriver(this.player, this._rng);

  final PlayerComponent player;
  final Random _rng;
  double _timer = 0;

  void update(double dt, {required bool playing}) {
    if (!playing) {
      player.moveInput.setZero();
      return;
    }
    _timer -= dt;
    if (_timer <= 0) {
      _timer = 0.8 + _rng.nextDouble();
      final angle = _rng.nextDouble() * 2 * pi;
      player.moveInput.setValues(cos(angle), sin(angle));
    }
  }
}
```

- [ ] **Step 6: Implementar el dibujo de la arena**

`lib/game/components/arena_component.dart`:

```dart
import 'dart:ui';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';

class ArenaComponent extends Component {
  ArenaComponent(this.arena) : super(priority: -1000);

  final ArenaDefinition arena;

  static final Paint _floor = Paint()..color = const Color(0xFF7CB342);
  static final Paint _border = Paint()
    ..color = const Color(0xFF33691E)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8;
  static final Paint _solid = Paint()..color = const Color(0xFF6D4C41);
  static final Paint _jumpable = Paint()..color = const Color(0xFFBCAAA4);
  static final Paint _boliFill = Paint()..color = const Color(0x5540C4FF);
  static final Paint _boliEdge = Paint()
    ..color = const Color(0xFF40C4FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;

  @override
  void render(Canvas canvas) {
    final bounds = Rect.fromLTWH(0, 0, arena.size.x, arena.size.y);
    canvas.drawRect(bounds, _floor);
    canvas.drawRect(bounds, _border);

    for (final zone in arena.boliZones) {
      final c = Offset(zone.center.x, zone.center.y);
      canvas.drawCircle(c, zone.radius, _boliFill);
      canvas.drawCircle(c, zone.radius, _boliEdge);
    }

    for (final obs in arena.obstacles) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(obs.left, obs.top, obs.right, obs.bottom),
          const Radius.circular(8),
        ),
        obs.isJumpable ? _jumpable : _solid,
      );
    }
  }
}
```

- [ ] **Step 7: Implementar PintaGame**

`lib/game/pinta_game.dart`:

```dart
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/experimental.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../ui/hud/pinta_hud_data.dart';
import 'ai/dummy_driver.dart';
import 'arena/arena_definition.dart';
import 'components/arena_component.dart';
import 'components/player_component.dart';
import 'core/pinta_config.dart';
import 'core/pinta_mode_controller.dart';
import 'core/pinta_player_state.dart';
import 'core/round_controller.dart';
import 'input/input_mixer.dart';
import 'systems/match_systems.dart';

class PintaGame extends FlameGame with KeyboardEvents {
  PintaGame({
    this.playerCount = 8,
    this.qualifyTarget = 4,
    this.config = const PintaVariantConfig(variant: PintaVariant.clasica),
    ArenaDefinition? arena,
    Random? rng,
  })  : arena = arena ?? ArenaDefinition.plaza(),
        _rng = rng ?? Random(),
        super(
          camera: CameraComponent.withFixedResolution(
            width: viewWidth,
            height: viewHeight,
          ),
        );

  static const double viewWidth = 960;
  static const double viewHeight = 540;
  static const double hudIntervalSec = 0.1;

  static const List<Color> _palette = [
    Color(0xFF42A5F5),
    Color(0xFFFFCA28),
    Color(0xFFAB47BC),
    Color(0xFF26A69A),
    Color(0xFFFF7043),
    Color(0xFF8D6E63),
    Color(0xFFEC407A),
    Color(0xFF5C6BC0),
  ];

  final int playerCount;
  final int qualifyTarget;
  final PintaVariantConfig config;
  final ArenaDefinition arena;
  final Random _rng;

  final ValueNotifier<PintaHudData> hud = ValueNotifier(const PintaHudData());
  final List<PlayerComponent> players = [];
  final List<DummyDriver> _dummies = [];
  final Vector2 _keyboardDir = Vector2.zero();

  late final PlayerComponent localPlayer;
  late final RoundController round;
  late final JoystickComponent joystick;

  double _hudTimer = 0;

  @override
  Color backgroundColor() => const Color(0xFF1B3A1F);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    world.add(ArenaComponent(arena));

    final spawns = arena.spawnPoints(playerCount);
    for (var i = 0; i < playerCount; i++) {
      final player = PlayerComponent(
        state: PintaPlayerState(id: 'p$i', health: config.maxHealth),
        config: config,
        displayName: i == 0 ? 'Tú' : 'Bot $i',
        baseColor: _palette[i % _palette.length],
        isHuman: i == 0,
        position: spawns[i],
      );
      players.add(player);
      world.add(player);
      if (i > 0) _dummies.add(DummyDriver(player, _rng));
    }
    localPlayer = players.first;

    round = RoundController(
      mode: PintaModeController(config),
      players: [for (final p in players) p.state],
      qualifyTarget: qualifyTarget,
      rng: _rng,
    );

    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 24,
        paint: Paint()..color = const Color(0xCCFFFFFF),
      ),
      background: CircleComponent(
        radius: 60,
        paint: Paint()..color = const Color(0x55FFFFFF),
      ),
      margin: const EdgeInsets.only(left: 40, bottom: 40),
    );
    camera.viewport.add(joystick);

    camera.follow(localPlayer);
    camera.setBounds(
      Rectangle.fromLTWH(0, 0, arena.size.x, arena.size.y),
      considerViewport: true,
    );

    hud.value = PintaHudData.fromRound(round, localPlayer.state);
  }

  void jump() {
    if (round.phase == RoundPhase.playing) localPlayer.triggerJump();
  }

  void dive() {
    if (round.phase == RoundPhase.playing) localPlayer.triggerDive();
  }

  @override
  void update(double dt) {
    final playing = round.phase == RoundPhase.playing;

    if (playing) {
      localPlayer.moveInput.setFrom(
        combineInput(_keyboardDir, joystick.relativeDelta),
      );
    } else {
      localPlayer.moveInput.setZero();
    }
    for (final dummy in _dummies) {
      dummy.update(dt, playing: playing);
    }

    super.update(dt);

    // Antes de avanzar la ronda: quien cae eliminado este frame ya quedó
    // dentro de la arena.
    for (final p in players) {
      resolveArenaCollisions(p, arena);
      p.priority = p.position.y.toInt();
    }

    round.update(dt);

    if (round.phase == RoundPhase.playing) {
      detectTags(players, round);
      updateBoli(players, arena, round);
    }

    _hudTimer += dt;
    if (_hudTimer >= hudIntervalSec) {
      _hudTimer = 0;
      hud.value = PintaHudData.fromRound(round, localPlayer.state);
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    double x = 0;
    double y = 0;
    if (keysPressed.contains(LogicalKeyboardKey.keyA) ||
        keysPressed.contains(LogicalKeyboardKey.arrowLeft)) {
      x -= 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyD) ||
        keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
      x += 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyW) ||
        keysPressed.contains(LogicalKeyboardKey.arrowUp)) {
      y -= 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown)) {
      y += 1;
    }
    _keyboardDir.setValues(x, y);

    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) jump();
      if (event.logicalKey == LogicalKeyboardKey.shiftLeft ||
          event.logicalKey == LogicalKeyboardKey.keyK) {
        dive();
      }
    }
    return KeyEventResult.handled;
  }
}
```

- [ ] **Step 8: Reemplazar main.dart**

`lib/main.dart` completo:

```dart
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/pinta_game.dart';
import 'ui/hud/pinta_hud_overlay.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const PintaApp());
}

class PintaApp extends StatelessWidget {
  const PintaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Pinta Game',
      debugShowCheckedModeBanner: false,
      home: PintaGameScreen(),
    );
  }
}

class PintaGameScreen extends StatefulWidget {
  const PintaGameScreen({super.key});

  @override
  State<PintaGameScreen> createState() => _PintaGameScreenState();
}

class _PintaGameScreenState extends State<PintaGameScreen> {
  int _roundNumber = 1;
  PintaGame _game = PintaGame();

  void _restart() {
    setState(() {
      _roundNumber++;
      _game = PintaGame();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<PintaGame>(
        key: ValueKey('round_$_roundNumber'),
        game: _game,
        overlayBuilderMap: {
          'hud': (context, game) => PintaHudOverlay(
            hud: game.hud,
            onJump: game.jump,
            onDive: game.dive,
            onRestart: _restart,
          ),
        },
        initialActiveOverlays: const ['hud'],
      ),
    );
  }
}
```

- [ ] **Step 9: Correr toda la suite**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` y `All tests passed!` (57 del plan 1 + 13 + 14 + 17 + 12 + 6 + 5 + 1 = 125 tests).

- [ ] **Step 10: Verificación manual en el dispositivo**

Run: `flutter run -d macos` (o `-d chrome`)

Comprobar cada punto:

1. Aparece la plaza con 8 personajes y la cuenta regresiva 3-2-1; nadie se mueve hasta que termina.
2. WASD o flechas mueven a "Tú"; la cámara lo sigue y no muestra fuera de la arena.
3. Espacio salta: se puede pasar sobre una banca clara saltando, y no se puede atravesar el kiosco oscuro.
4. Shift o K hace dive; no se puede repetir antes de 1.6 s.
5. Al tocar a un muñeco llevándola, el HUD cambia de "TÚ LA LLEVAS" a "ESCAPA" y el personaje parpadea 3 s.
6. Mientras la llevas, la barra de vida baja; en una zona celeste aparece "EN BOLI" unos 3 s.
7. La ronda termina con 4 vivos o a los 75 s, aparece "¡CLASIFICASTE!" o "QUEDASTE FUERA", y "Jugar de nuevo" inicia una ronda limpia.
8. En un teléfono o emulador: el joystick mueve al personaje y los botones SALTO y DIVE responden.

Si algún punto falla, corrígelo antes del commit y agrega un test que lo reproduzca.

- [ ] **Step 11: Commit**

```bash
git add -A
git commit -m "feat: ronda jugable de pinta clásica con HUD y reinicio"
```
