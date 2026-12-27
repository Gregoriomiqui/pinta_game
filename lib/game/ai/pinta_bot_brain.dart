import 'dart:math';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';
import '../core/pinta_player_state.dart';
import '../physics/circle_rect.dart';
import 'bot_types.dart';

enum BotAIState {
  chase,
  flee,
  seekBoli,
  inBoli,
  rescue,
  wander,

  /// Pinta colores: ir (o quedarse) sobre el color seguro.
  seekColor,

  /// Pinta con balón: un atacante va a buscar el balón suelto.
  fetchBall,

  /// Pinta con balón: un atacante sin balón se acerca a los defensores
  /// para recibir un pase.
  support,
}

/// Cerebro de un bot: una máquina de estados que elige qué hacer y
/// steering behaviors que deciden hacia dónde moverse.
class PintaBotBrain {
  PintaBotBrain({BotPersonality? personality, Random? rng})
    : personality = personality ?? const BotPersonality(),
      _rng = rng ?? Random() {
    _decisionTimer = _rng.nextDouble() * this.personality.reactionInterval;
  }

  static const double predictionSec = 0.25;
  static const double diveMinDist = 45;
  static const double diveMaxDist = 110;
  static const double diveChanceScale = 0.15;
  static const double fleeHysteresis = 1.25;
  static const double boliTriggerFactor = 0.75;
  static const double boliDistanceFactor = 1.1;
  static const double centerBias = 0.25;
  static const double boliExitThreshold = 0.45;
  static const double wanderMargin = 120;
  static const double wanderArrive = 60;
  static const double wanderTimeoutSec = 4;
  static const double wallMargin = 65;
  static const double feelerLength = 70;
  static const double avoidWeight = 1.6;
  static const double safeColorRange = 700;
  static const double safeColorArrive = 25;
  static const double passHoldSec = 0.8;
  static const double passRange = 650;
  static const double passAdvantage = 150;
  static const double supportDistance = 110;
  static const double powerUpRange = 350;

  final BotPersonality personality;
  final Random _rng;

  BotAIState currentState = BotAIState.wander;
  double _decisionTimer = 0;
  Vector2? _wanderTarget;
  double _wanderTimer = 0;
  double _holdTimer = 0;
  BotContext _context = const BotContext();

  BotDecision update({
    required double dt,
    required Vector2 myPos,
    required PintaPlayerState myState,
    required List<BotPerceptionPlayer> others,
    required ArenaDefinition arena,
    BotContext context = const BotContext(),
  }) {
    final decision = BotDecision();
    _context = context;
    if (myState.isEliminated || myState.isFrozen) return decision;

    if (myState.hasBall) {
      _holdTimer += dt;
      if (_holdTimer >= passHoldSec) _maybePass(myPos, others, decision);
    } else {
      _holdTimer = 0;
    }

    // Un cambio de rol propio (me pintaron, entré a boli) se atiende de
    // inmediato, sin esperar el tiempo de reacción.
    final roleChanged =
        myState.isIt != (currentState == BotAIState.chase) ||
        myState.isInBoli != (currentState == BotAIState.inBoli);

    _decisionTimer -= dt;
    if (_decisionTimer <= 0 || roleChanged) {
      _decisionTimer = personality.reactionInterval;
      _evaluateState(myPos, myState, others, arena);
    }

    final desired = switch (currentState) {
      BotAIState.chase => _chase(myPos, myState, others, arena, decision, dt),
      BotAIState.flee => _flee(myPos, others, arena),
      BotAIState.seekBoli => _seekBoli(myPos, others, arena),
      BotAIState.inBoli => _inBoli(myPos, myState, others, arena),
      BotAIState.rescue => _rescue(myPos, others, arena, dt),
      BotAIState.wander => _wander(myPos, arena, dt),
      BotAIState.seekColor => _seekColor(myPos),
      BotAIState.fetchBall => _fetchBall(myPos, arena, dt),
      BotAIState.support => _support(myPos, others, arena, dt),
    };
    if (desired.length2 < 1e-6) return decision;

    final forward = desired.normalized();
    final total =
        forward +
        _avoidObstacles(myPos, forward, arena, decision) * avoidWeight;

    var dir = _slideAlongWalls(total, myPos, arena.size);
    if (dir.length2 < 1e-4) {
      // Arrinconado: escapar a lo largo de la pared en vez de quedarse quieto.
      for (final perp in [
        Vector2(-forward.y, forward.x),
        Vector2(forward.y, -forward.x),
      ]) {
        final slid = _slideAlongWalls(perp, myPos, arena.size);
        if (slid.length2 > 0.01) {
          dir = slid;
          break;
        }
      }
    }
    if (dir.length2 > 1e-4) decision.moveDirection.setFrom(dir.normalized());
    return decision;
  }

