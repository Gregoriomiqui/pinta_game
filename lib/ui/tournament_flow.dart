import 'dart:async';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../game/audio/sound_manager.dart';
import '../game/core/pinta_config.dart';
import '../game/core/round_controller.dart';
import '../game/core/tournament_controller.dart';
import '../game/participant.dart';
import '../game/pinta_game.dart';
import 'hud/pinta_hud_overlay.dart';
import 'screens/home_screen.dart';
import 'screens/mode_roulette_overlay.dart';
import 'screens/round_result_overlay.dart';
import 'screens/round_summary.dart';

enum FlowPhase { home, roulette, playing, result, summary }

PintaVariantConfig defaultConfigFor(PintaVariant variant) =>
    PintaVariantConfig.preset(variant);

/// Bucle completo de partida: inicio → ruleta → ronda → resultado → ... →
/// podio → inicio.
class TournamentFlow extends StatefulWidget {
  const TournamentFlow({
    super.key,
    this.participantCount = 16,
    this.configFor = defaultConfigFor,
    this.resultDelay = const Duration(seconds: 2),
    this.rng,
    this.sound,
  });

  final int participantCount;
  final PintaVariantConfig Function(PintaVariant variant) configFor;

  /// Pausa entre el fin de la ronda y la pantalla de resultados.
  final Duration resultDelay;
  final Random? rng;

  /// Sonidos de las rondas. Null: sin sonido ni botón para silenciar.
  final SoundManager? sound;

  @override
  State<TournamentFlow> createState() => _TournamentFlowState();
}

class _TournamentFlowState extends State<TournamentFlow> {
  late final Random _rng = widget.rng ?? Random();

  FlowPhase _phase = FlowPhase.home;
  List<Participant> _participants = const [];
  TournamentController? _tournament;
  PintaVariant _variant = PintaVariant.clasica;
  PintaGame? _game;
  RoundResult? _lastResult;
  int _roundKey = 0;
  Timer? _resultTimer;

  FlowPhase get phase => _phase;

  @override
  void dispose() {
    _resultTimer?.cancel();
    super.dispose();
  }

  void _startTournament() {
    if (_phase != FlowPhase.home) return;
    _participants = defaultParticipants(widget.participantCount);
    _tournament = TournamentController(
      playerIds: [for (final p in _participants) p.id],
      variantPool: playableVariants,
      rng: Random(_rng.nextInt(1 << 31)),
    );
    _toRoulette();
  }

  void _toRoulette() {
    setState(() {
      _variant = _tournament!.pickVariant();
      _game = null;
      _phase = FlowPhase.roulette;
    });
  }

  void _startRound(PintaVariant variant) {
    if (_phase != FlowPhase.roulette) return;
    final t = _tournament!;
    setState(() {
      _roundKey++;
      _game = PintaGame(
        participants: [
          for (final p in _participants)
            if (t.isAlive(p.id)) p,
        ],
        qualifyTarget: t.qualifyTarget,
        config: widget.configFor(variant),
        rng: Random(_rng.nextInt(1 << 31)),
        onRoundFinished: _onRoundFinished,
        sound: widget.sound,
      );
      _phase = FlowPhase.playing;
    });
  }

  void _onRoundFinished(RoundResult result, Map<String, PlayerStats> stats) {
    final t = _tournament!;
    t.applyResult(result);
    t.addStats(stats);
    _lastResult = result;
    _resultTimer?.cancel();
    _resultTimer = Timer(widget.resultDelay, () {
      if (mounted && _phase == FlowPhase.playing) {
        setState(() => _phase = FlowPhase.result);
      }
    });
  }

  void _next() {
    if (_phase != FlowPhase.result) return;
    if (_tournament!.isOver) {
      setState(() {
        _game = null;
        _phase = FlowPhase.summary;
      });
    } else {
      _toRoulette();
    }
  }

  void _goHome() {
    _resultTimer?.cancel();
    setState(() {
      _game = null;
      _tournament = null;
      _phase = FlowPhase.home;
    });
  }

  void _toggleSound() {
    final s = widget.sound!;
    setState(() => s.enabled = !s.enabled);
  }

  Participant _byId(String id) => _participants.firstWhere((p) => p.id == id);

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      FlowPhase.home => HomeScreen(
        onPlay: _startTournament,
        soundOn: widget.sound?.enabled ?? false,
        onToggleSound: widget.sound == null ? null : _toggleSound,
      ),
      FlowPhase.roulette => ModeRouletteOverlay(
        key: ValueKey('roulette_${_tournament!.roundNumber}'),
        title:
            'Ronda ${_tournament!.roundNumber} de '
            '${_tournament!.totalRounds}',
        selected: _variant,
        onSelected: _startRound,
      ),
      FlowPhase.playing || FlowPhase.result => Stack(
        children: [
          Positioned.fill(child: _buildGame(_game!)),
          if (_phase == FlowPhase.result)
            Positioned.fill(child: _buildResult()),
        ],
      ),
      FlowPhase.summary => _buildSummary(),
    };
  }

  Widget _buildGame(PintaGame game) {
    return GameWidget<PintaGame>(
      key: ValueKey('round_$_roundKey'),
      game: game,
      overlayBuilderMap: {
        'hud': (context, game) => PintaHudOverlay(
          hud: game.hud,
          onJump: game.jump,
          onDive: game.dive,
          onSpectatePrevious: game.spectatePrevious,
          onSpectateNext: game.spectateNext,
        ),
      },
      initialActiveOverlays: const ['hud'],
    );
  }

  Widget _buildResult() {
    final t = _tournament!;
    final result = _lastResult!;
    final humanIn = t.isAlive(humanId);
    final humanPlayedRound =
        result.qualifiedIds.contains(humanId) ||
        result.eliminatedIds.contains(humanId);

    final String headline;
    if (t.isOver) {
      headline = t.winnerId == humanId ? '¡GANASTE!' : '¡Tenemos ganador!';
    } else if (humanIn) {
      headline = '¡CLASIFICASTE!';
    } else if (humanPlayedRound) {
      headline = 'QUEDASTE FUERA';
    } else {
      headline = 'Clasificados';
    }

    final String primaryLabel;
    if (t.isOver) {
      primaryLabel = 'Ver podio';
    } else if (humanIn) {
      primaryLabel = 'Siguiente ronda';
    } else {
      primaryLabel = 'Seguir mirando';
    }

    return RoundResultOverlay(
      roundNumber: t.roundIndex,
      headline: headline,
      qualified: [for (final id in result.qualifiedIds) _byId(id)],
      eliminated: [for (final id in result.eliminatedIds) _byId(id)],
      primaryLabel: primaryLabel,
      onPrimary: _next,
      secondaryLabel: !humanIn && !t.isOver ? 'Volver al inicio' : null,
      onSecondary: !humanIn && !t.isOver ? _goHome : null,
    );
  }

  Widget _buildSummary() {
    final t = _tournament!;
    return TournamentSummaryScreen(
      podium: [for (final id in t.ranking.take(3)) _byId(id)],
      humanPlacement: t.placementOf(humanId),
      totalPlayers: _participants.length,
      humanStats: t.statsFor(humanId),
      onHome: _goHome,
    );
  }
}
