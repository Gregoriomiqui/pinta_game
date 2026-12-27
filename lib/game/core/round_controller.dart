import 'dart:math';

import 'pinta_mode_controller.dart';
import 'pinta_player_state.dart';

enum RoundPhase { countdown, playing, finished }

class RoundResult {
  const RoundResult({required this.qualifiedIds, required this.eliminatedIds});

  final List<String> qualifiedIds;

  /// En orden de eliminación: el primero cayó primero.
  final List<String> eliminatedIds;
}

class RoundController {
  RoundController({
    required this.mode,
    required this.players,
    required this.qualifyTarget,
    Random? rng,
  }) : assert(qualifyTarget >= 1),
       _rng = rng ?? Random(),
       countdownRemaining = mode.config.countdownSec,
       timeRemaining = mode.config.roundDurationSec {
    if (survivorCount <= qualifyTarget) {
      _finish();
    } else {
      mode.setup(players, _rng);
    }
  }

  static const double maxStepSec = 0.1;

  final PintaModeController mode;
  final List<PintaPlayerState> players;
  final int qualifyTarget;
  final Random _rng;
  final List<String> _eliminationOrder = [];

  RoundPhase phase = RoundPhase.countdown;
  double countdownRemaining;
  double timeRemaining;

  int get aliveCount => players.where((p) => !p.isEliminated).length;

  /// Cuántos clasificarían si la ronda terminara ahora.
  int get survivorCount => players.where(mode.isSurvivor).length;

  List<String> get eliminationOrder => List.unmodifiable(_eliminationOrder);

  RoundResult? get result {
    if (phase != RoundPhase.finished) return null;
    return RoundResult(
      qualifiedIds: [
        for (final p in players)
          if (!p.isEliminated) p.id,
      ],
      eliminatedIds: eliminationOrder,
    );
  }

  void update(double dt) {
    if (phase == RoundPhase.finished) return;
    final step = dt.clamp(0.0, maxStepSec).toDouble();

    if (phase == RoundPhase.countdown) {
      countdownRemaining -= step;
      if (countdownRemaining <= 0) {
        countdownRemaining = 0;
        phase = RoundPhase.playing;
      }
      return;
    }

    mode.updateRound(step, players);

    for (final p in players) {
      final wasAlive = !p.isEliminated;
      mode.updatePlayer(p, step);
      if (wasAlive && p.isEliminated) {
        _eliminationOrder.add(p.id);
        if (_endIfDecided()) return;
      }
    }

    mode.maintain(players, _rng);

    timeRemaining -= step;
    if (timeRemaining <= 0) {
      timeRemaining = 0;
      mode.onTimeUp(players);
      _applyTimeUp();
      _finish();
    }
  }

  /// Informa un contacto. Si cambia algo y con eso se llega al cupo, la
  /// ronda termina en el acto y los contactos siguientes se ignoran.
  bool reportContact(PintaPlayerState a, PintaPlayerState b) {
    if (phase != RoundPhase.playing) return false;
    final changed = mode.handleContact(a, b);
    if (changed) _endIfDecided();
    return changed;
  }

  bool requestBoli(PintaPlayerState p) =>
      phase == RoundPhase.playing && mode.tryEnterBoli(p);

  bool _endIfDecided() {
    if (!mode.shouldEnd(players, qualifyTarget)) return false;
    _finish();
    return true;
  }

  /// Cierra la ronda: quien no sobrevivió según la variante queda eliminado.
  void _finish() {
    for (final p in players) {
      if (!p.isEliminated && !mode.isSurvivor(p)) {
        p
          ..isIt = false
          ..isEliminated = true;
        _eliminationOrder.add(p.id);
      }
    }
    phase = RoundPhase.finished;
  }

  /// Corte por reloj: cae gente en el orden que define la variante hasta
  /// que los vivos igualan el cupo.
  void _applyTimeUp() {
    final alive = players.where((p) => !p.isEliminated).toList();
    final order = mode.timeUpEliminationOrder(alive, _rng);
    final toEliminate = alive.length - qualifyTarget;
    for (var i = 0; i < toEliminate; i++) {
      order[i]
        ..isIt = false
        ..isEliminated = true;
      _eliminationOrder.add(order[i].id);
    }
  }
}
