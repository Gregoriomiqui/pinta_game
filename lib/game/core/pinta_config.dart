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
    this.unfreezeImmunitySec = 1.5,
  });

  /// Valores de cada variante para jugar el torneo.
  factory PintaVariantConfig.preset(PintaVariant variant) => switch (variant) {
    PintaVariant.mitosis => PintaVariantConfig(
      variant: variant,
      drainHealthWhileIt: false,
    ),
    PintaVariant.parkour => PintaVariantConfig(
      variant: variant,
      roundDurationSec: 45,
    ),
    PintaVariant.congelada => PintaVariantConfig(
      variant: variant,
      roundDurationSec: 60,
      drainHealthWhileIt: false,
    ),
    PintaVariant.balonEquipos => PintaVariantConfig(
      variant: variant,
      roundDurationSec: 60,
      drainHealthWhileIt: false,
      // Quien lleva el balón corre un poco más lento: conviene pasarlo.
      taggerSpeedMultiplier: 0.9,
    ),
    _ => PintaVariantConfig(variant: variant),
  };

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

  /// Pinta congelada: inmunidad de quien acaba de ser descongelado.
  final double unfreezeImmunitySec;
}

/// Variantes que el torneo puede sortear.
const List<PintaVariant> playableVariants = PintaVariant.values;

/// Un perseguidor por cada 5 a 6 jugadores vivos, mínimo 1.
int taggerCountFor(int alivePlayers) => max(1, (alivePlayers / 5.5).round());
