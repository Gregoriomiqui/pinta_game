import 'dart:math';

import 'color_cycle.dart';
import 'modes/balon_mode.dart';
import 'modes/colores_mode.dart';
import 'modes/congelada_mode.dart';
import 'modes/mitosis_mode.dart';
import 'pinta_config.dart';
import 'pinta_player_state.dart';
import 'power_ups.dart';

/// Reglas de una variante de la pinta. Esta clase implementa la pinta
/// clásica; cada variante distinta la extiende y cambia lo que necesita.
class PintaModeController {
  const PintaModeController(this.config);

  /// Las reglas que corresponden a la variante de [config].
  factory PintaModeController.forVariant(PintaVariantConfig config) =>
      switch (config.variant) {
        PintaVariant.mitosis => MitosisMode(config),
        PintaVariant.congelada => CongeladaMode(config),
        PintaVariant.colores => ColoresMode(config),
        PintaVariant.balonEquipos => BalonMode(config),
        _ => PintaModeController(config),
      };

  final PintaVariantConfig config;

  /// Informa que [a] y [b] se están tocando. Devuelve true si cambió algo.
  bool handleContact(PintaPlayerState a, PintaPlayerState b) {
    if (identical(a, b)) return false;
    if (canTag(a) && b.canBeTagged) return tag(tagger: a, target: b);
    if (canTag(b) && a.canBeTagged) return tag(tagger: b, target: a);
    return false;
  }

  /// Una pinta válida: si el tocado tiene escudo lo gasta y no pasa nada
  /// más; si no, se aplican las reglas de la variante ([applyTag]).
  bool tag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    if (absorbWithShield(target)) return false;
    return applyTag(tagger: tagger, target: target);
  }

  bool canTag(PintaPlayerState p) => p.isIt && !p.isEliminated;

  /// Clásica: la pinta pasa al tocado y quien pintó queda inmune.
  bool applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isIt = true;
    tagger.isIt = false;
    tagger.immunityTimer = config.immunityAfterTagSec;
    return true;
  }

  bool tryEnterBoli(PintaPlayerState p) {
    if (p.isEliminated ||
        p.isIt ||
        p.isFrozen ||
        p.isInBoli ||
        p.boliCooldown > 0) {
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

    tickPowerUps(p, dt);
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
        clearPowerUps(p);
      }
    }
  }

  /// Cuántos la llevan al empezar la ronda.
  int taggerCount(int alivePlayers) => taggerCountFor(alivePlayers);

  /// Prepara la ronda: sortea los perseguidores.
  void setup(List<PintaPlayerState> players, Random rng) =>
      assignInitialTaggers(players, rng);

  /// Se llama en cada paso de juego para mantener las reglas en pie.
  void maintain(List<PintaPlayerState> players, Random rng) =>
      ensureTagger(players, rng);

  /// True si [p] clasificaría si la ronda terminara ahora.
  bool isSurvivor(PintaPlayerState p) => !p.isEliminated;

  /// True si la ronda ya está decidida y debe terminar.
  bool shouldEnd(List<PintaPlayerState> players, int qualifyTarget) =>
      players.where(isSurvivor).length <= qualifyTarget;

  /// Se llama una vez por paso de juego, antes de actualizar jugadores.
  void updateRound(double dt, List<PintaPlayerState> players) {}

  /// Se llama al acabarse el reloj, antes de eliminar a nadie.
  void onTimeUp(List<PintaPlayerState> players) {}

  /// Pinta colores: el anunciador. Null en las demás variantes.
  ColorCycle? get colorCycle => null;

  /// Al acabarse el reloj, los de menor rango caen primero.
  int timeUpRank(PintaPlayerState p) => p.isIt ? 0 : 1;

  /// Orden de eliminación por corte de reloj: rango, luego menor vida y,
  /// si empatan, al azar.
  List<PintaPlayerState> timeUpEliminationOrder(
    List<PintaPlayerState> alive,
    Random rng,
  ) {
    final tieBreak = {for (final p in alive) p: rng.nextDouble()};
    return List.of(alive)..sort((x, y) {
      final byRank = timeUpRank(x).compareTo(timeUpRank(y));
      if (byRank != 0) return byRank;
      final byHealth = x.health.compareTo(y.health);
      if (byHealth != 0) return byHealth;
      return tieBreak[x]!.compareTo(tieBreak[y]!);
    });
  }

  List<PintaPlayerState> assignInitialTaggers(
    List<PintaPlayerState> players,
    Random rng,
  ) {
    final alive = players.where((p) => !p.isEliminated).toList()..shuffle(rng);
    if (alive.isEmpty) return const [];
    final chosen = alive.take(taggerCount(alive.length)).toList();
    for (final p in chosen) {
      p.isIt = true;
    }
    return chosen;
  }

  PintaPlayerState? ensureTagger(List<PintaPlayerState> players, Random rng) {
    final alive = players.where((p) => !p.isEliminated).toList();
    if (alive.isEmpty || alive.any((p) => p.isIt)) return null;
    final candidates = alive.where((p) => !p.isFrozen).toList();
    if (candidates.isEmpty) return null;
    final chosen = candidates[rng.nextInt(candidates.length)];
    chosen.isIt = true;
    chosen.isInBoli = false;
    chosen.boliRemaining = 0;
    return chosen;
  }
}
