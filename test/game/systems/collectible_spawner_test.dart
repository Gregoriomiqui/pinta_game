import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/core/power_ups.dart';
import 'package:pinta_game/game/physics/circle_rect.dart';
import 'package:pinta_game/game/systems/collectible_spawner.dart';

void main() {
  test('aparece uno cada 6 s', () {
    final s = CollectibleSpawner(
      arena: ArenaDefinition.plaza(),
      rng: Random(1),
    );
    expect(s.update(5.9, const []), isNull);
    expect(s.update(0.2, const []), isNotNull);
    expect(s.update(5.0, const []), isNull);
    expect(s.update(1.0, const []), isNotNull);
  });

  test('nunca hay más de 5 a la vez', () {
    final s = CollectibleSpawner(
      arena: ArenaDefinition.plaza(),
      rng: Random(2),
    );
    final active = <CollectibleSpot>[];
    for (var i = 0; i < 400; i++) {
      final spot = s.update(0.5, active);
      if (spot != null) active.add(spot);
    }
    expect(active, hasLength(5));
  });

  for (final arena in [
    ArenaDefinition.plaza(),
    ArenaDefinition.laberinto(),
    ArenaDefinition.circuito(),
    ArenaDefinition.cancha(),
  ]) {
    test('${arena.name}: nunca dentro de obstáculos ni de boli', () {
      for (var seed = 0; seed < 20; seed++) {
        final s = CollectibleSpawner(
          arena: arena,
          rng: Random(seed),
          intervalSec: 1,
        );
        final active = <CollectibleSpot>[];
        for (var i = 0; i < 5; i++) {
          final spot = s.update(1, active);
          if (spot == null) continue;
          for (final o in arena.obstacles) {
            expect(resolveCircleVsRect(spot.position, 25, o), isNull);
          }
          for (final z in arena.boliZones) {
            expect(z.contains(spot.position), isFalse);
          }
          for (final other in active) {
            expect(
              spot.position.distanceTo(other.position),
              greaterThanOrEqualTo(CollectibleSpawner.minSpacing),
            );
          }
          active.add(spot);
        }
      }
    });
  }

  test('salen los tres tipos y hay más ayudas que trampas', () {
    final s = CollectibleSpawner(
      arena: ArenaDefinition.plaza(),
      rng: Random(3),
      intervalSec: 1,
    );
    final counts = {for (final t in PowerUpType.values) t: 0};
    for (var i = 0; i < 900; i++) {
      final spot = s.update(1, const []);
      if (spot != null) counts[spot.type] = counts[spot.type]! + 1;
    }
    for (final t in PowerUpType.values) {
      expect(counts[t], greaterThan(0));
    }
    expect(
      counts[PowerUpType.slowTrap],
      lessThan(counts[PowerUpType.speedBoost]!),
    );
  });

  test('es repetible con la semilla', () {
    List<String> serie(int seed) {
      final s = CollectibleSpawner(
        arena: ArenaDefinition.plaza(),
        rng: Random(seed),
        intervalSec: 1,
      );
      return [
        for (var i = 0; i < 5; i++) s.update(1, const [])!.position.toString(),
      ];
    }

    expect(serie(7), serie(7));
  });
}
