import 'dart:math';

import 'pinta_config.dart';
import 'round_controller.dart';

/// Estadísticas de un jugador, por ronda o acumuladas en el torneo.
class PlayerStats {
  int tagsGiven = 0;
  double secondsAsIt = 0;
}

/// Torneo eliminatorio: lleva quién sigue vivo, el cupo de cada ronda, el
/// orden de eliminación y las estadísticas acumuladas.
class TournamentController {
  TournamentController({
    required List<String> playerIds,
    this.stages = const [8, 4, 1],
    this.variantPool = const [PintaVariant.clasica],
    Random? rng,
  }) : playerIds = List.unmodifiable(playerIds),
       _alive = List.of(playerIds),
       _rng = rng ?? Random() {
    if (playerIds.isEmpty) throw ArgumentError('El torneo necesita jugadores');
    if (playerIds.toSet().length != playerIds.length) {
      throw ArgumentError('Hay ids de jugador repetidos');
    }
    if (stages.isEmpty) throw ArgumentError('El torneo necesita rondas');
    if (variantPool.isEmpty) throw ArgumentError('No hay variantes jugables');
  }

  final List<String> playerIds;

  /// Cupo de clasificados de cada ronda, en orden.
  final List<int> stages;
  final List<PintaVariant> variantPool;
  final Random _rng;

  final List<String> _alive;
  final List<List<String>> _eliminatedByRound = [];
  final Map<String, PlayerStats> _stats = {};
  PintaVariant? _lastVariant;

  int get roundIndex => _eliminatedByRound.length;
  int get roundNumber => roundIndex + 1;
  int get totalRounds => stages.length;
  List<String> get alive => List.unmodifiable(_alive);

  bool get isOver => roundIndex >= stages.length || _alive.length <= 1;

  int get qualifyTarget {
    if (isOver) throw StateError('El torneo ya terminó');
    return stages[roundIndex];
  }

  String? get winnerId => isOver && _alive.length == 1 ? _alive.single : null;

  bool isAlive(String id) => _alive.contains(id);

  /// Sortea la variante de la próxima ronda, sin repetir la anterior si
  /// hay más de una para elegir.
  ///
  /// Pinta con balón solo sale cuando la mitad clasifica (16 a 8 y 8 a 4):
  /// clasifica el equipo ganador completo.
  PintaVariant pickVariant() {
    final allowed = variantPool.where(_variantFits).toList();
    final pool = allowed.isEmpty ? variantPool : allowed;
    final options = pool.length > 1
        ? pool.where((v) => v != _lastVariant).toList()
        : pool;
    return _lastVariant = options[_rng.nextInt(options.length)];
  }

  bool _variantFits(PintaVariant v) =>
      v != PintaVariant.balonEquipos ||
      (!isOver && _alive.length == 2 * qualifyTarget);

  void applyResult(RoundResult result) {
    if (isOver) throw StateError('El torneo ya terminó');

    final qualified = result.qualifiedIds;
    final eliminated = result.eliminatedIds;
    final all = {...qualified, ...eliminated};
    if (all.length != qualified.length + eliminated.length) {
      throw ArgumentError('Un jugador aparece dos veces en el resultado');
    }
    if (all.length != _alive.length || !_alive.every(all.contains)) {
      throw ArgumentError('El resultado no corresponde a los jugadores vivos');
    }
    if (qualified.isEmpty) throw ArgumentError('Nadie clasificó');
    if (qualified.length > qualifyTarget) {
      throw ArgumentError('Clasificaron más jugadores que el cupo');
    }

    _alive.retainWhere(qualified.contains);
    _eliminatedByRound.add(List.unmodifiable(eliminated));
  }

  void addStats(Map<String, PlayerStats> roundStats) {
    for (final MapEntry(key: id, value: s) in roundStats.entries) {
      final total = _stats.putIfAbsent(id, PlayerStats.new);
      total.tagsGiven += s.tagsGiven;
      total.secondsAsIt += s.secondsAsIt;
    }
  }

  PlayerStats statsFor(String id) => _stats[id] ?? PlayerStats();

  /// Del mejor al peor: los vivos, luego los eliminados de la última ronda
  /// (el último en caer queda más arriba), y así hacia atrás.
  List<String> get ranking => [
    ..._alive,
    for (final round in _eliminatedByRound.reversed) ...round.reversed,
  ];

  /// Puesto del jugador (1 = ganador), o 0 si no está en el ranking.
  int placementOf(String id) => ranking.indexOf(id) + 1;
}
