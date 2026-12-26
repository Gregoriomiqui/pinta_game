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
