import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart' show TextStyle, FontWeight;

import '../core/pinta_config.dart';
import '../core/pinta_player_state.dart';

class PlayerComponent extends PositionComponent {
  PlayerComponent({
    required this.state,
    required this.config,
    required this.displayName,
    required this.baseColor,
    this.isHuman = false,
    super.position,
  }) : super(size: Vector2.all(42), anchor: Anchor.center);

  static const double baseSpeed = 260;
  static const double bodyRadius = 19;
  static const double jumpVelocity = 320;
  static const double gravity = 980;
  static const double diveDurationSec = 0.28;
  static const double diveCooldownSec = 1.6;
  static const double diveSpeedFactor = 1.9;
  static const double knockbackSpeed = 420;
  static const double knockbackSec = 0.2;

  static const Color _itColor = Color(0xFFE53935);
  static const Color _itRingColor = Color(0x73FF5252);
  static const Color _safeRingColor = Color(0x9940C4FF);
  static const Color _attackerRingColor = Color(0xCCFB8C00);
  static const Color _defenderRingColor = Color(0xCC66BB6A);
  static const Color _shieldFill = Color(0x3329B6F6);
  static const Color _shieldEdge = Color(0xCC29B6F6);
  static const Color _boostColor = Color(0xCCFFB300);
  static const Color _slowColor = Color(0xCC6D4C41);
  static const Color _frozenColor = Color(0xFFB3E5FC);
  static const Color _frozenRingColor = Color(0xFFE1F5FE);
  static const Color _shadowColor = Color(0x40000000);
  static const Color _footColor = Color(0xDD000000);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _black = Color(0xFF000000);

  final PintaPlayerState state;
  final PintaVariantConfig config;
  final String displayName;
  final Color baseColor;
  final bool isHuman;

  /// Dirección deseada. La escribe el input del humano o el driver del bot.
  final Vector2 moveInput = Vector2.zero();
  final Vector2 velocity = Vector2.zero();

  /// Altura simulada sobre el suelo (eje Z).
  double zHeight = 0;

  double _zVelocity = 0;
  double _diveTimer = 0;
  double _diveCooldown = 0;
  final Vector2 _diveDir = Vector2(1, 0);
  bool _diveHit = false;
  double _knockTimer = 0;
  final Vector2 _knockVelocity = Vector2.zero();
  final Vector2 _facing = Vector2(1, 0);

  double _walkPhase = 0;
  double _scaleX = 1;
  double _scaleY = 1;
  double _blinkClock = 0;
  bool _wasInAir = false;

  late final TextPaint _namePaint = TextPaint(
    style: TextStyle(
      color: isHuman ? const Color(0xFFFFEB3B) : _white,
      fontSize: 12,
      fontWeight: FontWeight.bold,
    ),
  );

  /// Hacia dónde mira (magnitud 1).
  Vector2 get facing => _facing;

  bool get isAirborne => zHeight > 0;
  bool get isDiving => _diveTimer > 0;
  bool get isKnockedBack => _knockTimer > 0;

  /// True si está en un dive que todavía no empujó a nadie.
  bool get canKnockBack =>
      isDiving && !_diveHit && !state.isEliminated && !state.isFrozen;

  void markDiveHit() => _diveHit = true;

  /// Empujón hacia [direction] (magnitud 1). Corta el dive en curso.
  void applyKnockback(Vector2 direction) {
    if (state.isEliminated || state.isFrozen) return;
    _knockVelocity
      ..setFrom(direction)
      ..scale(knockbackSpeed);
    _knockTimer = knockbackSec;
    _diveTimer = 0;
    _scaleX = 0.8;
    _scaleY = 1.2;
  }

  double get speedMultiplier =>
      state.speedModifier *
      (state.isIt ? config.taggerSpeedMultiplier : 1.0) *
      (state.immunityTimer > 0 ? config.escapeBoostMultiplier : 1.0);

  bool triggerJump() {
    if (state.isEliminated || state.isFrozen || isAirborne) return false;
    _zVelocity = jumpVelocity;
    _scaleX = 0.80;
    _scaleY = 1.25;
    return true;
  }

  bool triggerDive() {
    if (state.isEliminated ||
        state.isFrozen ||
        _diveCooldown > 0 ||
        _knockTimer > 0) {
      return false;
    }
    if (moveInput.length2 > 0.0001) {
      _diveDir
        ..setFrom(moveInput)
        ..normalize();
    } else {
      _diveDir.setFrom(_facing);
    }
    _diveTimer = diveDurationSec;
    _diveCooldown = diveCooldownSec;
    _diveHit = false;
    _scaleX = 1.32;
    _scaleY = 0.72;
    return true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (state.isEliminated) {
      velocity.setZero();
      return;
    }
    if (state.isFrozen) {
      velocity.setZero();
      _knockTimer = 0;
      zHeight = 0;
      _zVelocity = 0;
      _diveTimer = 0;
      _walkPhase = 0;
      return;
    }

    _blinkClock += dt;
    if (_diveCooldown > 0) _diveCooldown = max(0.0, _diveCooldown - dt);

    _updateJump(dt);
    _updateSquash(dt);

    if (_knockTimer > 0) {
      // El empujón se apaga a medida que pasa el tiempo.
      final t = _knockTimer / knockbackSec;
      _knockTimer = max(0.0, _knockTimer - dt);
      velocity
        ..setFrom(_knockVelocity)
        ..scale(t);
    } else if (_diveTimer > 0) {
      _diveTimer -= dt;
      velocity
        ..setFrom(_diveDir)
        ..scale(baseSpeed * diveSpeedFactor);
    } else if (moveInput.length2 > 0.0001) {
      velocity
        ..setFrom(moveInput)
        ..normalize()
        ..scale(baseSpeed * speedMultiplier);
    } else {
      velocity.setZero();
    }

    position += velocity * dt;

    final speed = velocity.length;
    if (speed > 10) {
      _walkPhase += dt * (speed / 24);
      _facing
        ..setFrom(velocity)
        ..normalize();
    } else {
      _walkPhase = 0;
    }
  }

