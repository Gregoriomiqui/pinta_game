import '../pinta_mode_controller.dart';
import '../pinta_player_state.dart';

/// Pinta congelada: quien es pintado queda congelado hasta que un
/// compañero libre lo toque. Los perseguidores no cambian.
///
/// Clasifican los perseguidores y los que siguen libres. Si se acaba el
/// reloj sin congelar a suficientes, caen primero los congelados, luego los
/// perseguidores y al final, al azar, los libres que sobren.
class CongeladaMode extends PintaModeController {
  const CongeladaMode(super.config);

  @override
  bool handleContact(PintaPlayerState a, PintaPlayerState b) {
    if (identical(a, b)) return false;
    if (canTag(a) && b.canBeTagged) return applyTag(tagger: a, target: b);
    if (canTag(b) && a.canBeTagged) return applyTag(tagger: b, target: a);
    if (_canRescue(a) && _isRescuable(b)) return _unfreeze(b);
    if (_canRescue(b) && _isRescuable(a)) return _unfreeze(a);
    return false;
  }

  bool _canRescue(PintaPlayerState p) =>
      !p.isIt && !p.isFrozen && !p.isEliminated;

  bool _isRescuable(PintaPlayerState p) => p.isFrozen && !p.isEliminated;

  @override
  bool applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isFrozen = true;
    target.isInBoli = false;
    target.boliRemaining = 0;
    return true;
  }

  bool _unfreeze(PintaPlayerState p) {
    p.isFrozen = false;
    p.immunityTimer = config.unfreezeImmunitySec;
    return true;
  }

  @override
  bool isSurvivor(PintaPlayerState p) => !p.isEliminated && !p.isFrozen;

  @override
  int timeUpRank(PintaPlayerState p) {
    if (p.isFrozen) return 0;
    if (p.isIt) return 1;
    return 2;
  }
}
