import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/power_ups.dart';

void main() {
  const clasica = PintaModeController(
    PintaVariantConfig(variant: PintaVariant.clasica),
  );

  group('efectos', () {
    test('el turbo acelera 5 s y después se apaga', () {
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.speedBoost);
      expect(p.speedModifier, 1.5);
      tickPowerUps(p, 4.9);
      expect(p.speedModifier, 1.5);
      tickPowerUps(p, 0.2);
      expect(p.speedModifier, 1);
      expect(p.speedEffectTimer, 0);
    });

    test('la trampa frena 4 s', () {
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.slowTrap);
      expect(p.speedModifier, 0.5);
      tickPowerUps(p, 4.01);
      expect(p.speedModifier, 1);
    });

    test('un efecto de velocidad reemplaza al anterior', () {
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.slowTrap);
      applyPowerUp(p, PowerUpType.speedBoost);
      expect(p.speedModifier, 1.5);
      expect(p.speedEffectTimer, speedBoostSec);
    });

    test('el escudo dura 10 s', () {
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.shield);
      tickPowerUps(p, 9.9);
      expect(p.hasShield, isTrue);
      tickPowerUps(p, 0.2);
      expect(p.hasShield, isFalse);
    });

    test('la ronda descuenta los efectos', () {
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.speedBoost);
      clasica.updatePlayer(p, 1);
      expect(p.speedEffectTimer, closeTo(4, 1e-9));
    });
  });

  group('escudo contra una pinta', () {
    test('absorbe el toque: no pasa la pinta y deja 1.5 s de inmunidad', () {
      final it = PintaPlayerState(id: 'it')..isIt = true;
      final p = PintaPlayerState(id: 'p');
      applyPowerUp(p, PowerUpType.shield);

      expect(clasica.handleContact(it, p), isFalse);
      expect(p.isIt, isFalse);
      expect(it.isIt, isTrue);
      expect(p.hasShield, isFalse);
      expect(p.immunityTimer, shieldBreakImmunitySec);

      // Con la inmunidad tampoco lo pintan.
      expect(clasica.handleContact(it, p), isFalse);
      clasica.updatePlayer(p, 1.6);
      expect(clasica.handleContact(it, p), isTrue);
      expect(p.isIt, isTrue);
    });

    for (final v in [
      PintaVariant.mitosis,
      PintaVariant.congelada,
      PintaVariant.balonEquipos,
    ]) {
      test('también protege en ${v.name}', () {
        final mode = PintaModeController.forVariant(
          PintaVariantConfig(variant: v),
        );
        final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
        mode.setup(players, Random(1));
        final tagger = players.firstWhere(mode.canTag);
        final target = players.firstWhere(
          (p) =>
              !identical(p, tagger) &&
              p.canBeTagged &&
              (v != PintaVariant.balonEquipos || p.team == TeamId.defensores),
        );
        applyPowerUp(target, PowerUpType.shield);

        expect(mode.handleContact(tagger, target), isFalse);
        expect(target.isIt, isFalse);
        expect(target.isFrozen, isFalse);
        expect(target.hasShield, isFalse);
      });
    }
  });
}