  void _updateJump(double dt) {
    if (zHeight > 0 || _zVelocity > 0) {
      zHeight += _zVelocity * dt;
      _zVelocity -= gravity * dt;
      if (zHeight <= 0) {
        zHeight = 0;
        _zVelocity = 0;
      }
    }
    if (_wasInAir && zHeight == 0) {
      _scaleX = 1.25;
      _scaleY = 0.78;
    }
    _wasInAir = zHeight > 0;
  }

  void _updateSquash(double dt) {
    final t = (10 * dt).clamp(0.0, 1.0);
    _scaleX += (1 - _scaleX) * t;
    _scaleY += (1 - _scaleY) * t;
  }

  @override
  void render(Canvas canvas) {
    if (state.isEliminated) return;

    final center = Offset(size.x / 2, size.y / 2);

    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 14),
        width: bodyRadius * 1.8,
        height: bodyRadius * 0.8,
      ),
      Paint()..color = _shadowColor,
    );

    if (state.isFrozen) {
      _drawRing(canvas, center, bodyRadius + 7, _frozenRingColor, 4);
    } else if (state.isIt) {
      _drawRing(canvas, center, bodyRadius + 7, _itRingColor, 4);
    } else if (state.isInBoli ||
        state.isOnSafeColor ||
        state.immunityTimer > 0) {
      _drawRing(canvas, center, bodyRadius + 6, _safeRingColor, 3);
    } else if (state.team == TeamId.atacantes) {
      _drawRing(canvas, center, bodyRadius + 5, _attackerRingColor, 3);
    } else if (state.team == TeamId.defensores) {
      _drawRing(canvas, center, bodyRadius + 5, _defenderRingColor, 3);
    }

    // Parpadeo mientras dura la inmunidad anti-devolución.
    final blinkOff =
        state.immunityTimer > 0 && (_blinkClock * 10).floor().isOdd;
    final alpha = blinkOff ? 0.35 : 1.0;
    final bodyColor =
        (state.isFrozen
                ? _frozenColor
                : state.isIt
                ? _itColor
                : baseColor)
            .withValues(alpha: alpha);

    final stride = sin(_walkPhase) * 6;

    canvas.save();
    canvas.translate(center.dx, center.dy - zHeight * 0.4);
    canvas.scale(_scaleX, _scaleY);

    final footPaint = Paint()..color = _footColor;
    canvas.drawCircle(
      Offset(-7, bodyRadius * 0.85 + stride * 0.5),
      5,
      footPaint,
    );
    canvas.drawCircle(
      Offset(7, bodyRadius * 0.85 - stride * 0.5),
      5,
      footPaint,
    );

    final bodyPaint = Paint()..color = bodyColor;
    canvas.drawCircle(Offset.zero, bodyRadius, bodyPaint);
    canvas.drawCircle(Offset(-bodyRadius - 2, -stride * 0.6), 5.5, bodyPaint);
    canvas.drawCircle(Offset(bodyRadius + 2, stride * 0.6), 5.5, bodyPaint);

    final eye = Offset(_facing.x * 6, _facing.y * 4);
    final eyeWhite = Paint()..color = _white;
    final pupil = Paint()..color = _black;
    canvas.drawCircle(eye + const Offset(-5, -4), 4, eyeWhite);
    canvas.drawCircle(eye + const Offset(5, -4), 4, eyeWhite);
    canvas.drawCircle(eye + const Offset(-4.5, -4), 2, pupil);
    canvas.drawCircle(eye + const Offset(5.5, -4), 2, pupil);

    canvas.restore();

    _renderPowerUps(canvas, center);

    _namePaint.render(
      canvas,
      displayName,
      Vector2(size.x / 2, -6 - zHeight * 0.4),
      anchor: Anchor.bottomCenter,
    );
  }

  void _renderPowerUps(Canvas canvas, Offset center) {
    final lifted = center - Offset(0, zHeight * 0.4);
    if (state.hasShield) {
      // Burbuja; parpadea en el último segundo.
      final fading = state.shieldTimer < 1 && (_blinkClock * 8).floor().isOdd;
      if (!fading) {
        canvas.drawCircle(
          lifted,
          bodyRadius + 10,
          Paint()..color = _shieldFill,
        );
        _drawRing(canvas, lifted, bodyRadius + 10, _shieldEdge, 2);
      }
    }
    if (state.speedModifier != 1 && state.speedEffectTimer > 0) {
      final boosted = state.speedModifier > 1;
      final paint = Paint()
        ..color = boosted ? _boostColor : _slowColor
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      // Rayitas detrás del jugador (turbo) o gotas a los pies (lento).
      if (boosted && velocity.length2 > 100) {
        final back = Offset(-_facing.x, -_facing.y);
        final side = Offset(-_facing.y, _facing.x);
        for (final k in [-1.0, 0.0, 1.0]) {
          final start = lifted + back * (bodyRadius + 4) + side * (k * 8);
          canvas.drawLine(start, start + back * 12, paint);
        }
      } else if (!boosted) {
        for (final dx in [-12.0, 0.0, 12.0]) {
          canvas.drawCircle(center + Offset(dx, bodyRadius + 2), 3, paint);
        }
      }
    }
  }

  void _drawRing(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double width,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }
}
