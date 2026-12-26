import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';

List<PintaPlayerState> crearJugadores(int n) =>
    List.generate(n, (i) => PintaPlayerState(id: 'p$i'));

/// Avanza la ronda en pasos de 0.05 s.
void avanzar(RoundController c, double segundos) {
  final pasos = (segundos / 0.05).ceil();
  for (var i = 0; i < pasos; i++) {
    c.update(0.05);
  }
}

RoundController crearRonda({
  required int jugadores,
  required int cupo,
  PintaVariantConfig config = const PintaVariantConfig(
    variant: PintaVariant.clasica,
  ),
}) {
  return RoundController(
    mode: PintaModeController(config),
    players: crearJugadores(jugadores),
    qualifyTarget: cupo,
    rng: Random(1),
  );
}

void main() {
  group('inicio', () {
    test('empieza en cuenta regresiva con los perseguidores sorteados', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      expect(r.phase, RoundPhase.countdown);
      expect(r.countdownRemaining, 3);
      expect(r.timeRemaining, 75);
      expect(r.players.where((p) => p.isIt), hasLength(3));
      expect(r.result, isNull);
    });

    test('pasa a juego cuando termina la cuenta regresiva', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      avanzar(r, 2.5);
      expect(r.phase, RoundPhase.countdown);
      avanzar(r, 0.6);
      expect(r.phase, RoundPhase.playing);
    });

    test('durante la cuenta regresiva no corre el reloj ni el desgaste', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      avanzar(r, 2.0);
      expect(r.timeRemaining, 75);
      expect(r.players.every((p) => p.health == 100), isTrue);
    });

    test('con vivos menores o iguales al cupo termina de inmediato', () {
      final r = crearRonda(jugadores: 2, cupo: 2);
      expect(r.phase, RoundPhase.finished);
      expect(r.players.any((p) => p.isIt), isFalse);
      expect(r.result!.qualifiedIds, ['p0', 'p1']);
      expect(r.result!.eliminatedIds, isEmpty);
    });
  });

  group('pasos de tiempo', () {
    test('un pico de dt descuenta como máximo 0.1 s', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      r.update(5.0);
      expect(r.countdownRemaining, closeTo(2.9, 1e-9));
      expect(r.phase, RoundPhase.countdown);
    });

    test('un dt negativo no hace retroceder el reloj', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      r.update(-1.0);
      expect(r.countdownRemaining, 3);
    });
  });

  group('contactos y boli', () {
    test('los contactos se ignoran durante la cuenta regresiva', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      final it = r.players.firstWhere((p) => p.isIt);
      final otro = r.players.firstWhere((p) => !p.isIt);
      expect(r.reportContact(it, otro), isFalse);
      expect(otro.isIt, isFalse);
    });

    test('los contactos traspasan la pinta durante el juego', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      avanzar(r, 3.1);
      final it = r.players.firstWhere((p) => p.isIt);
      final otro = r.players.firstWhere((p) => !p.isIt);
      expect(r.reportContact(it, otro), isTrue);
      expect(otro.isIt, isTrue);
      expect(it.isIt, isFalse);
    });

    test('el boli solo se puede pedir durante el juego', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      final libre = r.players.firstWhere((p) => !p.isIt);
      expect(r.requestBoli(libre), isFalse);
      avanzar(r, 3.1);
      expect(r.requestBoli(libre), isTrue);
      expect(libre.isInBoli, isTrue);
    });

    test('con la ronda terminada los contactos se ignoran', () {
      final r = crearRonda(jugadores: 2, cupo: 2);
      r.players[0].isIt = true;
      expect(r.reportContact(r.players[0], r.players[1]), isFalse);
      expect(r.players[1].isIt, isFalse);
    });
  });

  group('eliminación por desgaste', () {
    const rapido = PintaVariantConfig(
      variant: PintaVariant.clasica,
      healthDrainPerSec: 50,
    );

    test('al caer un perseguidor la pinta se reasigna', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      avanzar(r, 2.2);

      expect(r.eliminationOrder, hasLength(1));
      expect(r.aliveCount, 3);
      expect(r.phase, RoundPhase.playing);
      expect(
        r.players.where((p) => p.isIt && !p.isEliminated),
        hasLength(1),
      );
    });

    test('la ronda termina apenas los vivos igualan el cupo', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      avanzar(r, 2.2);
      avanzar(r, 2.2);

      expect(r.phase, RoundPhase.finished);
      expect(r.aliveCount, 2);
      expect(r.result!.qualifiedIds, hasLength(2));
      expect(r.result!.eliminatedIds, r.eliminationOrder);
      expect(r.timeRemaining, greaterThan(60));
    });

    test('dos caídas en el mismo frame no bajan del cupo', () {
      final r = crearRonda(jugadores: 3, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      for (final p in r.players) {
        p.isIt = false;
      }
      r.players[0]
        ..isIt = true
        ..health = 1;
      r.players[1]
        ..isIt = true
        ..health = 1;

      r.update(0.05);

      expect(r.phase, RoundPhase.finished);
      expect(r.aliveCount, 2);
      expect(r.result!.eliminatedIds, ['p0']);
      expect(r.players[1].isEliminated, isFalse);
    });

    test('una ronda terminada no sigue cambiando', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 10);
      final vivos = r.result!.qualifiedIds;
      avanzar(r, 10);
      expect(r.result!.qualifiedIds, vivos);
    });
  });

  group('corte por reloj', () {
    const sinDesgaste = PintaVariantConfig(
      variant: PintaVariant.clasica,
      roundDurationSec: 1,
      drainHealthWhileIt: false,
    );

    test('cae primero quien la lleva y luego el de menos vida', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: sinDesgaste);
      final it = r.players.firstWhere((p) => p.isIt);
      final libres = r.players.where((p) => !p.isIt).toList();
      libres[0].health = 60;
      libres[1].health = 30;
      libres[2].health = 90;

      avanzar(r, 3.1 + 1.1);

      expect(r.phase, RoundPhase.finished);
      expect(r.timeRemaining, 0);
      expect(r.result!.eliminatedIds, [it.id, libres[1].id]);
      expect(
        r.result!.qualifiedIds.toSet(),
        {libres[0].id, libres[2].id},
      );
    });

    test('con más perseguidores que cupos a eliminar cae el de menos vida', () {
      final r = crearRonda(jugadores: 4, cupo: 3, config: sinDesgaste);
      for (final p in r.players) {
        p.isIt = false;
      }
      r.players[0]
        ..isIt = true
        ..health = 80;
      r.players[1]
        ..isIt = true
        ..health = 20;

      avanzar(r, 3.1 + 1.1);

      expect(r.result!.eliminatedIds, ['p1']);
      expect(r.aliveCount, 3);
    });

    test('en la final queda exactamente un ganador', () {
      final r = crearRonda(jugadores: 4, cupo: 1, config: sinDesgaste);
      avanzar(r, 3.1 + 1.1);
      expect(r.result!.qualifiedIds, hasLength(1));
      expect(r.result!.eliminatedIds, hasLength(3));
    });
  });
}
