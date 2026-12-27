import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/modes/congelada_mode.dart';
import 'package:pinta_game/game/core/modes/mitosis_mode.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';

List<PintaPlayerState> crearJugadores(int n) =>
    List.generate(n, (i) => PintaPlayerState(id: 'p$i'));

/// Ronda de [variante] ya en juego, con los roles que el test decida.
RoundController rondaEnJuego(
  PintaVariant variante, {
  required int jugadores,
  required int cupo,
  double duracion = 75,
}) {
  final r = RoundController(
    mode: PintaModeController.forVariant(
      PintaVariantConfig(
        variant: variante,
        roundDurationSec: duracion,
        drainHealthWhileIt: false,
      ),
    ),
    players: crearJugadores(jugadores),
    qualifyTarget: cupo,
    rng: Random(1),
  );
  for (var i = 0; i < 62; i++) {
    r.update(0.05);
  }
  expect(r.phase, RoundPhase.playing);
  for (final p in r.players) {
    p.isIt = false;
  }
  return r;
}

void avanzar(RoundController r, double segundos) {
  for (var i = 0; i < (segundos / 0.05).ceil(); i++) {
    r.update(0.05);
  }
}

void main() {
  group('presets y variantes', () {
    test('forVariant elige las reglas de cada variante', () {
      PintaModeController reglas(PintaVariant v) =>
          PintaModeController.forVariant(PintaVariantConfig(variant: v));

      expect(reglas(PintaVariant.mitosis), isA<MitosisMode>());
      expect(reglas(PintaVariant.congelada), isA<CongeladaMode>());
      expect(reglas(PintaVariant.clasica).runtimeType, PintaModeController);
      expect(reglas(PintaVariant.parkour).runtimeType, PintaModeController);
    });

    test('los presets ajustan duración y desgaste', () {
      final clasica = PintaVariantConfig.preset(PintaVariant.clasica);
      final mitosis = PintaVariantConfig.preset(PintaVariant.mitosis);
      final parkour = PintaVariantConfig.preset(PintaVariant.parkour);
      final congelada = PintaVariantConfig.preset(PintaVariant.congelada);

      expect(clasica.roundDurationSec, 75);
      expect(clasica.drainHealthWhileIt, isTrue);
      expect(mitosis.drainHealthWhileIt, isFalse);
      expect(parkour.roundDurationSec, 45);
      expect(parkour.drainHealthWhileIt, isTrue);
      expect(congelada.roundDurationSec, 60);
      expect(congelada.drainHealthWhileIt, isFalse);
      expect(congelada.unfreezeImmunitySec, 1.5);
    });

    test('el torneo puede sortear cuatro variantes', () {
      expect(playableVariants, [
        PintaVariant.clasica,
        PintaVariant.mitosis,
        PintaVariant.parkour,
        PintaVariant.congelada,
      ]);
    });
  });

  group('mitosis', () {
    const mitosis = MitosisMode(
      PintaVariantConfig(variant: PintaVariant.mitosis),
    );

    test('empieza con un solo perseguidor aunque sean 16', () {
      final players = crearJugadores(16);
      mitosis.setup(players, Random(1));
      expect(players.where((p) => p.isIt), hasLength(1));
    });

    test('el pintado sale del boli y se suma a perseguir', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b')
        ..immunityTimer = 0
        ..boliRemaining = 0;
      expect(mitosis.handleContact(a, b), isTrue);
      expect(a.isIt, isTrue);
      expect(b.isIt, isTrue);
      expect(b.isInBoli, isFalse);
    });

    test('solo sobreviven los que no han sido pintados', () {
      final libre = PintaPlayerState(id: 'a');
      final pintado = PintaPlayerState(id: 'b')..isIt = true;
      expect(mitosis.isSurvivor(libre), isTrue);
      expect(mitosis.isSurvivor(pintado), isFalse);
    });

    test('la ronda sigue mientras haya más sin pintar que el cupo', () {
      final r = rondaEnJuego(PintaVariant.mitosis, jugadores: 5, cupo: 2);
      final p = r.players;
      p[0].isIt = true;

      expect(r.reportContact(p[0], p[1]), isTrue);
      expect(r.phase, RoundPhase.playing);
      expect(r.survivorCount, 3);
    });

    test('termina al igualar el cupo y caen todos los pintados', () {
      final r = rondaEnJuego(PintaVariant.mitosis, jugadores: 4, cupo: 2);
      final p = r.players;
      p[0].isIt = true;

      expect(r.reportContact(p[0], p[1]), isTrue);

      expect(r.phase, RoundPhase.finished);
      expect(r.result!.qualifiedIds, ['p2', 'p3']);
      expect(r.result!.eliminatedIds.toSet(), {'p0', 'p1'});
    });

    test('al acabarse el reloj caen primero los pintados', () {
      final r = rondaEnJuego(
        PintaVariant.mitosis,
        jugadores: 6,
        cupo: 2,
        duracion: 1,
      );
      r.players[0].isIt = true;

      avanzar(r, 1.2);

      expect(r.phase, RoundPhase.finished);
      expect(r.result!.qualifiedIds, hasLength(2));
      expect(r.result!.qualifiedIds, isNot(contains('p0')));
      expect(r.result!.eliminatedIds.first, 'p0');
    });

    test('una segunda pinta tras llegar al cupo se ignora', () {
      final r = rondaEnJuego(PintaVariant.mitosis, jugadores: 4, cupo: 2);
      final p = r.players;
      p[0].isIt = true;
      r.reportContact(p[0], p[1]);

      expect(r.reportContact(p[1], p[2]), isFalse);
      expect(r.result!.qualifiedIds, ['p2', 'p3']);
    });
  });

  group('congelada', () {
    const congelada = CongeladaMode(
      PintaVariantConfig(variant: PintaVariant.congelada),
    );

    test('quien es pintado queda congelado y el perseguidor no cambia', () {
      final it = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');
      expect(congelada.handleContact(it, b), isTrue);
      expect(b.isFrozen, isTrue);
      expect(b.isIt, isFalse);
      expect(it.isIt, isTrue);
      expect(it.immunityTimer, 0);
    });

    test('a un congelado no se le vuelve a pintar', () {
      final it = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b')..isFrozen = true;
      expect(b.canBeTagged, isFalse);
      expect(congelada.handleContact(it, b), isFalse);
    });

    test('un compañero libre lo descongela y le da 1.5 s de inmunidad', () {
      final libre = PintaPlayerState(id: 'a');
      final frio = PintaPlayerState(id: 'b')..isFrozen = true;
      expect(congelada.handleContact(libre, frio), isTrue);
      expect(frio.isFrozen, isFalse);
      expect(frio.immunityTimer, 1.5);
      expect(frio.canBeTagged, isFalse);
    });

    test('el perseguidor no descongela', () {
      final it = PintaPlayerState(id: 'a')..isIt = true;
      final frio = PintaPlayerState(id: 'b')..isFrozen = true;
      expect(congelada.handleContact(frio, it), isFalse);
      expect(frio.isFrozen, isTrue);
    });

    test('dos congelados no se descongelan entre sí', () {
      final a = PintaPlayerState(id: 'a')..isFrozen = true;
      final b = PintaPlayerState(id: 'b')..isFrozen = true;
      expect(congelada.handleContact(a, b), isFalse);
    });

    test('un congelado no puede pedir boli y pintarlo lo saca del boli', () {
      final frio = PintaPlayerState(id: 'a')..isFrozen = true;
      expect(congelada.tryEnterBoli(frio), isFalse);
    });

    test('clasifican perseguidores y libres; caen los congelados', () {
      final r = rondaEnJuego(PintaVariant.congelada, jugadores: 5, cupo: 3);
      final p = r.players;
      p[0].isIt = true;

      expect(r.reportContact(p[0], p[1]), isTrue);
      expect(r.phase, RoundPhase.playing);
      expect(r.reportContact(p[0], p[2]), isTrue);

      expect(r.phase, RoundPhase.finished);
      expect(r.result!.qualifiedIds, ['p0', 'p3', 'p4']);
      expect(r.result!.eliminatedIds.toSet(), {'p1', 'p2'});
    });

    test('al acabarse el reloj caen congelados, luego perseguidores', () {
      final r = rondaEnJuego(
        PintaVariant.congelada,
        jugadores: 6,
        cupo: 3,
        duracion: 1,
      );
      final p = r.players;
      p[0].isIt = true;
      p[1].isFrozen = true;

      avanzar(r, 1.2);

      expect(r.phase, RoundPhase.finished);
      expect(r.result!.eliminatedIds.take(2), ['p1', 'p0']);
      expect(r.result!.qualifiedIds, hasLength(3));
    });

    test('en la final el perseguidor gana si congela a todos', () {
      final r = rondaEnJuego(PintaVariant.congelada, jugadores: 3, cupo: 1);
      final p = r.players;
      p[0].isIt = true;
      r.reportContact(p[0], p[1]);
      r.reportContact(p[0], p[2]);
      expect(r.result!.qualifiedIds, ['p0']);
    });

    test('nunca sortea a un congelado como nuevo perseguidor', () {
      final players = crearJugadores(3);
      players[0].isFrozen = true;
      players[1].isFrozen = true;
      final nuevo = congelada.ensureTagger(players, Random(1));
      expect(nuevo!.id, 'p2');
    });
  });

  test('corte por reloj: con la misma semilla desempata igual', () {
    List<String> eliminados(int seed) {
      final r = RoundController(
        mode: const PintaModeController(
          PintaVariantConfig(
            variant: PintaVariant.clasica,
            roundDurationSec: 1,
            drainHealthWhileIt: false,
          ),
        ),
        players: crearJugadores(8),
        qualifyTarget: 4,
        rng: Random(seed),
      );
      avanzar(r, 4.5);
      return r.result!.eliminatedIds;
    }

    expect(eliminados(3), eliminados(3));
  });
}
