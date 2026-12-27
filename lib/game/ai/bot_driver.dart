import 'package:flame/components.dart';

import '../arena/arena_definition.dart';
import '../components/player_component.dart';
import 'bot_types.dart';
import 'pinta_bot_brain.dart';

/// Conecta un [PintaBotBrain] con su [PlayerComponent]: arma lo que el bot
/// percibe y aplica su decisión.
class BotDriver {
  BotDriver({required this.player, required this.brain});

  final PlayerComponent player;
  final PintaBotBrain brain;

  void update(
    double dt, {
    required bool playing,
    required List<PlayerComponent> players,
    required ArenaDefinition arena,
    BotContext context = const BotContext(),
    void Function(PlayerComponent passer, Vector2 target)? onPass,
  }) {
    if (!playing || player.state.isEliminated) {
      player.moveInput.setZero();
      return;
    }

    final others = [
      for (final p in players)
        if (!identical(p, player) && !p.state.isEliminated)
          BotPerceptionPlayer(p.position, p.velocity, p.state),
    ];

    final decision = brain.update(
      dt: dt,
      myPos: player.position,
      myState: player.state,
      others: others,
      arena: arena,
      context: context,
    );

    player.moveInput.setFrom(decision.moveDirection);
    if (decision.shouldJump) player.triggerJump();
    final pass = decision.passTarget;
    if (pass != null && onPass != null) {
      onPass(player, pass);
    } else if (decision.shouldDive) {
      player.triggerDive();
    }
  }
}
