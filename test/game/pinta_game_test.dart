import 'dart:math';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/ui/hud/pinta_hud_data.dart';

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
      expect(game.localPlayer.isHuman, isTrue);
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
        expect(game.players[i].position.distanceTo(inicio[i]), closeTo(0, 0.01));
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
      expect(game.localPlayer.isAirborne, isFalse);

      simular(game, 3.2);
      game.jump();
      game.update(0.05);
      expect(game.localPlayer.isAirborne, isTrue);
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
      expect(game.hud.value.phase, RoundPhase.finished);
      expect(game.hud.value.role, isIn(HudRole.values));

      const r = PlayerComponent.bodyRadius;
      for (final p in game.players) {
        expect(p.position.x, inInclusiveRange(r - 0.01, game.arena.size.x - r + 0.01));
        expect(p.position.y, inInclusiveRange(r - 0.01, game.arena.size.y - r + 0.01));
      }
    },
  );
}
