import 'dart:math';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';
import '../core/power_ups.dart';
import '../physics/circle_rect.dart';

/// Un power-up que está en el suelo.
class CollectibleSpot {
  CollectibleSpot(this.type, this.position);

  final PowerUpType type;
  final Vector2 position;
}

/// Decide cuándo y dónde aparece cada power-up: hasta [maxActive] a la vez,
/// uno nuevo cada [intervalSec], siempre en un lugar libre.
class CollectibleSpawner {
  CollectibleSpawner({
    required this.arena,
    required this._rng,
    this.maxActive = 5,
    this.intervalSec = 6,
  }) : _timer = intervalSec;

  static const double clearance = 30;
  static const double wallMargin = 60;
  static const double minSpacing = 90;
  static const int maxAttempts = 30;

  /// Probabilidad de cada tipo: más ayudas que trampas.
  static const Map<PowerUpType, int> weights = {
    PowerUpType.speedBoost: 4,
    PowerUpType.shield: 3,
    PowerUpType.slowTrap: 2,
  };

  final ArenaDefinition arena;
  final int maxActive;
  final double intervalSec;
  final Random _rng;
  double _timer;

  /// Avanza el reloj. Devuelve el power-up nuevo, o null si no toca o no
  /// hay lugar. [active] son los que ya están en el suelo.
  CollectibleSpot? update(double dt, List<CollectibleSpot> active) {
    _timer -= dt;
    if (_timer > 0) return null;
    _timer += intervalSec;
    if (_timer <= 0) _timer = intervalSec;
    if (active.length >= maxActive) return null;

    final position = _freePosition(active);
    if (position == null) return null;
    return CollectibleSpot(_pickType(), position);
  }

  PowerUpType _pickType() {
    final total = weights.values.reduce((a, b) => a + b);
    var roll = _rng.nextInt(total);
    for (final MapEntry(key: type, value: w) in weights.entries) {
      if (roll < w) return type;
      roll -= w;
    }
    return PowerUpType.speedBoost;
  }

  Vector2? _freePosition(List<CollectibleSpot> active) {
    final spanX = arena.size.x - wallMargin * 2;
    final spanY = arena.size.y - wallMargin * 2;
    for (var i = 0; i < maxAttempts; i++) {
      final p = Vector2(
        wallMargin + _rng.nextDouble() * spanX,
        wallMargin + _rng.nextDouble() * spanY,
      );
      if (isFree(p, active)) return p;
    }
    return null;
  }

  /// Libre de obstáculos, fuera de los boli y lejos de otros power-ups.
  bool isFree(Vector2 p, List<CollectibleSpot> active) {
    for (final obs in arena.obstacles) {
      if (resolveCircleVsRect(p, clearance, obs) != null) return false;
    }
    for (final zone in arena.boliZones) {
      if (p.distanceTo(zone.center) < zone.radius + clearance) return false;
    }
    for (final c in active) {
      if (p.distanceTo(c.position) < minSpacing) return false;
    }
    return true;
  }
}
