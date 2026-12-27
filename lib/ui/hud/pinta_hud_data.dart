import '../../game/core/color_cycle.dart';
import '../../game/core/pinta_config.dart';
import '../../game/core/pinta_player_state.dart';
import '../../game/core/round_controller.dart';

enum HudRole { laLlevas, enBoli, aSalvo, escapa, congelado, eliminado }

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
    this.variant = PintaVariant.clasica,
    this.roundDuration = 75,
    this.spectatingName,
    this.team = TeamId.ninguno,
    this.hasBall = false,
    this.safeColor,
    this.colorPhase,
    this.colorPhaseRemaining = 0,
    this.defendersLeft = 0,
    this.hasShield = false,
    this.speedModifier = 1,
  });

  /// [local] es null cuando el humano ya no participa del torneo.
  factory PintaHudData.fromRound(
    RoundController round,
    PintaPlayerState? local, {
    String? spectatingName,
  }) {
    final cycle = round.mode.colorCycle;
    final HudRole role;
    if (local == null || local.isEliminated) {
      role = HudRole.eliminado;
    } else if (local.isFrozen) {
      role = HudRole.congelado;
    } else if (local.isIt) {
      role = HudRole.laLlevas;
    } else if (local.isInBoli) {
      role = HudRole.enBoli;
    } else if (local.isOnSafeColor) {
      role = HudRole.aSalvo;
    } else {
      role = HudRole.escapa;
    }
    return PintaHudData(
      role: role,
      health: local?.health ?? 0,
      timeRemaining: round.timeRemaining,
      countdownRemaining: round.countdownRemaining,
      alive: round.survivorCount,
      qualifyTarget: round.qualifyTarget,
      phase: round.phase,
      variant: round.mode.config.variant,
      roundDuration: round.mode.config.roundDurationSec,
      spectatingName: spectatingName,
      team: local?.team ?? TeamId.ninguno,
      hasBall: local?.hasBall ?? false,
      safeColor: cycle?.current,
      colorPhase: cycle?.phase,
      colorPhaseRemaining: cycle?.phaseRemaining ?? 0,
      defendersLeft: round.players
          .where(
            (p) =>
                p.team == TeamId.defensores && !p.isEliminated && !p.isFrozen,
          )
          .length,
      hasShield: local?.hasShield ?? false,
      speedModifier: (local?.speedEffectTimer ?? 0) > 0
          ? local!.speedModifier
          : 1,
    );
  }

  /// Segundos en que se muestra "¡YA!" al empezar la ronda.
  static const double goBannerSec = 0.8;

  final HudRole role;
  final double health;
  final double timeRemaining;
  final double countdownRemaining;
  final int alive;
  final int qualifyTarget;
  final RoundPhase phase;
  final PintaVariant variant;
  final double roundDuration;

  /// Nombre del jugador que sigue la cámara cuando el humano mira.
  final String? spectatingName;

  /// Pinta con balón: equipo del humano y si lleva el balón.
  final TeamId team;
  final bool hasBall;

  /// Pinta colores: color anunciado y en qué fase va. Null en otras
  /// variantes.
  final TileColor? safeColor;
  final ColorPhase? colorPhase;
  final double colorPhaseRemaining;

  /// Pinta con balón: defensores que siguen en juego.
  final int defendersLeft;

  /// Power-ups activos del humano.
  final bool hasShield;
  final double speedModifier;

  bool get localQualified =>
      phase == RoundPhase.finished && role != HudRole.eliminado;

  bool get showGoBanner =>
      phase == RoundPhase.playing &&
      timeRemaining > roundDuration - goBannerSec;
}
