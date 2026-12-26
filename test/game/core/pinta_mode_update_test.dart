import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

List<PintaPlayerState> crearJugadores(int n) =>
    List.generate(n, (i) => PintaPlayerState(id: 'p$i'));

void main() {
  const mode = PintaModeController(
    PintaVariantConfig(variant: PintaVariant.clasica),
  );

  group('updatePlayer', () {
    test('la inmunidad baja con el tiempo y no pasa de cero', () {
      final p = PintaPlayerState(id: 'a')..immunityTimer = 3.0;
      mode.updatePlayer(p, 1.0);
      expect(p.immunityTimer, 2.0);
      mode.updatePlayer(p, 5.0);
      expect(p.immunityTimer, 0);
    });

    test('el boli expira a los 3 s y deja 10 s de cooldown', () {
      final p = PintaPlayerState(id: 'a');
      mode.tryEnterBoli(p);
      mode.updatePlayer(p, 2.0);
      expect(p.isInBoli, isTrue);
      mode.updatePlayer(p, 1.5);
      expect(p.isInBoli, isFalse);
      expect(p.boliRemaining, 0);
      expect(p.boliCooldown, 10.0);
    });

    test('cuando termina el cooldown se puede volver a pedir boli', () {
      final p = PintaPlayerState(id: 'a')..boliCooldown = 10.0;
      mode.updatePlayer(p, 9.0);
      expect(mode.tryEnterBoli(p), isFalse);
      mode.updatePlayer(p, 1.0);
      expect(mode.tryEnterBoli(p), isTrue);
    });

    test('quien la lleva pierde 5 de vida por segundo', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      mode.updatePlayer(p, 2.0);
      expect(p.health, 90);
    });

    test('quien no la lleva no pierde vida', () {
      final p = PintaPlayerState(id: 'a');
      mode.updatePlayer(p, 2.0);
      expect(p.health, 100);
    });

    test('al llegar a 0 de vida queda eliminado y deja de llevarla', () {
      final p = PintaPlayerState(id: 'a', health: 4)..isIt = true;
      mode.updatePlayer(p, 1.0);
      expect(p.health, 0);
      expect(p.isEliminated, isTrue);
      expect(p.isIt, isFalse);
    });

    test('sin desgaste configurado no se pierde vida', () {
      const sinDesgaste = PintaModeController(
        PintaVariantConfig(
          variant: PintaVariant.clasica,
          drainHealthWhileIt: false,
        ),
      );
      final p = PintaPlayerState(id: 'a')..isIt = true;
      sinDesgaste.updatePlayer(p, 10.0);
      expect(p.health, 100);
    });

    test('un eliminado no cambia', () {
      final p = PintaPlayerState(id: 'a')
        ..isEliminated = true
        ..immunityTimer = 2.0;
      mode.updatePlayer(p, 1.0);
      expect(p.immunityTimer, 2.0);
    });
  });

  group('assignInitialTaggers', () {
    test('sortea 3 perseguidores entre 16', () {
      final players = crearJugadores(16);
      final elegidos = mode.assignInitialTaggers(players, Random(1));
      expect(elegidos, hasLength(3));
      expect(players.where((p) => p.isIt), hasLength(3));
    });

    test('con la misma semilla elige a los mismos', () {
      final a = crearJugadores(16);
      final b = crearJugadores(16);
      final idsA = mode.assignInitialTaggers(a, Random(7)).map((p) => p.id);
      final idsB = mode.assignInitialTaggers(b, Random(7)).map((p) => p.id);
      expect(idsA.toList(), idsB.toList());
    });

    test('no sortea eliminados', () {
      final players = crearJugadores(4);
      players[0].isEliminated = true;
      players[1].isEliminated = true;
      players[2].isEliminated = true;
      final elegidos = mode.assignInitialTaggers(players, Random(1));
      expect(elegidos.single.id, 'p3');
    });

    test('sin jugadores vivos devuelve lista vacía', () {
      final players = crearJugadores(2);
      for (final p in players) {
        p.isEliminated = true;
      }
      expect(mode.assignInitialTaggers(players, Random(1)), isEmpty);
    });
  });

  group('ensureTagger', () {
    test('si alguien vivo la lleva no hace nada', () {
      final players = crearJugadores(4);
      players[2].isIt = true;
      expect(mode.ensureTagger(players, Random(1)), isNull);
      expect(players.where((p) => p.isIt), hasLength(1));
    });

    test('si nadie la lleva sortea a un vivo', () {
      final players = crearJugadores(4);
      players[0].isEliminated = true;
      final nuevo = mode.ensureTagger(players, Random(1));
      expect(nuevo, isNotNull);
      expect(nuevo!.isEliminated, isFalse);
      expect(nuevo.isIt, isTrue);
    });

    test('el sorteado sale del boli sin cooldown', () {
      final players = crearJugadores(1);
      mode.tryEnterBoli(players[0]);
      final nuevo = mode.ensureTagger(players, Random(1));
      expect(nuevo!.isInBoli, isFalse);
      expect(nuevo.boliRemaining, 0);
    });

    test('sin vivos devuelve null', () {
      final players = crearJugadores(2);
      for (final p in players) {
        p.isEliminated = true;
      }
      expect(mode.ensureTagger(players, Random(1)), isNull);
    });
  });
}
