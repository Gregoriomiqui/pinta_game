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
