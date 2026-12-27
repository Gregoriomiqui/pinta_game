import 'dart:math';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/audio/sound_manager.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/power_ups.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/core/tournament_controller.dart';
import 'package:pinta_game/game/participant.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/game/systems/collectible_spawner.dart';
import 'package:pinta_game/ui/hud/pinta_hud_data.dart';

class SonidosAnotados implements AudioBackend {
  final played = <String>[];

  @override
  Future<void> preload(List<String> files) async {}

  @override
  void play(String file, double volume) => played.add(file);
}

void simular(PintaGame game, double segundos) {
  final pasos = (segundos / 0.05).ceil();
  for (var i = 0; i < pasos; i++) {
    game.update(0.05);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWithGame<PintaGame>(
    'crea 8 jugadores, un humano y un perseguidor',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      expect(game.players, hasLength(8));
      expect(game.players.where((p) => p.isHuman), hasLength(1));
      expect(game.localPlayer!.isHuman, isTrue);
      expect(game.players.where((p) => p.state.isIt), hasLength(1));
      expect(game.round.phase, RoundPhase.countdown);
    },
  );

  testWithGame<PintaGame>(
    'nadie se mueve durante la cuenta regresiva',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      final inicio = [for (final p in game.players) p.position.clone()];
      simular(game, 2.0);
      for (var i = 0; i < game.players.length; i++) {
        expect(
          game.players[i].position.distanceTo(inicio[i]),
          closeTo(0, 0.01),
        );
      }
    },
  );

  testWithGame<PintaGame>(
    'el salto y el dive solo funcionan en fase de juego',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      game.jump();
      game.update(0.05);
      expect(game.localPlayer!.isAirborne, isFalse);

      simular(game, 3.2);
      game.jump();
      game.update(0.05);
      expect(game.localPlayer!.isAirborne, isTrue);
    },
  );

  testWithGame<PintaGame>(
    'el HUD se actualiza mientras se juega',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      simular(game, 5.0);
      expect(game.hud.value.phase, RoundPhase.playing);
      expect(game.hud.value.alive, 8);
      expect(game.hud.value.timeRemaining, lessThan(75));
    },
  );

  testWithGame<PintaGame>(
    'una ronda completa termina con 4 clasificados dentro de la arena',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      simular(game, 90);

      expect(game.round.phase, RoundPhase.finished);
      expect(game.round.aliveCount, 4);
      expect(game.tagCount, greaterThan(0));
      expect(game.hud.value.phase, RoundPhase.finished);
      expect(game.hud.value.role, isIn(HudRole.values));

      const r = PlayerComponent.bodyRadius;
      for (final p in game.players) {
        expect(
          p.position.x,
          inInclusiveRange(r - 0.01, game.arena.size.x - r + 0.01),
        );
        expect(
          p.position.y,
          inInclusiveRange(r - 0.01, game.arena.size.y - r + 0.01),
        );
      }
    },
  );

  testWithGame<PintaGame>(
    'las estadísticas cuadran con los traspasos de la ronda',
    () => PintaGame(rng: Random(1)),
    (game) async {
      await game.ready();
      simular(game, 90);

      final stats = game.roundStats.values;
      final tags = stats.fold<int>(0, (sum, s) => sum + s.tagsGiven);
      final segundos = stats.fold<double>(0, (sum, s) => sum + s.secondsAsIt);
      expect(tags, game.tagCount);
      expect(segundos, greaterThan(0));
    },
  );

  group('fin de ronda', () {
    var avisos = 0;
    RoundResult? resultado;
    Map<String, PlayerStats>? estadisticas;

    testWithGame<PintaGame>(
      'avisa el resultado una sola vez',
      () {
        avisos = 0;
        return PintaGame(
          rng: Random(1),
          config: const PintaVariantConfig(
            variant: PintaVariant.clasica,
            roundDurationSec: 1,
            countdownSec: 0.1,
            drainHealthWhileIt: false,
          ),
          onRoundFinished: (r, s) {
            avisos++;
            resultado = r;
            estadisticas = s;
          },
        );
      },
      (game) async {
        await game.ready();
        simular(game, 3);
        expect(avisos, 1);
        expect(resultado!.qualifiedIds, hasLength(4));
        expect(resultado!.eliminatedIds, hasLength(4));
        expect(estadisticas!.keys, hasLength(8));
        expect(game.hud.value.phase, RoundPhase.finished);
      },
    );
  });

  group('espectador', () {
    testWithGame<PintaGame>(
      'al caer el humano sigue a otro vivo y salta eliminados',
      () => PintaGame(rng: Random(1)),
      (game) async {
        await game.ready();
        expect(game.isSpectating, isFalse);
        expect(game.hud.value.spectatingName, isNull);

        game.players[0].state.isEliminated = true;
        game.players[1].state.isEliminated = true;
        simular(game, 0.2);

        expect(game.isSpectating, isTrue);
        expect(game.cameraTarget, same(game.players[2]));
        expect(game.hud.value.spectatingName, game.players[2].displayName);
        expect(game.hud.value.role, HudRole.eliminado);
      },
    );

    testWithGame<PintaGame>(
      'anterior y siguiente dan la vuelta saltando eliminados',
      () => PintaGame(rng: Random(1)),
      (game) async {
        await game.ready();
        game.players[0].state.isEliminated = true;
        game.players[1].state.isEliminated = true;
        simular(game, 0.1);

        game.spectatePrevious();
        expect(game.cameraTarget, same(game.players[7]));
        game.spectateNext();
        expect(game.cameraTarget, same(game.players[2]));
      },
    );

    testWithGame<PintaGame>(
      'sin humano en la ronda se juega igual y se mira desde el inicio',
      () => PintaGame(
        participants: defaultParticipants(16).sublist(1),
        rng: Random(1),
      ),
      (game) async {
        await game.ready();
        expect(game.localPlayer, isNull);
        expect(game.players, hasLength(15));
        expect(game.isSpectating, isTrue);

        game.jump();
        game.dive();
        simular(game, 5);

        expect(game.hud.value.role, HudRole.eliminado);
        expect(game.hud.value.spectatingName, isNotNull);
        expect(game.hud.value.phase, RoundPhase.playing);
      },
    );
  });

  group('cada variante se juega completa', () {
    for (final variante in playableVariants) {
      testWithGame<PintaGame>(
        '${variante.name}: termina con 4 clasificados dentro de la arena',
        () => PintaGame(
          config: PintaVariantConfig.preset(variante),
          rng: Random(2),
        ),
        (game) async {
          await game.ready();
          expect(game.arena.name, ArenaDefinition.forVariant(variante).name);

          simular(game, 80);

          expect(game.round.phase, RoundPhase.finished);
          expect(game.round.result!.qualifiedIds, hasLength(4));
          const r = PlayerComponent.bodyRadius;
          for (final p in game.players) {
            expect(
              p.position.x,
              inInclusiveRange(r - 0.01, game.arena.size.x - r + 0.01),
            );
            expect(
              p.position.y,
              inInclusiveRange(r - 0.01, game.arena.size.y - r + 0.01),
            );
          }
        },
      );
    }
  });

  testWithGame<PintaGame>(
    'pinta colores arma el piso de baldosas; las otras variantes no',
    () => PintaGame(
      config: PintaVariantConfig.preset(PintaVariant.colores),
      rng: Random(3),
    ),
    (game) async {
      await game.ready();
      expect(game.colorGrid, isNotNull);
      expect(game.ball, isNull);
      expect(game.round.mode.colorCycle, isNotNull);
    },
  );

  testWithGame<PintaGame>(
    'pinta con balón: un atacante empieza con el balón y lo puede pasar',
    () => PintaGame(
      config: PintaVariantConfig.preset(PintaVariant.balonEquipos),
      rng: Random(3),
    ),
    (game) async {
      await game.ready();
      final ball = game.ball!;
      expect(game.colorGrid, isNull);
      final portador = ball.carrier!;
      expect(portador.state.team, TeamId.atacantes);
      expect(portador.state.hasBall, isTrue);

      simular(game, 3.1);
      expect(game.round.phase, RoundPhase.playing);

      final receptor = game.players.firstWhere(
        (p) => p.state.team == TeamId.atacantes && !p.state.hasBall,
      );
      final quien = ball.carrier!;
      game.passBall(quien, receptor.position);
      expect(ball.isLoose, isTrue);
      expect(quien.state.hasBall, isFalse);
    },
  );

  testWithGame<PintaGame>(
    'pinta con balón: el humano con el balón pasa en vez de hacer dive',
    () => PintaGame(
      config: PintaVariantConfig.preset(PintaVariant.balonEquipos),
      rng: Random(3),
    ),
    (game) async {
      await game.ready();
      simular(game, 3.1);
      final local = game.localPlayer!;
      final ball = game.ball!;
      if (local.state.team != TeamId.atacantes) {
        // Que el humano sea atacante para la prueba.
        final atacante = game.players.firstWhere(
          (p) => p.state.team == TeamId.atacantes,
        );
        atacante.state.team = TeamId.defensores;
        local.state.team = TeamId.atacantes;
      }
      ball.giveTo(local);
      local.state.hasBall = true;

      game.dive();
      expect(ball.isLoose, isTrue);
      expect(local.isDiving, isFalse);
    },
  );

  testWithGame<PintaGame>(
    'aparece un power-up a los 6 s de juego',
    () => PintaGame(rng: Random(4)),
    (game) async {
      await game.ready();
      simular(game, 3 + 5.9);
      expect(game.powerUpsSpawned, 0);
      simular(game, 0.2);
      expect(game.powerUpsSpawned, 1);
    },
  );

  testWithGame<PintaGame>(
    'quien pasa encima de un power-up lo recoge',
    () => PintaGame(rng: Random(4)),
    (game) async {
      await game.ready();
      simular(game, 3.1);
      final local = game.localPlayer!;
      game.dropCollectible(
        CollectibleSpot(PowerUpType.shield, local.position.clone()),
      );
      await game.ready();
      final c = game.collectibles.single;

      game.update(0.02);
      await game.ready();

      expect(game.collectibles, isNot(contains(c)));
      expect(c.isMounted, isFalse);
      expect(local.state.hasShield, isTrue);
    },
  );

  testWithGame<PintaGame>(
    'sin power-ups no aparece ninguno',
    () => PintaGame(rng: Random(4), powerUpsEnabled: false),
    (game) async {
      await game.ready();
      simular(game, 20);
      expect(game.collectibles, isEmpty);
    },
  );

  final sonidos = SonidosAnotados();
  testWithGame<PintaGame>(
    'el salto del humano suena',
    () => PintaGame(
      rng: Random(1),
      sound: SoundManager(backend: sonidos),
    ),
    (game) async {
      await game.ready();
      simular(game, 3.1);
      game.jump();
      expect(sonidos.played, contains('jump.wav'));
    },
  );
}
