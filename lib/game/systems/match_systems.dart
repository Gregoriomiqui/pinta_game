import '../arena/arena_definition.dart';
import '../components/player_component.dart';
import '../core/round_controller.dart';
import '../physics/circle_rect.dart';

/// Altura mínima para pasar por encima de un obstáculo saltable.
const double jumpClearance = 24;

/// Diferencia de altura máxima para que dos jugadores se toquen.
const double maxTagHeightGap = 30;

/// Saca al jugador de los obstáculos y lo mantiene dentro de la arena.
void resolveArenaCollisions(PlayerComponent p, ArenaDefinition arena) {
  if (p.state.isEliminated) return;
  const radius = PlayerComponent.bodyRadius;

  for (final obs in arena.obstacles) {
    if (obs.isJumpable && p.zHeight >= jumpClearance) continue;
    final push = resolveCircleVsRect(p.position, radius, obs);
    if (push != null) p.position += push;
  }

  p.position = clampCircleToArena(p.position, radius, arena.size);
}

/// Informa a la ronda los pares de jugadores que se tocan. Cada jugador
/// participa como máximo en un traspaso por frame.
List<(PlayerComponent, PlayerComponent)> detectTags(
  List<PlayerComponent> players,
  RoundController round,
) {
  const reach = PlayerComponent.bodyRadius * 2;
  final tags = <(PlayerComponent, PlayerComponent)>[];
  final used = <PlayerComponent>{};

  for (var i = 0; i < players.length; i++) {
    final a = players[i];
    if (a.state.isEliminated) continue;

    for (var j = i + 1; j < players.length; j++) {
      final b = players[j];
      if (b.state.isEliminated) continue;
      if (used.contains(a) || used.contains(b)) continue;
      if ((a.zHeight - b.zHeight).abs() > maxTagHeightGap) continue;
      if (a.position.distanceToSquared(b.position) > reach * reach) continue;

      if (round.reportContact(a.state, b.state)) {
        tags.add((a, b));
        used
          ..add(a)
          ..add(b);
      }
    }
  }
  return tags;
}

/// Activa el boli al entrar a una zona y lo termina al salir.
void updateBoli(
  List<PlayerComponent> players,
  ArenaDefinition arena,
  RoundController round,
) {
  for (final p in players) {
    if (p.state.isEliminated) continue;
    final inside = arena.boliZones.any((z) => z.contains(p.position));
    if (inside && !p.state.isInBoli) {
      round.requestBoli(p.state);
    } else if (!inside && p.state.isInBoli) {
      round.mode.leaveBoli(p.state);
    }
  }
}
