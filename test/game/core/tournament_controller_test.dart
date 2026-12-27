import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/core/tournament_controller.dart';

List<String> ids(int n) => List.generate(n, (i) => 'p$i');

/// Clasifica a los primeros del cupo; el resto cae en orden.
RoundResult resultadoSimple(TournamentController t) {
  final vivos = t.alive;
  return RoundResult(
    qualifiedIds: vivos.take(t.qualifyTarget).toList(),
    eliminatedIds: vivos.skip(t.qualifyTarget).toList(),
  );
}

void main() {
  test('16 → 8 → 4 → 1 en tres rondas', () {
    final t = TournamentController(playerIds: ids(16));
    expect(t.roundNumber, 1);
    expect(t.totalRounds, 3);
    expect(t.qualifyTarget, 8);

    t.applyResult(resultadoSimple(t));
    expect(t.alive, hasLength(8));
    expect(t.qualifyTarget, 4);

    t.applyResult(resultadoSimple(t));
    expect(t.alive, hasLength(4));
    expect(t.qualifyTarget, 1);
    expect(t.isOver, isFalse);

    t.applyResult(resultadoSimple(t));
    expect(t.isOver, isTrue);
    expect(t.winnerId, 'p0');
    expect(() => t.qualifyTarget, throwsStateError);
  });

  test('un humano eliminado no detiene el torneo', () {
    final t = TournamentController(playerIds: ids(16));
    t.applyResult(
      RoundResult(
        qualifiedIds: ids(16).skip(8).toList(),
        eliminatedIds: ids(8),
      ),
    );
    expect(t.isAlive('p0'), isFalse);
    expect(t.isOver, isFalse);
    expect(t.qualifyTarget, 4);
  });

  test('acepta menos clasificados que el cupo', () {
    final t = TournamentController(playerIds: ids(4));
    t.applyResult(
      const RoundResult(
        qualifiedIds: ['p0', 'p1'],
        eliminatedIds: ['p2', 'p3'],
      ),
    );
    expect(t.alive, ['p0', 'p1']);
  });

  group('rechaza resultados inválidos', () {
    late TournamentController t;
    setUp(() => t = TournamentController(playerIds: ids(16)));

    test('con un id desconocido', () {
      final r = resultadoSimple(t);
      expect(
        () => t.applyResult(
          RoundResult(
            qualifiedIds: r.qualifiedIds,
            eliminatedIds: [...r.eliminatedIds.skip(1), 'intruso'],
          ),
        ),
        throwsArgumentError,
      );
    });

    test('con un jugador repetido', () {
      final r = resultadoSimple(t);
      expect(
        () => t.applyResult(
          RoundResult(
            qualifiedIds: r.qualifiedIds,
            eliminatedIds: [...r.eliminatedIds, 'p0'],
          ),
        ),
        throwsArgumentError,
      );
    });

    test('con más clasificados que el cupo', () {
      expect(
        () => t.applyResult(
          RoundResult(
            qualifiedIds: ids(9),
            eliminatedIds: ids(16).skip(9).toList(),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('sin clasificados', () {
      expect(
        () => t.applyResult(
          RoundResult(qualifiedIds: const [], eliminatedIds: ids(16)),
        ),
        throwsArgumentError,
      );
    });

    test('un resultado inválido no cambia el estado', () {
      try {
        t.applyResult(
          RoundResult(qualifiedIds: const [], eliminatedIds: ids(16)),
        );
      } on ArgumentError {
        // esperado
      }
      expect(t.alive, hasLength(16));
      expect(t.roundNumber, 1);
    });

    test('con el torneo terminado', () {
      final final_ = TournamentController(playerIds: ids(2), stages: const [1]);
      final_.applyResult(
        const RoundResult(qualifiedIds: ['p0'], eliminatedIds: ['p1']),
      );
      expect(
        () => final_.applyResult(
          const RoundResult(qualifiedIds: ['p0'], eliminatedIds: []),
        ),
        throwsStateError,
      );
    });
  });

  test('no acepta ids repetidos al crear el torneo', () {
    expect(
      () => TournamentController(playerIds: const ['a', 'a']),
      throwsArgumentError,
    );
  });

  test('ranking: ganador primero y el último en caer más arriba', () {
    final t = TournamentController(playerIds: ids(4), stages: const [2, 1]);
    t.applyResult(
      const RoundResult(
        qualifiedIds: ['p0', 'p1'],
        eliminatedIds: ['p2', 'p3'],
      ),
    );
    t.applyResult(
      const RoundResult(qualifiedIds: ['p1'], eliminatedIds: ['p0']),
    );

    expect(t.ranking, ['p1', 'p0', 'p3', 'p2']);
    expect(t.placementOf('p1'), 1);
    expect(t.placementOf('p0'), 2);
    expect(t.placementOf('p2'), 4);
    expect(t.placementOf('nadie'), 0);
  });

  test('suma las estadísticas de cada ronda', () {
    final t = TournamentController(playerIds: ids(2));
    t.addStats({
      'p0': PlayerStats()
        ..tagsGiven = 2
        ..secondsAsIt = 4.5,
    });
    t.addStats({
      'p0': PlayerStats()
        ..tagsGiven = 1
        ..secondsAsIt = 1.5,
    });
    expect(t.statsFor('p0').tagsGiven, 3);
    expect(t.statsFor('p0').secondsAsIt, 6.0);
    expect(t.statsFor('p1').tagsGiven, 0);
  });

  test('elige variantes del pozo y es repetible con la semilla', () {
    const pool = [PintaVariant.clasica, PintaVariant.parkour];
    final a = TournamentController(
      playerIds: ids(2),
      variantPool: pool,
      rng: Random(5),
    );
    final b = TournamentController(
      playerIds: ids(2),
      variantPool: pool,
      rng: Random(5),
    );
    for (var i = 0; i < 10; i++) {
      final v = a.pickVariant();
      expect(pool, contains(v));
      expect(v, b.pickVariant());
    }
  });

  test('no repite la variante de la ronda anterior', () {
    final t = TournamentController(
      playerIds: ids(2),
      variantPool: playableVariants,
      rng: Random(9),
    );
    var anterior = t.pickVariant();
    for (var i = 0; i < 30; i++) {
      final v = t.pickVariant();
      expect(v, isNot(anterior));
      anterior = v;
    }
  });
}