  void _evaluateState(
    Vector2 myPos,
    PintaPlayerState me,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
  ) {
    if (me.isIt) {
      currentState = BotAIState.chase;
      return;
    }
    if (me.isInBoli) {
      currentState = BotAIState.inBoli;
      return;
    }
    if (me.team == TeamId.atacantes) {
      currentState = _context.looseBall != null
          ? BotAIState.fetchBall
          : BotAIState.support;
      return;
    }
    final safe = _context.safeSpot;
    if (safe != null && myPos.distanceTo(safe) < safeColorRange) {
      currentState = BotAIState.seekColor;
      return;
    }

    final tagger = _nearest(
      myPos,
      others.where((p) => p.state.isIt && !p.state.isEliminated),
    );
    if (tagger == null) {
      currentState = _idleState(others);
      return;
    }

    final dist = myPos.distanceTo(tagger.position);
    final alreadyEscaping =
        currentState == BotAIState.flee || currentState == BotAIState.seekBoli;
    final threshold = alreadyEscaping
        ? personality.threatRadius * fleeHysteresis
        : personality.threatRadius;
    if (dist >= threshold) {
      currentState = _idleState(others);
      return;
    }

    final boliAvailable = me.boliCooldown <= 0 && arena.boliZones.isNotEmpty;
    if (boliAvailable) {
      // Una vez decidido ir al boli, no se vuelve a sortear en cada reacción.
      if (currentState == BotAIState.seekBoli) return;
      if (dist < personality.threatRadius * boliTriggerFactor) {
        final boli = _nearestBoli(myPos, arena);
        if (myPos.distanceTo(boli) < dist * boliDistanceFactor &&
            _rng.nextDouble() < personality.boliPreference) {
          currentState = BotAIState.seekBoli;
          return;
        }
      }
    }
    currentState = BotAIState.flee;
  }

  /// Sin amenaza cerca: rescatar a un congelado si hay, si no deambular.
  BotAIState _idleState(List<BotPerceptionPlayer> others) =>
      _context.canRescue && others.any(_isRescuable)
      ? BotAIState.rescue
      : BotAIState.wander;

  /// Pinta con balón: los compañeros no son presa ni amenaza.
  bool _sameTeam(PintaPlayerState me, PintaPlayerState other) =>
      me.team != TeamId.ninguno && me.team == other.team;

  Vector2 _seekColor(Vector2 myPos) {
    final safe = _context.safeSpot;
    if (safe == null) return Vector2.zero();
    final diff = safe - myPos;
    return diff.length < safeColorArrive ? Vector2.zero() : diff;
  }

  Vector2 _fetchBall(Vector2 myPos, ArenaDefinition arena, double dt) {
    final ball = _context.looseBall;
    if (ball == null) return _wander(myPos, arena, dt);
    return ball - myPos;
  }

  Vector2 _support(
    Vector2 myPos,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
    double dt,
  ) {
    final target = _nearest(myPos, others.where(_isPassTarget));
    if (target == null) return _wander(myPos, arena, dt);
    final diff = target.position - myPos;
    return diff.length < supportDistance ? Vector2.zero() : diff;
  }

  bool _isPassTarget(BotPerceptionPlayer p) =>
      p.state.team == TeamId.defensores && p.state.canBeTagged;

  /// Pasa el balón si un compañero quedó bastante más cerca de un defensor.
  void _maybePass(
    Vector2 myPos,
    List<BotPerceptionPlayer> others,
    BotDecision decision,
  ) {
    final targets = others.where(_isPassTarget).toList();
    if (targets.isEmpty) return;
    double distToTargets(Vector2 from) =>
        targets.map((t) => from.distanceTo(t.position)).reduce(min);

    BotPerceptionPlayer? best;
    var bestDist = distToTargets(myPos) - passAdvantage;
    for (final mate in others) {
      final s = mate.state;
      if (s.team != TeamId.atacantes || s.isFrozen || s.isEliminated) continue;
      if (myPos.distanceTo(mate.position) > passRange) continue;
      final d = distToTargets(mate.position);
      if (d < bestDist) {
        bestDist = d;
        best = mate;
      }
    }
    if (best == null) return;
    decision.passTarget = best.position + best.velocity * predictionSec;
    _holdTimer = 0;
  }

  bool _isRescuable(BotPerceptionPlayer p) =>
      p.state.isFrozen && !p.state.isEliminated;

  Vector2 _rescue(
    Vector2 myPos,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
    double dt,
  ) {
    final frozen = _nearest(myPos, others.where(_isRescuable));
    if (frozen == null) return _wander(myPos, arena, dt);
    return frozen.position - myPos;
  }

  Vector2 _chase(
    Vector2 myPos,
    PintaPlayerState me,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
    BotDecision decision,
    double dt,
  ) {
    final target = _nearest(
      myPos,
      others.where((p) => p.state.canBeTagged && !_sameTeam(me, p.state)),
    );
    // Nadie pintable (todos en boli o inmunes): rondar en vez de detenerse.
    if (target == null) return _wander(myPos, arena, dt);

    final dist = myPos.distanceTo(target.position);
    if (dist > diveMinDist &&
        dist < diveMaxDist &&
        _rng.nextDouble() < personality.diveChance * diveChanceScale) {
      decision.shouldDive = true;
    }
    return target.position + target.velocity * predictionSec - myPos;
  }

