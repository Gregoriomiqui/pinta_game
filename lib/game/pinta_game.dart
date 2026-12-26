import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/experimental.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../ui/hud/pinta_hud_data.dart';
import 'ai/dummy_driver.dart';
import 'arena/arena_definition.dart';
import 'components/arena_component.dart';
import 'components/player_component.dart';
import 'core/pinta_config.dart';
import 'core/pinta_mode_controller.dart';
import 'core/pinta_player_state.dart';
import 'core/round_controller.dart';
import 'input/input_mixer.dart';
import 'systems/match_systems.dart';

class PintaGame extends FlameGame with KeyboardEvents {
  PintaGame({
    this.playerCount = 8,
    this.qualifyTarget = 4,
    this.config = const PintaVariantConfig(variant: PintaVariant.clasica),
    ArenaDefinition? arena,
    Random? rng,
  })  : arena = arena ?? ArenaDefinition.plaza(),
        _rng = rng ?? Random(),
        super(
          camera: CameraComponent.withFixedResolution(
            width: viewWidth,
            height: viewHeight,
          ),
        );

  static const double viewWidth = 960;
  static const double viewHeight = 540;
  static const double hudIntervalSec = 0.1;

  static const List<Color> _palette = [
    Color(0xFF42A5F5),
    Color(0xFFFFCA28),
    Color(0xFFAB47BC),
    Color(0xFF26A69A),
    Color(0xFFFF7043),
    Color(0xFF8D6E63),
    Color(0xFFEC407A),
    Color(0xFF5C6BC0),
  ];

  final int playerCount;
  final int qualifyTarget;
  final PintaVariantConfig config;
  final ArenaDefinition arena;
  final Random _rng;

  final ValueNotifier<PintaHudData> hud = ValueNotifier(const PintaHudData());
  final List<PlayerComponent> players = [];
  final List<DummyDriver> _dummies = [];
  final Vector2 _keyboardDir = Vector2.zero();

  late final PlayerComponent localPlayer;
  late final RoundController round;
  late final JoystickComponent joystick;

  double _hudTimer = 0;

  @override
  Color backgroundColor() => const Color(0xFF1B3A1F);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    world.add(ArenaComponent(arena));

    final spawns = arena.spawnPoints(playerCount);
    for (var i = 0; i < playerCount; i++) {
      final player = PlayerComponent(
        state: PintaPlayerState(id: 'p$i', health: config.maxHealth),
        config: config,
        displayName: i == 0 ? 'Tú' : 'Bot $i',
        baseColor: _palette[i % _palette.length],
        isHuman: i == 0,
        position: spawns[i],
      );
      players.add(player);
      world.add(player);
      if (i > 0) _dummies.add(DummyDriver(player, _rng));
    }
    localPlayer = players.first;

    round = RoundController(
      mode: PintaModeController(config),
      players: [for (final p in players) p.state],
      qualifyTarget: qualifyTarget,
      rng: _rng,
    );

    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 24,
        paint: Paint()..color = const Color(0xCCFFFFFF),
      ),
      background: CircleComponent(
        radius: 60,
        paint: Paint()..color = const Color(0x55FFFFFF),
      ),
      margin: const EdgeInsets.only(left: 40, bottom: 40),
    );
    camera.viewport.add(joystick);

    camera.follow(localPlayer);
    camera.setBounds(
      Rectangle.fromLTWH(0, 0, arena.size.x, arena.size.y),
      considerViewport: true,
    );

    hud.value = PintaHudData.fromRound(round, localPlayer.state);
  }

  void jump() {
    if (round.phase == RoundPhase.playing) localPlayer.triggerJump();
  }

  void dive() {
    if (round.phase == RoundPhase.playing) localPlayer.triggerDive();
  }

  @override
  void update(double dt) {
    final playing = round.phase == RoundPhase.playing;

    if (playing) {
      localPlayer.moveInput.setFrom(
        combineInput(_keyboardDir, joystick.relativeDelta),
      );
    } else {
      localPlayer.moveInput.setZero();
    }
    for (final dummy in _dummies) {
      dummy.update(dt, playing: playing);
    }

    super.update(dt);

    // Antes de avanzar la ronda: quien cae eliminado este frame ya quedó
    // dentro de la arena.
    for (final p in players) {
      resolveArenaCollisions(p, arena);
      p.priority = p.position.y.toInt();
    }

    round.update(dt);

    if (round.phase == RoundPhase.playing) {
      detectTags(players, round);
      updateBoli(players, arena, round);
    }

    _hudTimer += dt;
    if (_hudTimer >= hudIntervalSec) {
      _hudTimer = 0;
      hud.value = PintaHudData.fromRound(round, localPlayer.state);
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    double x = 0;
    double y = 0;
    if (keysPressed.contains(LogicalKeyboardKey.keyA) ||
        keysPressed.contains(LogicalKeyboardKey.arrowLeft)) {
      x -= 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyD) ||
        keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
      x += 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyW) ||
        keysPressed.contains(LogicalKeyboardKey.arrowUp)) {
      y -= 1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown)) {
      y += 1;
    }
    _keyboardDir.setValues(x, y);

    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) jump();
      if (event.logicalKey == LogicalKeyboardKey.shiftLeft ||
          event.logicalKey == LogicalKeyboardKey.keyK) {
        dive();
      }
    }
    return KeyEventResult.handled;
  }
}
