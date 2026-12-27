import 'dart:math';

import 'package:flame/components.dart';

import '../core/pinta_config.dart';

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

  /// La arena de cada variante.
  factory ArenaDefinition.forVariant(PintaVariant variant) => switch (variant) {
    PintaVariant.mitosis => ArenaDefinition.laberinto(),
    PintaVariant.parkour => ArenaDefinition.circuito(),
    PintaVariant.congelada => ArenaDefinition.patio(),
    PintaVariant.colores => ArenaDefinition.patioDeColores(),
    PintaVariant.balonEquipos => ArenaDefinition.cancha(),
    _ => ArenaDefinition.plaza(),
  };

  /// Patio de baldosas de colores: casi despejado, para correr de un color
  /// a otro. Sin boli: el refugio son los colores.
  factory ArenaDefinition.patioDeColores() {
    return ArenaDefinition(
      name: 'Patio de colores',
      size: Vector2(1600, 1000),
      obstacles: [
        RectObstacle(Vector2(800, 500), Vector2(30, 30)),
        RectObstacle(Vector2(560, 500), Vector2(14, 60), isJumpable: true),
        RectObstacle(Vector2(1040, 500), Vector2(14, 60), isJumpable: true),
      ],
      boliZones: const [],
    );
  }

  /// Cancha para pinta con balón: dos pilares que cortan los pases por el
  /// centro, vallas saltables y un boli en cada esquina.
  factory ArenaDefinition.cancha() {
    return ArenaDefinition(
      name: 'Cancha',
      size: Vector2(1600, 1000),
      obstacles: [
        RectObstacle(Vector2(600, 500), Vector2(25, 60)),
        RectObstacle(Vector2(1000, 500), Vector2(25, 60)),
        RectObstacle(Vector2(800, 330), Vector2(100, 14), isJumpable: true),
        RectObstacle(Vector2(800, 670), Vector2(100, 14), isJumpable: true),
        RectObstacle(Vector2(200, 500), Vector2(14, 100), isJumpable: true),
        RectObstacle(Vector2(1400, 500), Vector2(14, 100), isJumpable: true),
      ],
      boliZones: [
        BoliZone(Vector2(100, 150), 50),
        BoliZone(Vector2(1500, 850), 50),
      ],
    );
  }

  /// Laberinto: muros sólidos que arman pasillos y muros bajos saltables
  /// que sirven de atajo.
  factory ArenaDefinition.laberinto() {
    return ArenaDefinition(
      name: 'Laberinto',
      size: Vector2(1600, 1000),
      obstacles: [
        // Cruz central.
        RectObstacle(Vector2(800, 500), Vector2(40, 120)),
        RectObstacle(Vector2(550, 500), Vector2(80, 20)),
        RectObstacle(Vector2(1050, 500), Vector2(80, 20)),
        // Atajos saltables arriba y abajo del centro.
        RectObstacle(Vector2(800, 300), Vector2(90, 15), isJumpable: true),
        RectObstacle(Vector2(800, 700), Vector2(90, 15), isJumpable: true),
        // Muros exteriores.
        RectObstacle(Vector2(300, 200), Vector2(20, 110)),
        RectObstacle(Vector2(1300, 200), Vector2(20, 110)),
        RectObstacle(Vector2(300, 800), Vector2(20, 110)),
        RectObstacle(Vector2(1300, 800), Vector2(20, 110)),
        RectObstacle(Vector2(550, 100), Vector2(110, 20)),
        RectObstacle(Vector2(1050, 900), Vector2(110, 20)),
      ],
      boliZones: [
        BoliZone(Vector2(120, 500), 60),
        BoliZone(Vector2(1480, 500), 60),
      ],
    );
  }

  /// Circuito compacto: muchas vallas bajas para saltar y un pilar al
  /// centro. Pensado para rondas cortas.
  factory ArenaDefinition.circuito() {
    return ArenaDefinition(
      name: 'Circuito',
      size: Vector2(1200, 800),
      obstacles: [
        RectObstacle(Vector2(600, 400), Vector2(50, 50)),
        RectObstacle(Vector2(450, 400), Vector2(12, 50), isJumpable: true),
        RectObstacle(Vector2(750, 400), Vector2(12, 50), isJumpable: true),
        RectObstacle(Vector2(300, 110), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(600, 110), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(900, 110), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(300, 690), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(600, 690), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(900, 690), Vector2(50, 12), isJumpable: true),
        RectObstacle(Vector2(150, 400), Vector2(12, 60), isJumpable: true),
        RectObstacle(Vector2(1050, 400), Vector2(12, 60), isJumpable: true),
      ],
      boliZones: [
        BoliZone(Vector2(80, 80), 50),
        BoliZone(Vector2(1120, 720), 50),
      ],
    );
  }

  /// Patio abierto: una pileta al centro y bancas saltables, para que se
  /// vea quién está congelado y se pueda ir a rescatarlo.
  factory ArenaDefinition.patio() {
    return ArenaDefinition(
      name: 'Patio',
      size: Vector2(1600, 1000),
      obstacles: [
        RectObstacle(Vector2(800, 500), Vector2(40, 40)),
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
