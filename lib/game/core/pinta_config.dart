import 'dart:math';

enum PintaVariant {
  clasica,
  mitosis,
  colores,
  balonEquipos,
  parkour,
  congelada,
}

class PintaVariantConfig {
  const PintaVariantConfig({
    required this.variant,
    this.roundDurationSec = 75,
    this.countdownSec = 3,
    this.immunityAfterTagSec = 3.0,
    this.boliMaxDurationSec = 3.0,
    this.boliCooldownSec = 10.0,
    this.taggerSpeedMultiplier = 1.07,
    this.escapeBoostMultiplier = 1.15,
    this.drainHealthWhileIt = true,
    this.healthDrainPerSec = 5.0,
    this.maxHealth = 100,
  });

  final PintaVariant variant;
  final double roundDurationSec;
  final double countdownSec;
  final double immunityAfterTagSec;
  final double boliMaxDurationSec;
  final double boliCooldownSec;
  final double taggerSpeedMultiplier;
  final double escapeBoostMultiplier;
  final bool drainHealthWhileIt;
  final double healthDrainPerSec;
  final double maxHealth;
}

/// Un perseguidor por cada 5 a 6 jugadores vivos, mínimo 1.
int taggerCountFor(int alivePlayers) => max(1, (alivePlayers / 5.5).round());