  Vector2 _flee(
    Vector2 myPos,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
  ) {
    final range = personality.threatRadius * 1.5;
    final sum = Vector2.zero();
    for (final p in others) {
      if (!p.state.isIt || p.state.isEliminated) continue;
      final diff = myPos - p.position;
      final distSq = diff.length2;
      if (distSq < 1e-6 || distSq >= range * range) continue;
      sum.add(diff.normalized() * (10000 / max(distSq, 1.0)));
    }

    final toCenter = _toCenter(myPos, arena);
    if (sum.length2 < 1e-12) {
      return toCenter.length2 > 0 ? toCenter : Vector2(1, 0);
    }
    return sum.normalized() + toCenter * centerBias;
  }

  Vector2 _seekBoli(
    Vector2 myPos,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
  ) {
    if (arena.boliZones.isEmpty) return _flee(myPos, others, arena);
    return _nearestBoli(myPos, arena) - myPos;
  }

  Vector2 _inBoli(
    Vector2 myPos,
    PintaPlayerState me,
    List<BotPerceptionPlayer> others,
    ArenaDefinition arena,
  ) {
    if (me.boliRemaining < boliExitThreshold) {
      return _flee(myPos, others, arena);
    }
    return Vector2.zero();
  }

  Vector2 _wander(Vector2 myPos, ArenaDefinition arena, double dt) {
    final powerUp = _context.powerUp;
    if (powerUp != null && myPos.distanceTo(powerUp) < powerUpRange) {
      return powerUp - myPos;
    }
    _wanderTimer -= dt;
    final target = _wanderTarget;
    if (target == null ||
        myPos.distanceTo(target) < wanderArrive ||
        _wanderTimer <= 0) {
      _wanderTarget = _pickWanderTarget(arena);
      _wanderTimer = wanderTimeoutSec;
    }
    return _wanderTarget! - myPos;
  }

  Vector2 _pickWanderTarget(ArenaDefinition arena) {
    final spanX = max(0.0, arena.size.x - wanderMargin * 2);
    final spanY = max(0.0, arena.size.y - wanderMargin * 2);
    late Vector2 candidate;
    for (var i = 0; i < 10; i++) {
      candidate = Vector2(
        wanderMargin + _rng.nextDouble() * spanX,
        wanderMargin + _rng.nextDouble() * spanY,
      );
      final free = arena.obstacles.every(
        (o) => resolveCircleVsRect(candidate, 40, o) == null,
      );
      if (free) break;
    }
    return candidate;
  }

  /// Sondas hacia adelante: rodea obstáculos sólidos y salta los saltables.
  Vector2 _avoidObstacles(
    Vector2 myPos,
    Vector2 forward,
    ArenaDefinition arena,
    BotDecision decision,
  ) {
    final avoid = Vector2.zero();
    for (final probeDist in [feelerLength * 0.5, feelerLength]) {
      final probe = myPos + forward * probeDist;
      for (final obs in arena.obstacles) {
        if (!obs.containsPoint(probe)) continue;
        if (obs.isJumpable) {
          decision.shouldJump = true;
          continue;
        }
        // Desvío lateral: lo que se aleja del obstáculo sin frenar de frente.
        final away = myPos - obs.center;
        final lateral = away - forward * away.dot(forward);
        final side = lateral.length2 > 1e-6
            ? lateral.normalized()
            : Vector2(-forward.y, forward.x);
        avoid.add(side * 1.5);
      }
    }
    return avoid;
  }

  /// Anula la componente que empuja contra una pared cercana.
  Vector2 _slideAlongWalls(Vector2 dir, Vector2 pos, Vector2 size) {
    final out = dir.clone();
    if (pos.x < wallMargin && out.x < 0) out.x = 0;
    if (pos.x > size.x - wallMargin && out.x > 0) out.x = 0;
    if (pos.y < wallMargin && out.y < 0) out.y = 0;
    if (pos.y > size.y - wallMargin && out.y > 0) out.y = 0;
    return out;
  }

  Vector2 _toCenter(Vector2 myPos, ArenaDefinition arena) {
    final v = arena.center - myPos;
    return v.length2 > 1e-6 ? v.normalized() : Vector2.zero();
  }

  BotPerceptionPlayer? _nearest(
    Vector2 from,
    Iterable<BotPerceptionPlayer> candidates,
  ) {
    BotPerceptionPlayer? best;
    var bestDistSq = double.infinity;
    for (final c in candidates) {
      final d = from.distanceToSquared(c.position);
      if (d < bestDistSq) {
        bestDistSq = d;
        best = c;
      }
    }
    return best;
  }

  Vector2 _nearestBoli(Vector2 from, ArenaDefinition arena) {
    var best = arena.boliZones.first.center;
    var bestDistSq = from.distanceToSquared(best);
    for (final zone in arena.boliZones.skip(1)) {
      final d = from.distanceToSquared(zone.center);
      if (d < bestDistSq) {
        bestDistSq = d;
        best = zone.center;
      }
    }
    return best;
  }
}
