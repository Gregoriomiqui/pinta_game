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
import 'audio/sound_manager.dart';
import 'ai/bot_personalities.dart';
import 'ai/bot_types.dart';
import 'ai/pinta_bot_brain.dart';
import 'arena/arena_definition.dart';
import 'arena/color_tile_grid.dart';
import 'components/arena_component.dart';
import 'components/ball_component.dart';
import 'components/collectible_component.dart';
import 'components/player_component.dart';
import 'core/pinta_config.dart';
import 'core/pinta_mode_controller.dart';
import 'core/pinta_player_state.dart';
import 'core/power_ups.dart';
import 'core/round_controller.dart';
import 'core/tournament_controller.dart';
import 'input/input_mixer.dart';
import 'participant.dart';
import 'effects/vfx_factory.dart';
import 'systems/collectible_spawner.dart';
import 'systems/match_systems.dart';
import 'systems/push_system.dart';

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
    SoundManager? sound,
    this.powerUpsEnabled = true,
  }) : participants = participants ?? defaultParticipants(playerCount),
       arena = arena ?? ArenaDefinition.forVariant(config.variant),
       _rng = rng ?? Random(),
       sound = sound ?? SoundManager(backend: const SilentAudioBackend()),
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

  final SoundManager sound;

  /// Si aparecen power-ups en la arena.
  final bool powerUpsEnabled;

  late final VfxFactory vfx = VfxFactory(rng: Random(_rng.nextInt(1 << 31)));
  CollectibleSpawner? _spawner;

  /// Power-ups que están en el suelo.
  final List<CollectibleComponent> collectibles = [];

  /// Power-ups que aparecieron en la ronda.
  int powerUpsSpawned = 0;

  /// Pone un power-up en el suelo.
  void dropCollectible(CollectibleSpot spot) {
    final c = CollectibleComponent(spot);
    collectibles.add(c);
    powerUpsSpawned++;
    world.add(c);
  }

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

  /// Pinta colores: las baldosas del piso. Null en otras variantes.
  ColorTileGrid? colorGrid;

  /// Pinta con balón: el balón. Null en otras variantes.
  BallComponent? ball;

  double _hudTimer = 0;
  bool _reported = false;

  /// Pintas ocurridas en la ronda (no cuenta los rescates).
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
      mode: PintaModeController.forVariant(config),
      players: [for (final p in players) p.state],
      qualifyTarget: qualifyTarget,
      rng: _rng,
    );

    final cycle = round.mode.colorCycle;
    if (cycle != null) {
      colorGrid = ColorTileGrid.random(
        arena.size,
        Random(_rng.nextInt(1 << 31)),
      );
    }
    world.add(ArenaComponent(arena, grid: colorGrid, cycle: cycle));

    if (config.variant == PintaVariant.balonEquipos) {
      final b = BallComponent(position: arena.center);
      for (final p in players) {
        if (p.state.hasBall) b.giveTo(p);
      }
      ball = b;
      world.add(b);
    }

    if (powerUpsEnabled) {
      _spawner = CollectibleSpawner(
        arena: arena,
        rng: Random(_rng.nextInt(1 << 31)),
      );
    }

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
    if (round.phase != RoundPhase.playing) return;
    if (localPlayer?.triggerJump() ?? false) sound.play(GameSound.jump);
  }

  /// Dive, o pase si el humano lleva el balón.
  void dive() {
    final local = localPlayer;
    if (round.phase != RoundPhase.playing || local == null) return;
    if (local.state.hasBall && ball != null) {
      final aim = local.moveInput.length2 > 0.0001
          ? local.moveInput
          : local.facing;
      passBall(
        local,
        aimPass(local.position, aim, [
          for (final p in players)
            if (!identical(p, local) && _isReceiver(p)) p.position,
        ]),
      );
      return;
    }
    if (local.triggerDive()) sound.play(GameSound.dive);
  }

  /// Pinta con balón: [passer] lanza el balón hacia [target].
  void passBall(PlayerComponent passer, Vector2 target) {
    final b = ball;
    if (b == null || !identical(b.carrier, passer)) return;
    final from = b.position.clone();
    b.passTowards(target);
    passer.state.hasBall = false;
    world.add(vfx.passBurst(from, b.velocity));
    sound.play(GameSound.pass);
  }

  bool _isReceiver(PlayerComponent p) =>
      p.state.team == TeamId.atacantes &&
      !p.state.isEliminated &&
      !p.state.isFrozen;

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
    final canRescue = config.variant == PintaVariant.congelada;
    final cycle = round.mode.colorCycle;
    final grid = colorGrid;
    final b = ball;
    final looseBall = b != null && b.isLoose ? b.position : null;
    final helpful = [
      for (final c in collectibles)
        if (c.type != PowerUpType.slowTrap) c.position,
    ];
    for (final bot in _bots) {
      final safeSpot = grid != null && cycle != null
          ? grid.nearestTileCenter(bot.player.position, cycle.current)
          : null;
      bot.update(
        dt,
        playing: playing,
        players: players,
        arena: arena,
        context: BotContext(
          canRescue: canRescue,
          safeSpot: safeSpot,
          looseBall: looseBall,
          powerUp: _nearest(bot.player.position, helpful),
        ),
        onPass: passBall,
      );
    }

    super.update(dt);
    sound.update(dt);

    if (playing) applyDiveKnockback(players);
    separatePlayers(players);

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
      b?.step(step, players, arena);
    }
    if (b != null) b.priority = b.position.y.toInt() + 1;

    round.update(dt);
    updateSafeColors(players, grid, cycle);

    if (round.phase == RoundPhase.playing) {
      final shielded = {
        for (final p in players)
          if (p.state.hasShield) p,
      };
      for (final contact in detectTags(players, round)) {
        final at = contact.target.position;
        if (!contact.isTag) {
          world.add(vfx.pickupSparkle(at, const Color(0xFFB3E5FC)));
          continue;
        }
        tagCount++;
        roundStats[contact.actor.state.id]!.tagsGiven++;
        world.add(vfx.tagBurst(at, const Color(0xFFE53935)));
        sound.play(GameSound.tag);
      }
      // Escudos que se rompieron con un toque (no por tiempo).
      for (final p in shielded) {
        if (!p.state.hasShield && p.state.immunityTimer > 0) {
          world.add(vfx.tagBurst(p.position, powerUpColor(PowerUpType.shield)));
          sound.play(GameSound.tag, volumeScale: 0.5);
        }
      }

      final wasInBoli = local?.state.isInBoli ?? false;
      updateBoli(players, arena, round);
      if (!wasInBoli && (local?.state.isInBoli ?? false)) {
        sound.play(GameSound.boli);
      }

      _updateCollectibles(dt.clamp(0.0, RoundController.maxStepSec).toDouble());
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

  void _updateCollectibles(double dt) {
    final spawner = _spawner;
    if (spawner == null) return;

    final spot = spawner.update(dt, [for (final c in collectibles) c.spot]);
    if (spot != null) dropCollectible(spot);

    const reachSq =
        CollectibleComponent.pickupRadius * CollectibleComponent.pickupRadius;
    for (final c in List.of(collectibles)) {
      for (final p in players) {
        final s = p.state;
        if (s.isEliminated || s.isFrozen) continue;
        if (p.zHeight > maxTagHeightGap) continue;
        if (p.position.distanceToSquared(c.position) > reachSq) continue;

        applyPowerUp(s, c.type);
        collectibles.remove(c);
        c.removeFromParent();
        world.add(vfx.pickupSparkle(c.position, powerUpColor(c.type)));
        sound.play(GameSound.pickup);
        break;
      }
    }
  }

  static Vector2? _nearest(Vector2 from, List<Vector2> points) {
    Vector2? best;
    var bestDistSq = double.infinity;
    for (final p in points) {
      final d = from.distanceToSquared(p);
      if (d < bestDistSq) {
        bestDistSq = d;
        best = p;
      }
    }
    return best;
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
