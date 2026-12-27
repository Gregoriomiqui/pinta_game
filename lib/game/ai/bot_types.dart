import 'package:flame/components.dart';

import '../core/pinta_player_state.dart';

/// Rasgos que hacen que cada bot juegue distinto.
class BotPersonality {
  const BotPersonality({
    this.threatRadius = 320,
    this.diveChance = 0.65,
    this.boliPreference = 0.5,
    this.reactionInterval = 0.15,
  });

  /// Distancia a la que un perseguidor se considera una amenaza.
  final double threatRadius;

  /// 0..1: qué tan seguido intenta un dive cuando persigue a corta distancia.
  final double diveChance;

  /// 0..1: probabilidad de correr al boli en vez de huir.
  final double boliPreference;

  /// Segundos entre reevaluaciones del estado.
  final double reactionInterval;
}

/// Lo que el bot quiere hacer este frame.
class BotDecision {
  /// Dirección deseada (magnitud 1) o cero para quedarse quieto.
  final Vector2 moveDirection = Vector2.zero();
  bool shouldDive = false;
  bool shouldJump = false;
}

/// Lo que un bot sabe de otro jugador.
class BotPerceptionPlayer {
  const BotPerceptionPlayer(this.position, this.velocity, this.state);

  final Vector2 position;
  final Vector2 velocity;
  final PintaPlayerState state;
}
