import '../../game/core/pinta_player_state.dart';
import '../../game/core/round_controller.dart';

enum HudRole { laLlevas, enBoli, escapa, eliminado }

/// Snapshot inmutable de lo que el HUD necesita dibujar.
class PintaHudData {
  const PintaHudData({
    this.role = HudRole.escapa,
    this.health = 100,
    this.timeRemaining = 0,
    this.countdownRemaining = 0,
    this.alive = 0,
    this.qualifyTarget = 0,
    this.phase = RoundPhase.countdown,
  });

  factory PintaHudData.fromRound(
    RoundController round,
    PintaPlayerState local,
  ) {
    final HudRole role;
    if (local.isEliminated) {
      role = HudRole.eliminado;
    } else if (local.isIt) {
      role = HudRole.laLlevas;
    } else if (local.isInBoli) {
      role = HudRole.enBoli;
    } else {
      role = HudRole.escapa;
    }
    return PintaHudData(
      role: role,
      health: local.health,
      timeRemaining: round.timeRemaining,
      countdownRemaining: round.countdownRemaining,
      alive: round.aliveCount,
      qualifyTarget: round.qualifyTarget,
      phase: round.phase,
    );
  }

  final HudRole role;
  final double health;
  final double timeRemaining;
  final double countdownRemaining;
  final int alive;
  final int qualifyTarget;
  final RoundPhase phase;

  bool get localQualified =>
      phase == RoundPhase.finished && role != HudRole.eliminado;
}
