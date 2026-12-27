import 'dart:math';

import '../color_cycle.dart';
import '../pinta_mode_controller.dart';
import '../pinta_player_state.dart';

/// Pinta colores: reglas de la clásica, pero un anunciador va eligiendo un
/// color y quien está parado sobre él no puede ser pintado.
///
/// Quién pisa qué color lo decide el juego (conoce las posiciones) y lo
/// marca en [PintaPlayerState.isOnSafeColor].
class ColoresMode extends PintaModeController {
  ColoresMode(super.config);

  ColorCycle? _cycle;

  @override
  ColorCycle? get colorCycle => _cycle;

  @override
  void setup(List<PintaPlayerState> players, Random rng) {
    super.setup(players, rng);
    _cycle = ColorCycle(rng: Random(rng.nextInt(1 << 31)));
  }

  @override
  void updateRound(double dt, List<PintaPlayerState> players) {
    _cycle?.update(dt);
  }
}
