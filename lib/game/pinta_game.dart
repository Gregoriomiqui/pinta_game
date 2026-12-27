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
import 'ai/bot_driver.dart';
import 'ai/bot_personalities.dart';
import 'ai/pinta_bot_brain.dart';
import 'arena/arena_definition.dart';
import 'components/arena_component.dart';
import 'components/player_component.dart';
import 'core/pinta_config.dart';
import 'core/pinta_mode_controller.dart';
import 'core/pinta_player_state.dart';
import 'core/round_controller.dart';
import 'core/tournament_controller.dart';
import 'input/input_mixer.dart';
import 'participant.dart';
import 'systems/match_systems.dart';

typedef RoundFinishedCallback = void Function(
  RoundResult result,
  Map<String, PlayerStats> stats,
);

class PintaGame extends FlameGame with KeyboardEvents {
  PintaGame({
    List<Participant>? participants,
    int playerCount = 8,
    this.qualifyTarget = 4,
    this.config = const PintaVariantConfig(variant: PintaVariant.clasica),
    ArenaDefinition? arena,
    Random? rng,
    this.onRoundFinished,
  }) : participants = participants ?? defaultParticipants(playerCount),
       arena = arena ?? ArenaDefinition.plaza(),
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

  final List<Participant> participants;
  final int qualifyTarget;
  final PintaVariantConfig config;
  final ArenaDefinition arena;
  final Random _rng;

  /// Se llama una sola vez, cuando la ronda termina.
  final RoundFinishedCallback? onRoundFinished;

  final ValueNotifier<PintaHudData> hud = ValueNotifier(const PintaHudData());
  final List<PlayerComponent> players = [];
  final List<BotDriver> _bots = [];
  final Vector2 _keyboardDir = Vector2.zero();

  /// Estadísticas de esta ronda por id de jugador.
  final Map<String, PlayerStats> roundStats = {};

  /// El jugador humano, o null si ya no participa del torneo.
  PlayerComponent? localPlayer;
  late final RoundController round;
  late final JoystickComponent joystick;
  late PlayerComponent _cameraTarget;

  double _hudTimer = 0;
  bool _reported = false;

  /// Traspasos de la pinta ocurridos en la ronda.
  int tagCount = 0;

  int get playerCount => participants.length;

  /// A quién sigue la cámara.
  PlayerComponent get cameraTarget => _cameraTarget;

  /// True si el humano no está jugando (eliminado o fuera del torneo).
  bool get isSpectating {
    final local = localPlayer;
    return local == null || local.state.isEliminated;
  }

  @override
  Color backgroundColor() => const Color(0xFF1B3A1F);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    world.add(ArenaComponent(arena));

    final spawns = arena.spawnPoints(participants.length);
    for (var i = 0; i < participants.length; i++) {
      final seed = participants[i];
      final player = PlayerComponent(
        state: PintaPlayerState(id: seed.id, health: config.maxHealth),
        config: config,
        displayName: seed.name,
        baseColor: seed.color,
        isHuman: seed.isHuman,
        position: spawns[i],
      );
      players.add(player);
      world.add(player);
      roundStats[seed.id] = PlayerStats();
      if (seed.isHuman) {
        localPlayer = player;
      } else {
        _bots.add(
          BotDriver(
            player: player,
            brain: PintaBotBrain(
              personality: BotPersonalities.pick(_rng),
              rng: Random(_rng.nextInt(1 << 31)),
            ),
          ),
        );
      }
    }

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

    _follow(localPlayer ?? players.first);
    camera.setBounds(
      Rectangle.fromLTWH(0, 0, arena.size.x, arena.size.y),
      considerViewport: true,
    );

    _refreshHud();
  }

  void jump() {
    if (round.phase == RoundPhase.playing) localPlayer?.triggerJump();
  }

  void dive() {
    if (round.phase == RoundPhase.playing) localPlayer?.triggerDive();
  }

  void spectateNext() => _spectateStep(1);

  void spectatePrevious() => _spectateStep(-1);

  void _spectateStep(int direction) {
    final start = players.indexOf(_cameraTarget);
    for (var k = 1; k <= players.length; k++) {
      final candidate = players[(start + direction * k) % players.length];
      if (!candidate.state.isEliminated) {
        _follow(candidate);
        return;
      }
    }
  }

  void _follow(PlayerComponent target) {
    _cameraTarget = target;
    camera.follow(target);
  }

  @override
  void update(double dt) {
    final playing = round.phase == RoundPhase.playing;

    final local = localPlayer;
    if (local != null) {
      if (playing) {
        local.moveInput.setFrom(
          combineInput(_keyboardDir, joystick.relativeDelta),
        );
      } else {
        local.moveInput.setZero();
      }
    }
    for (final bot in _bots) {
      bot.update(dt, playing: playing, players: players, arena: arena);
    }

    super.update(dt);

    // Antes de avanzar la ronda: quien cae eliminado este frame ya quedó
    // dentro de la arena.
    for (final p in players) {
      resolveArenaCollisions(p, arena);
      p.priority = p.position.y.toInt();
    }

    if (playing) {
      final step = dt.clamp(0.0, RoundController.maxStepSec).toDouble();
      for (final p in players) {
        if (p.state.isIt && !p.state.isEliminated) {
          roundStats[p.state.id]!.secondsAsIt += step;
        }
      }
    }

    round.update(dt);

    if (round.phase == RoundPhase.playing) {
      final tags = detectTags(players, round);
      tagCount += tags.length;
      for (final (a, b) in tags) {
        // Tras el traspaso, quien pintó es el que ya no la lleva.
        final tagger = a.state.isIt ? b : a;
        roundStats[tagger.state.id]!.tagsGiven++;
      }
      updateBoli(players, arena, round);
    }

    if (isSpectating && _cameraTarget.state.isEliminated) spectateNext();

    if (round.phase == RoundPhase.finished && !_reported) {
      _reported = true;
      _refreshHud();
      onRoundFinished?.call(round.result!, roundStats);
    }

    _hudTimer += dt;
    if (_hudTimer >= hudIntervalSec) {
      _hudTimer = 0;
      _refreshHud();
    }
  }

  void _refreshHud() {
    hud.value = PintaHudData.fromRound(
      round,
      localPlayer?.state,
      spectatingName: isSpectating ? _cameraTarget.displayName : null,
    );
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
      if (isSpectating) {
        if (event.logicalKey == LogicalKeyboardKey.keyQ) spectatePrevious();
        if (event.logicalKey == LogicalKeyboardKey.keyE) spectateNext();
      }
    }
    return KeyEventResult.handled;
  }
}
