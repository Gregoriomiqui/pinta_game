import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/ai/bot_driver.dart';
import 'package:pinta_game/game/ai/pinta_bot_brain.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

PlayerComponent jugador(String id, double x, double y) {
  return PlayerComponent(
    state: PintaPlayerState(id: id),
    config: const PintaVariantConfig(variant: PintaVariant.clasica),
    displayName: id,
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(x, y),
  );
}

void main() {
  final arena = ArenaDefinition.plaza();

  late PlayerComponent bot;
  late PlayerComponent perseguidor;
  late BotDriver driver;

  setUp(() {
    bot = jugador('bot', 600, 300);
    perseguidor = jugador('it', 700, 300)..state.isIt = true;
    driver = BotDriver(
      player: bot,
      brain: PintaBotBrain(rng: Random(1)),
    );
  });

  test('fuera de la fase de juego no se mueve', () {
    bot.moveInput.setValues(1, 0);
    driver.update(1, playing: false, players: [bot, perseguidor], arena: arena);
    expect(bot.moveInput.length, 0);
  });

  test('durante el juego huye del perseguidor', () {
    driver.update(1, playing: true, players: [bot, perseguidor], arena: arena);
    expect(bot.moveInput.x, lessThan(0));
  });

  test('un bot eliminado no se mueve', () {
    bot.state.isEliminated = true;
    driver.update(1, playing: true, players: [bot, perseguidor], arena: arena);
    expect(bot.moveInput.length, 0);
  });

  test('ignora a los jugadores eliminados', () {
    perseguidor.state.isEliminated = true;
    driver.update(1, playing: true, players: [bot, perseguidor], arena: arena);
    expect(driver.brain.currentState, BotAIState.wander);
  });
}
