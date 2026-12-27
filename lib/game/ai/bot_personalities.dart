import 'dart:math';

import 'bot_types.dart';

/// Personalidades predefinidas para que los bots no jueguen todos igual.
abstract final class BotPersonalities {
  /// Ve el peligro de lejos y prefiere refugiarse.
  static const cauto = BotPersonality(
    threatRadius: 380,
    diveChance: 0.4,
    boliPreference: 0.8,
    reactionInterval: 0.2,
  );

  /// Reacciona rápido, se arriesga y se lanza seguido.
  static const agresivo = BotPersonality(
    threatRadius: 280,
    diveChance: 0.9,
    boliPreference: 0.2,
    reactionInterval: 0.12,
  );

  /// Siempre que puede corre al boli.
  static const bolero = BotPersonality(
    threatRadius: 320,
    diveChance: 0.6,
    boliPreference: 1.0,
    reactionInterval: 0.15,
  );

  /// Se da cuenta tarde de que lo vienen persiguiendo.
  static const distraido = BotPersonality(
    threatRadius: 220,
    diveChance: 0.5,
    boliPreference: 0.4,
    reactionInterval: 0.35,
  );

  static const List<BotPersonality> all = [cauto, agresivo, bolero, distraido];

  static BotPersonality pick(Random rng) => all[rng.nextInt(all.length)];
}
