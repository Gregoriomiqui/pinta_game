import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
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

  group('arenas por variante', () {
    final arenas = {
      'laberinto': ArenaDefinition.laberinto(),
      'circuito': ArenaDefinition.circuito(),
      'patio': ArenaDefinition.patio(),
      'cancha': ArenaDefinition.cancha(),
      'patio de colores': ArenaDefinition.patioDeColores(),
    };

    test('cada variante tiene su arena', () {
      expect(ArenaDefinition.forVariant(PintaVariant.clasica).name, 'Plaza');
      expect(
        ArenaDefinition.forVariant(PintaVariant.mitosis).name,
        'Laberinto',
      );
      expect(ArenaDefinition.forVariant(PintaVariant.parkour).name, 'Circuito');
      expect(ArenaDefinition.forVariant(PintaVariant.congelada).name, 'Patio');
      expect(
        ArenaDefinition.forVariant(PintaVariant.colores).name,
        'Patio de colores',
      );
      expect(
        ArenaDefinition.forVariant(PintaVariant.balonEquipos).name,
        'Cancha',
      );
    });

    test('el patio de colores no tiene boli: el refugio son los colores', () {
      expect(ArenaDefinition.patioDeColores().boliZones, isEmpty);
    });

    for (final MapEntry(key: nombre, value: arena) in arenas.entries) {
      test('$nombre tiene obstáculos saltables', () {
        expect(arena.obstacles.any((o) => o.isJumpable), isTrue);
        if (nombre != 'patio de colores') expect(arena.boliZones, isNotEmpty);
      });

      for (final n in [8, 16]) {
        test('$nombre: los $n puntos de spawn son válidos', () {
          final spawns = arena.spawnPoints(n);
          for (final s in spawns) {
            expect(s.x, inInclusiveRange(19, arena.size.x - 19));
            expect(s.y, inInclusiveRange(19, arena.size.y - 19));
            for (final obs in arena.obstacles) {
              expect(resolveCircleVsRect(s, 19, obs), isNull);
            }
            for (final zone in arena.boliZones) {
              expect(zone.contains(s), isFalse);
            }
          }
        });
      }

      test('$nombre: las zonas boli no quedan dentro de obstáculos', () {
        for (final zone in arena.boliZones) {
          for (final obs in arena.obstacles) {
            expect(obs.containsPoint(zone.center), isFalse);
          }
        }
      });
    }
  });
}
