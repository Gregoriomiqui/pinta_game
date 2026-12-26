import 'dart:math';

import 'pinta_config.dart';
import 'pinta_player_state.dart';

class PintaModeController {
  const PintaModeController(this.config);

  final PintaVariantConfig config;

  /// Informa que [a] y [b] se están tocando. Devuelve true si hubo traspaso.
  bool handleContact(PintaPlayerState a, PintaPlayerState b) {
    if (identical(a, b)) return false;
    if (_canTag(a) && b.canBeTagged) return _applyTag(tagger: a, target: b);
    if (_canTag(b) && a.canBeTagged) return _applyTag(tagger: b, target: a);
    return false;
  }

  bool _canTag(PintaPlayerState p) => p.isIt && !p.isEliminated;

  bool _applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isIt = true;
    if (config.variant != PintaVariant.mitosis) {
      tagger.isIt = false;
      tagger.immunityTimer = config.immunityAfterTagSec;
    }
    return true;
  }

  bool tryEnterBoli(PintaPlayerState p) {
    if (p.isEliminated || p.isIt || p.isInBoli || p.boliCooldown > 0) {
      return false;
    }
    p.isInBoli = true;
    p.boliRemaining = config.boliMaxDurationSec;
    return true;
  }

  void leaveBoli(PintaPlayerState p) {
    if (!p.isInBoli) return;
    p.isInBoli = false;
    p.boliRemaining = 0;
    p.boliCooldown = config.boliCooldownSec;
  }

  void updatePlayer(PintaPlayerState p, double dt) {
    if (p.isEliminated) return;

    if (p.immunityTimer > 0) {
      p.immunityTimer = max(0.0, p.immunityTimer - dt);
    }
    if (p.boliCooldown > 0) {
      p.boliCooldown = max(0.0, p.boliCooldown - dt);
    }

    if (p.isInBoli) {
      p.boliRemaining -= dt;
      if (p.boliRemaining <= 0) leaveBoli(p);
    }

    if (p.isIt && config.drainHealthWhileIt) {
      p.health -= config.healthDrainPerSec * dt;
      if (p.health <= 0) {
        p.health = 0;
        p.isIt = false;
        p.isEliminated = true;
      }
    }
  }

  List<PintaPlayerState> assignInitialTaggers(
    List<PintaPlayerState> players,
    Random rng,
  ) {
    final alive = players.where((p) => !p.isEliminated).toList()..shuffle(rng);
    if (alive.isEmpty) return const [];
    final chosen = alive.take(taggerCountFor(alive.length)).toList();
    for (final p in chosen) {
      p.isIt = true;
    }
    return chosen;
  }

  PintaPlayerState? ensureTagger(List<PintaPlayerState> players, Random rng) {
    final alive = players.where((p) => !p.isEliminated).toList();
    if (alive.isEmpty || alive.any((p) => p.isIt)) return null;
    final chosen = alive[rng.nextInt(alive.length)];
    chosen.isIt = true;
    chosen.isInBoli = false;
    chosen.boliRemaining = 0;
    return chosen;
  }
}
