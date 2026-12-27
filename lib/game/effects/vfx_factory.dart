import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';

/// Efectos de partículas. Cada uno se quita solo al terminar.
class VfxFactory {
  VfxFactory({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;

  static const double tagLifespan = 0.45;
  static const double passLifespan = 0.3;
  static const double pickupLifespan = 0.6;

  /// Estallido al pintar: chispas del color de quien la lleva.
  ParticleSystemComponent tagBurst(Vector2 at, Color color) => _burst(
    at,
    count: 18,
    lifespan: tagLifespan,
    speed: 260,
    radius: 4,
    color: color,
    gravity: 300,
  );

  /// Estela corta al pasar el balón.
  ParticleSystemComponent passBurst(Vector2 at, Vector2 direction) {
    final dir = direction.length2 > 1e-6
        ? direction.normalized()
        : Vector2(1, 0);
    return ParticleSystemComponent(
      position: at.clone(),
      priority: at.y.toInt() + 2,
      particle: Particle.generate(
        count: 8,
        lifespan: passLifespan,
        generator: (_) {
          final spread = (_rng.nextDouble() - 0.5) * 0.8;
          final v = Vector2(
            -dir.x * cos(spread) + dir.y * sin(spread),
            -dir.y * cos(spread) - dir.x * sin(spread),
          )..scale(120 + _rng.nextDouble() * 80);
          return AcceleratedParticle(
            speed: v,
            child: CircleParticle(
              radius: 3,
              paint: Paint()..color = const Color(0xCCFFFFFF),
            ),
          );
        },
      ),
    );
  }

  /// Destello al recoger un power-up: sube como chispitas.
  ParticleSystemComponent pickupSparkle(Vector2 at, Color color) => _burst(
    at,
    count: 14,
    lifespan: pickupLifespan,
    speed: 120,
    radius: 3,
    color: color,
    gravity: -160,
  );

  ParticleSystemComponent _burst(
    Vector2 at, {
    required int count,
    required double lifespan,
    required double speed,
    required double radius,
    required Color color,
    required double gravity,
  }) {
    return ParticleSystemComponent(
      position: at.clone(),
      priority: at.y.toInt() + 2,
      particle: Particle.generate(
        count: count,
        lifespan: lifespan,
        generator: (_) {
          final a = _rng.nextDouble() * 2 * pi;
          final s = speed * (0.4 + _rng.nextDouble() * 0.6);
          return AcceleratedParticle(
            acceleration: Vector2(0, gravity),
            speed: Vector2(cos(a), sin(a))..scale(s),
            child: CircleParticle(
              radius: radius * (0.6 + _rng.nextDouble() * 0.6),
              paint: Paint()..color = color,
            ),
          );
        },
      ),
    );
  }
}
