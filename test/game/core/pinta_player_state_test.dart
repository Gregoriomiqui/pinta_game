import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

void main() {
  group('PintaVariantConfig', () {
    test('usa los valores por defecto de la spec', () {
      const c = PintaVariantConfig(variant: PintaVariant.clasica);
      expect(c.roundDurationSec, 75);
      expect(c.countdownSec, 3);
      expect(c.immunityAfterTagSec, 3.0);
      expect(c.boliMaxDurationSec, 3.0);
      expect(c.boliCooldownSec, 10.0);
      expect(c.taggerSpeedMultiplier, 1.07);
      expect(c.escapeBoostMultiplier, 1.15);
      expect(c.drainHealthWhileIt, isTrue);
      expect(c.healthDrainPerSec, 5.0);
      expect(c.maxHealth, 100);
    });
  });

  group('taggerCountFor', () {
    test('un perseguidor por cada 5 a 6 jugadores, mínimo 1', () {
      expect(taggerCountFor(1), 1);
      expect(taggerCountFor(4), 1);
      expect(taggerCountFor(8), 1);
      expect(taggerCountFor(12), 2);
      expect(taggerCountFor(16), 3);
      expect(taggerCountFor(32), 6);
    });
  });

  group('PintaPlayerState.canBeTagged', () {
    test('un jugador libre puede ser pintado', () {
      expect(PintaPlayerState(id: 'a').canBeTagged, isTrue);
    });

    test('empieza con 100 de vida', () {
      expect(PintaPlayerState(id: 'a').health, 100);
    });

    test('no se puede pintar a quien la lleva', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a un eliminado', () {
      final p = PintaPlayerState(id: 'a')..isEliminated = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a quien está en boli', () {
      final p = PintaPlayerState(id: 'a')..isInBoli = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a quien tiene inmunidad', () {
      final p = PintaPlayerState(id: 'a')..immunityTimer = 0.1;
      expect(p.canBeTagged, isFalse);
    });
  });
}
