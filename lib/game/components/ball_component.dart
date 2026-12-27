import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';
import '../core/pinta_player_state.dart';
import '../physics/circle_rect.dart';
import 'player_component.dart';

/// Pinta con balón: el balón que se pasan los atacantes.
///
/// Su lógica corre en [step], que llama el juego en un orden fijo (después
/// de mover a los jugadores y antes de avanzar la ronda).
class BallComponent extends PositionComponent {
  BallComponent({super.position})
    : super(size: Vector2.all(radius * 2), anchor: Anchor.center);

  static const double radius = 9;
  static const double passSpeed = 620;

  /// Desaceleración del balón suelto, en px/s².
  static const double friction = 520;

  /// Distancia entre centros para recoger o patear el balón.
  static const double pickupRadius = 28;

  /// Tiempo en que quien pasó no puede volver a recogerlo.
  static const double passerIgnoreSec = 0.25;
  static const double kickSpeed = 380;

  /// Altura máxima del jugador para alcanzar el balón.
  static const double maxReachHeight = 30;

  static final Paint _shadow = Paint()..color = const Color(0x40000000);
  static final Paint _white = Paint()..color = const Color(0xFFFFFFFF);
  static final Paint _patch = Paint()..color = const Color(0xFF263238);

  final Vector2 velocity = Vector2.zero();

  /// Quién lo lleva, o null si está suelto.
  PlayerComponent? carrier;
  PlayerComponent? _lastPasser;
  double _ignoreTimer = 0;
  double _spin = 0;

  bool get isLoose => carrier == null;

  void giveTo(PlayerComponent player) {
    carrier = player;
    velocity.setZero();
    _followCarrier();
  }

  /// Lanza el balón hacia [target]. False si nadie lo lleva.
  bool passTowards(Vector2 target) {
    final from = carrier;
    if (from == null) return false;
    final dir = target - from.position;
    if (dir.length2 < 1e-6) dir.setFrom(from.facing);
    dir.normalize();
    position = from.position + dir * (PlayerComponent.bodyRadius + radius + 2);
    velocity.setFrom(dir * passSpeed);
    carrier = null;
    _lastPasser = from;
    _ignoreTimer = passerIgnoreSec;
    return true;
  }

  /// Avanza el balón y deja [PintaPlayerState.hasBall] al día.
  void step(double dt, List<PlayerComponent> players, ArenaDefinition arena) {
    if (_ignoreTimer > 0) _ignoreTimer = max(0.0, _ignoreTimer - dt);

    final holder = carrier;
    if (holder != null &&
        (holder.state.isEliminated ||
            holder.state.isFrozen ||
            holder.state.team != TeamId.atacantes)) {
      carrier = null;
      velocity.setZero();
    }

    if (carrier != null) {
      _followCarrier();
    } else {
      _roll(dt, arena);
      tryCollect(players);
    }

    for (final p in players) {
      p.state.hasBall = identical(p, carrier);
    }
  }

  /// Un atacante que lo toca lo recoge; un defensor lo patea lejos.
  /// Devuelve quién lo recogió, o null.
  PlayerComponent? tryCollect(List<PlayerComponent> players) {
    if (carrier != null) return null;
    for (final p in players) {
      final s = p.state;
      if (s.isEliminated || s.isFrozen) continue;
      if (p.zHeight > maxReachHeight) continue;
      if (identical(p, _lastPasser) && _ignoreTimer > 0) continue;
      final diff = position - p.position;
      if (diff.length2 > pickupRadius * pickupRadius) continue;

      if (s.team == TeamId.atacantes) {
        giveTo(p);
        return p;
      }
      if (s.team == TeamId.defensores) {
        if (diff.length2 < 1e-6) diff.setFrom(p.facing);
        velocity.setFrom(diff.normalized() * kickSpeed);
      }
    }
    return null;
  }

  void _followCarrier() {
    final c = carrier!;
    position = c.position + c.facing * (PlayerComponent.bodyRadius + 2);
  }

  void _roll(double dt, ArenaDefinition arena) {
    final speed = velocity.length;
    if (speed < 1e-3) {
      velocity.setZero();
      return;
    }
    position += velocity * dt;
    _spin += speed * dt / radius;

    final slowed = max(0.0, speed - friction * dt);
    velocity.scale(slowed / speed);

    for (final obs in arena.obstacles) {
      final push = resolveCircleVsRect(position, radius, obs);
      if (push == null) continue;
      position += push;
      _bounce(push.normalized());
    }

    if (position.x < radius) {
      position.x = radius;
      velocity.x = velocity.x.abs();
    } else if (position.x > arena.size.x - radius) {
      position.x = arena.size.x - radius;
      velocity.x = -velocity.x.abs();
    }
    if (position.y < radius) {
      position.y = radius;
      velocity.y = velocity.y.abs();
    } else if (position.y > arena.size.y - radius) {
      position.y = arena.size.y - radius;
      velocity.y = -velocity.y.abs();
    }
  }

  /// Refleja la velocidad contra una superficie de normal [n].
  void _bounce(Vector2 n) {
    final along = velocity.dot(n);
    if (along < 0) velocity.sub(n * (2 * along));
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + const Offset(0, radius * 0.7),
        width: radius * 2,
        height: radius * 0.8,
      ),
      _shadow,
    );
    canvas.drawCircle(c, radius, _white);
    for (var i = 0; i < 3; i++) {
      final a = _spin + i * 2 * pi / 3;
      canvas.drawCircle(
        c + Offset(cos(a) * radius * 0.5, sin(a) * radius * 0.5),
        radius * 0.28,
        _patch,
      );
    }
  }
}

/// Elige hacia dónde pasar: al compañero más alineado con [aim] dentro de
/// un cono de [maxAngleDeg] y a menos de [maxDist]; si no hay, sigue la
/// dirección de [aim].
Vector2 aimPass(
  Vector2 from,
  Vector2 aim,
  Iterable<Vector2> teammates, {
  double maxAngleDeg = 35,
  double maxDist = 700,
}) {
  final candidates = teammates
      .where((t) => t.distanceToSquared(from) <= maxDist * maxDist)
      .where((t) => t.distanceToSquared(from) > 1e-6)
      .toList();

  if (aim.length2 < 1e-6) {
    // Sin dirección: al compañero más cercano, o hacia la derecha.
    if (candidates.isEmpty) return from + Vector2(300, 0);
    candidates.sort(
      (a, b) => a.distanceToSquared(from).compareTo(b.distanceToSquared(from)),
    );
    return candidates.first.clone();
  }

  final dir = aim.normalized();
  final minCos = cos(maxAngleDeg * pi / 180);
  Vector2? best;
  var bestCos = minCos;
  for (final t in candidates) {
    final c = (t - from).normalized().dot(dir);
    if (c >= bestCos) {
      bestCos = c;
      best = t;
    }
  }
  return best?.clone() ?? from + dir * 300;
}
