import 'package:flame/components.dart';

import '../components/player_component.dart';
import 'match_systems.dart';

/// Distancia mínima entre centros. Es menor que el alcance de una pinta
/// (2 × radio) para que separar a dos jugadores nunca impida tocarse.
const double minSeparation = PlayerComponent.bodyRadius * 1.6;

/// Fracción de la superposición que se corrige por frame (suave).
const double separationStiffness = 0.5;

/// Separa con suavidad a los jugadores que se superponen. Un congelado no
/// se mueve: el otro se lleva todo el empujón.
void separatePlayers(List<PlayerComponent> players) {
  for (var i = 0; i < players.length; i++) {
    final a = players[i];
    if (a.state.isEliminated) continue;
    for (var j = i + 1; j < players.length; j++) {
      final b = players[j];
      if (b.state.isEliminated) continue;
      if ((a.zHeight - b.zHeight).abs() > maxTagHeightGap) continue;

      final diff = b.position - a.position;
      final dist = diff.length;
      if (dist >= minSeparation) continue;

      final dir = dist > 1e-6 ? diff / dist : Vector2(1, 0);
      final push = (minSeparation - dist) * separationStiffness;
      final aMoves = !a.state.isFrozen;
      final bMoves = !b.state.isFrozen;
      if (aMoves && bMoves) {
        a.position -= dir * (push / 2);
        b.position += dir * (push / 2);
      } else if (aMoves) {
        a.position -= dir * push;
      } else if (bMoves) {
        b.position += dir * push;
      }
    }
  }
}

/// Un dive que choca a otro jugador lo empuja hacia atrás. Cada dive
/// empuja como máximo a un jugador. Devuelve los empujados.
List<PlayerComponent> applyDiveKnockback(List<PlayerComponent> players) {
  const reach = PlayerComponent.bodyRadius * 2 + 4;
  final hit = <PlayerComponent>[];
  for (final diver in players) {
    if (!diver.canKnockBack) continue;
    for (final other in players) {
      if (identical(other, diver)) continue;
      final s = other.state;
      if (s.isEliminated || s.isFrozen || other.isKnockedBack) continue;
      if ((diver.zHeight - other.zHeight).abs() > maxTagHeightGap) continue;
      final diff = other.position - diver.position;
      if (diff.length2 > reach * reach) continue;

      other.applyKnockback(
        diff.length2 > 1e-6 ? diff.normalized() : diver.facing.clone(),
      );
      diver.markDiveHit();
      hit.add(other);
      break;
    }
  }
  return hit;
}
