import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../core/power_ups.dart';
import '../systems/collectible_spawner.dart';

Color powerUpColor(PowerUpType t) => switch (t) {
  PowerUpType.speedBoost => const Color(0xFFFFB300),
  PowerUpType.shield => const Color(0xFF29B6F6),
  PowerUpType.slowTrap => const Color(0xFF6D4C41),
};

/// Dibuja un power-up en el suelo: flota y gira despacio.
class CollectibleComponent extends PositionComponent {
  CollectibleComponent(this.spot)
    : super(
        position: spot.position,
        size: Vector2.all(radius * 2),
        anchor: Anchor.center,
        priority: spot.position.y.toInt(),
      );

  static const double radius = 14;

  /// Distancia entre centros para recogerlo.
  static const double pickupRadius = 32;

  final CollectibleSpot spot;
  PowerUpType get type => spot.type;

  double _clock = 0;

  static final Paint _shadow = Paint()..color = const Color(0x40000000);
  static final Paint _white = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  static final Paint _glyph = Paint()..color = const Color(0xFFFFFFFF);

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final bob = sin(_clock * 4) * 3;
    canvas.drawOval(
      Rect.fromCenter(
        center: c + const Offset(0, radius),
        width: radius * 1.6,
        height: radius * 0.6,
      ),
      _shadow,
    );
    final body = c + Offset(0, bob - 4);
    canvas.drawCircle(body, radius, Paint()..color = powerUpColor(type));
    canvas.drawCircle(body, radius, _white);

    switch (type) {
      case PowerUpType.speedBoost:
        // Rayo.
        final path = Path()
          ..moveTo(body.dx + 2, body.dy - 9)
          ..lineTo(body.dx - 5, body.dy + 1)
          ..lineTo(body.dx, body.dy + 1)
          ..lineTo(body.dx - 2, body.dy + 9)
          ..lineTo(body.dx + 5, body.dy - 1)
          ..lineTo(body.dx, body.dy - 1)
          ..close();
        canvas.drawPath(path, _glyph);
      case PowerUpType.shield:
        canvas.drawCircle(body, radius * 0.5, _white);
      case PowerUpType.slowTrap:
        // Charco: tres gotas.
        for (var i = 0; i < 3; i++) {
          final a = _clock + i * 2 * pi / 3;
          canvas.drawCircle(body + Offset(cos(a) * 5, sin(a) * 5), 2.5, _glyph);
        }
    }
  }
}
