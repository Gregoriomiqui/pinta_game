import '../arena/arena_definition.dart';
import '../arena/color_tile_grid.dart';
import '../components/player_component.dart';
import '../core/color_cycle.dart';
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

/// Un contacto que cambió algo: una pinta o (en congelada) un rescate.
class ContactEvent {
  const ContactEvent(this.actor, this.target, {required this.isTag});

  /// Quien pintó o rescató.
  final PlayerComponent actor;
  final PlayerComponent target;

  /// True si fue una pinta; false si fue un rescate.
  final bool isTag;
}

/// Informa a la ronda los pares de jugadores que se tocan. Cada jugador
/// participa como máximo en un contacto por frame.
List<ContactEvent> detectTags(
  List<PlayerComponent> players,
  RoundController round,
) {
  const reach = PlayerComponent.bodyRadius * 2;
  final events = <ContactEvent>[];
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

      final aWasIt = a.state.isIt;
      final bWasIt = b.state.isIt;
      final aWasFrozen = a.state.isFrozen;
      if (!round.reportContact(a.state, b.state)) continue;

      used
        ..add(a)
        ..add(b);
      if (aWasIt != bWasIt) {
        events.add(
          aWasIt
              ? ContactEvent(a, b, isTag: true)
              : ContactEvent(b, a, isTag: true),
        );
      } else {
        // Nadie la llevaba: un rescate. Actúa el que no estaba congelado.
        events.add(
          aWasFrozen
              ? ContactEvent(b, a, isTag: false)
              : ContactEvent(a, b, isTag: false),
        );
      }
    }
  }
  return events;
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

/// Pinta colores: marca a quien está parado sobre el color que protege.
/// Sin anunciador nadie está a salvo por color.
void updateSafeColors(
  List<PlayerComponent> players,
  ColorTileGrid? grid,
  ColorCycle? cycle,
) {
  for (final p in players) {
    p.state.isOnSafeColor =
        grid != null &&
        cycle != null &&
        !p.state.isEliminated &&
        cycle.protects(grid.colorAt(p.position));
  }
}
