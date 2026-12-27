import 'dart:math';

import 'pinta_player_state.dart';

/// Power-ups que aparecen en la arena.
enum PowerUpType {
  /// Corre ×1.5 por 5 s.
  speedBoost,

  /// Absorbe un toque o dura 10 s, lo que pase primero.
  shield,

  /// Trampa: quien la pisa corre ×0.5 por 4 s.
  slowTrap,
}

const double speedBoostMultiplier = 1.5;
const double speedBoostSec = 5;
const double slowTrapMultiplier = 0.5;
const double slowTrapSec = 4;
const double shieldSec = 10;

/// Inmunidad que deja el escudo al romperse.
const double shieldBreakImmunitySec = 1.5;

/// Aplica el power-up a [p]. Un efecto de velocidad reemplaza al anterior.
void applyPowerUp(PintaPlayerState p, PowerUpType type) {
  switch (type) {
    case PowerUpType.speedBoost:
      p
        ..speedModifier = speedBoostMultiplier
        ..speedEffectTimer = speedBoostSec;
    case PowerUpType.slowTrap:
      p
        ..speedModifier = slowTrapMultiplier
        ..speedEffectTimer = slowTrapSec;
    case PowerUpType.shield:
      p
        ..hasShield = true
        ..shieldTimer = shieldSec;
  }
}

/// Descuenta la duración de los efectos activos.
void tickPowerUps(PintaPlayerState p, double dt) {
  if (p.speedEffectTimer > 0) {
    p.speedEffectTimer = max(0.0, p.speedEffectTimer - dt);
    if (p.speedEffectTimer == 0) p.speedModifier = 1;
  }
  if (p.hasShield) {
    p.shieldTimer = max(0.0, p.shieldTimer - dt);
    if (p.shieldTimer == 0) p.hasShield = false;
  }
}

/// Si [target] tiene escudo, lo gasta en vez de recibir la pinta y queda
/// inmune un momento. Devuelve true si el escudo absorbió el toque.
bool absorbWithShield(PintaPlayerState target) {
  if (!target.hasShield) return false;
  target
    ..hasShield = false
    ..shieldTimer = 0
    ..immunityTimer = max(target.immunityTimer, shieldBreakImmunitySec);
  return true;
}

/// Quita todos los efectos (fin de ronda, eliminación).
void clearPowerUps(PintaPlayerState p) {
  p
    ..speedModifier = 1
    ..speedEffectTimer = 0
    ..hasShield = false
    ..shieldTimer = 0;
}
