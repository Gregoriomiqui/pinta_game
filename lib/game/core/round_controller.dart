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
    if (aliveCount <= qualifyTarget) {
      phase = RoundPhase.finished;
    } else {
      mode.assignInitialTaggers(players, _rng);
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

    for (final p in players) {
      final wasAlive = !p.isEliminated;
      mode.updatePlayer(p, step);
      if (wasAlive && p.isEliminated) {
        _eliminationOrder.add(p.id);
        if (aliveCount <= qualifyTarget) {
          phase = RoundPhase.finished;
          return;
        }
      }
    }

    mode.ensureTagger(players, _rng);

    timeRemaining -= step;
    if (timeRemaining <= 0) {
      timeRemaining = 0;
      _applyTimeUp();
      phase = RoundPhase.finished;
    }
  }

  bool reportContact(PintaPlayerState a, PintaPlayerState b) =>
      phase == RoundPhase.playing && mode.handleContact(a, b);

  bool requestBoli(PintaPlayerState p) =>
      phase == RoundPhase.playing && mode.tryEnterBoli(p);

  /// Corte por reloj: caen primero quienes la llevan, luego los de menor
  /// vida, hasta que los vivos igualan el cupo.
  void _applyTimeUp() {
    final alive = players.where((p) => !p.isEliminated).toList()
      ..sort((x, y) {
        if (x.isIt != y.isIt) return x.isIt ? -1 : 1;
        final byHealth = x.health.compareTo(y.health);
        if (byHealth != 0) return byHealth;
        return players.indexOf(x).compareTo(players.indexOf(y));
      });
    final toEliminate = alive.length - qualifyTarget;
    for (var i = 0; i < toEliminate; i++) {
      alive[i]
        ..isIt = false
        ..isEliminated = true;
      _eliminationOrder.add(alive[i].id);
    }
  }
}
