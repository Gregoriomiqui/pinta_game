import '../pinta_mode_controller.dart';
import '../pinta_player_state.dart';

/// Pinta mitosis (o en cadena): quien es pintado se suma a perseguir y
/// nadie se libra. Clasifican los últimos sin pintar.
class MitosisMode extends PintaModeController {
  const MitosisMode(super.config);

  @override
  int taggerCount(int alivePlayers) => 1;

  @override
  bool applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isIt = true;
    target.isInBoli = false;
    target.boliRemaining = 0;
    return true;
  }

  @override
  bool isSurvivor(PintaPlayerState p) => !p.isEliminated && !p.isIt;
}
