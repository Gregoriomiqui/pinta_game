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
