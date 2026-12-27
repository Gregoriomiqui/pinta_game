import 'dart:math';

import '../pinta_mode_controller.dart';
import '../pinta_player_state.dart';

/// Pinta con balón por equipos: los atacantes se pasan un balón y solo
/// quien lo lleva puede pintar. El defensor pintado queda fuera (no se
/// mueve) hasta el final de la ronda.
///
/// Clasifica el equipo ganador completo: los atacantes si dejan fuera a
/// todos los defensores, los defensores si alguno aguanta hasta el reloj.
///
/// Quién lleva el balón lo decide el juego ([PintaPlayerState.hasBall]);
/// esta clase marca como "la lleva" ([PintaPlayerState.isIt]) al atacante
/// que lo tiene, para que el resto del juego lo trate como perseguidor.
class BalonMode extends PintaModeController {
  BalonMode(super.config);

  TeamId? _winner;

  /// Equipo ganador, o null mientras se juega.
  TeamId? get winner => _winner;

  @override
  void setup(List<PintaPlayerState> players, Random rng) {
    final alive = players.where((p) => !p.isEliminated).toList()..shuffle(rng);
    final attackers = alive.length ~/ 2;
    for (var i = 0; i < alive.length; i++) {
      alive[i]
        ..team = i < attackers ? TeamId.atacantes : TeamId.defensores
        ..isIt = false
        ..hasBall = false;
    }
    if (attackers > 0) alive[rng.nextInt(attackers)].hasBall = true;
    maintain(players, rng);
  }

  @override
  bool canTag(PintaPlayerState p) =>
      p.hasBall && p.team == TeamId.atacantes && !p.isEliminated && !p.isFrozen;

  bool _isTarget(PintaPlayerState p) =>
      p.team == TeamId.defensores && p.canBeTagged;

  @override
  bool handleContact(PintaPlayerState a, PintaPlayerState b) {
    if (identical(a, b)) return false;
    if (canTag(a) && _isTarget(b)) return applyTag(tagger: a, target: b);
    if (canTag(b) && _isTarget(a)) return applyTag(tagger: b, target: a);
    return false;
  }

  @override
  bool applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isFrozen = true;
    target.isInBoli = false;
    target.boliRemaining = 0;
    return true;
  }

  /// "La lleva" quien tiene el balón y es atacante.
  @override
  void maintain(List<PintaPlayerState> players, Random rng) {
    for (final p in players) {
      p.isIt = canTag(p);
    }
  }

  @override
  bool shouldEnd(List<PintaPlayerState> players, int qualifyTarget) {
    final defenders = players.where(
      (p) => p.team == TeamId.defensores && !p.isEliminated,
    );
    if (defenders.isNotEmpty && defenders.every((p) => p.isFrozen)) {
      _winner = TeamId.atacantes;
      return true;
    }
    return super.shouldEnd(players, qualifyTarget);
  }

  @override
  void onTimeUp(List<PintaPlayerState> players) {
    _winner ??= TeamId.defensores;
  }

  @override
  bool isSurvivor(PintaPlayerState p) {
    final winner = _winner;
    if (winner != null) return !p.isEliminated && p.team == winner;
    return !p.isEliminated && !p.isFrozen;
  }

  /// Al acabarse el reloj caen primero los que no son del equipo ganador.
  @override
  int timeUpRank(PintaPlayerState p) => p.team == _winner ? 1 : 0;
}
