import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

PlayerComponent crear({PintaPlayerState? state}) {
  return PlayerComponent(
    state: state ?? PintaPlayerState(id: 'a'),
    config: const PintaVariantConfig(variant: PintaVariant.clasica),
    displayName: 'A',
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(100, 100),
  );
}

/// Simula [segundos] a 60 FPS.
void simular(PlayerComponent p, double segundos) {
  final pasos = (segundos * 60).round();
  for (var i = 0; i < pasos; i++) {
    p.update(1 / 60);
  }
}

void main() {
  group('movimiento', () {
    test('corre a 260 px/s en la dirección de entrada', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(230, 0.01));
      expect(p.position.y, closeTo(100, 0.01));
    });

    test('la entrada diagonal no corre más rápido', () {
      final p = crear()..moveInput.setValues(1, 1);
      p.update(1);
      expect(p.position.distanceTo(Vector2(100, 100)), closeTo(260, 0.01));
    });

    test('sin entrada se queda quieto', () {
      final p = crear();
      p.update(1);
      expect(p.position.x, closeTo(100, 0.01));
      expect(p.velocity.length, closeTo(0, 0.01));
    });

    test('quien la lleva corre 7 % más rápido', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isIt = true)
        ..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(100 + 260 * 1.07 * 0.5, 0.01));
    });

    test('con inmunidad recibe el boost de escape de 15 %', () {
      final p = crear(state: PintaPlayerState(id: 'a')..immunityTimer = 2)
        ..moveInput.setValues(1, 0);
      p.update(0.5);
      expect(p.position.x, closeTo(100 + 260 * 1.15 * 0.5, 0.01));
    });

    test('un eliminado no se mueve', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true)
        ..moveInput.setValues(1, 0);
      p.update(1);
      expect(p.position.x, closeTo(100, 0.01));
    });
  });

  group('salto', () {
    test('sube, supera los 24 px y vuelve al suelo', () {
      final p = crear();
      expect(p.triggerJump(), isTrue);

      var altura = 0.0;
      for (var i = 0; i < 60; i++) {
        p.update(1 / 60);
        if (p.zHeight > altura) altura = p.zHeight;
      }

      expect(altura, greaterThan(24));
      expect(p.zHeight, 0);
      expect(p.isAirborne, isFalse);
    });

    test('no hay doble salto en el aire', () {
      final p = crear()..triggerJump();
      simular(p, 0.2);
      expect(p.isAirborne, isTrue);
      expect(p.triggerJump(), isFalse);
      simular(p, 0.5);
      expect(p.zHeight, 0);
    });

    test('un eliminado no salta', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true);
      expect(p.triggerJump(), isFalse);
    });
  });

  group('dive', () {
    test('impulsa a 1.9x en la dirección de entrada', () {
      final p = crear()..moveInput.setValues(0, 1);
      expect(p.triggerDive(), isTrue);
      expect(p.isDiving, isTrue);
      p.update(0.1);
      expect(p.position.y, closeTo(100 + 260 * 1.9 * 0.1, 0.01));
    });

    test('dura 0.28 s', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.triggerDive();
      simular(p, 0.2);
      expect(p.isDiving, isTrue);
      simular(p, 0.15);
      expect(p.isDiving, isFalse);
    });

    test('sin entrada sale hacia donde mira el personaje', () {
      final p = crear()..moveInput.setValues(0, -1);
      simular(p, 0.1);
      final yAntes = p.position.y;
      p.moveInput.setZero();

      expect(p.triggerDive(), isTrue);
      p.update(0.1);

      expect(p.position.y, closeTo(yAntes - 260 * 1.9 * 0.1, 0.01));
    });

    test('tiene cooldown de 1.6 s', () {
      final p = crear()..moveInput.setValues(1, 0);
      p.triggerDive();
      simular(p, 1.0);
      expect(p.triggerDive(), isFalse);
      simular(p, 0.7);
      expect(p.triggerDive(), isTrue);
    });

    test('un eliminado no hace dive', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isEliminated = true);
      expect(p.triggerDive(), isFalse);
    });
  });

  group('congelado', () {
    test('no se mueve aunque tenga entrada', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isFrozen = true)
        ..moveInput.setValues(1, 0);
      p.update(1);
      expect(p.position.x, closeTo(100, 0.01));
      expect(p.velocity.length, 0);
    });

    test('no salta ni hace dive', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isFrozen = true);
      expect(p.triggerJump(), isFalse);
      expect(p.triggerDive(), isFalse);
    });

    test('si lo congelan en el aire queda en el suelo', () {
      final p = crear()..triggerJump();
      simular(p, 0.1);
      expect(p.isAirborne, isTrue);
      p.state.isFrozen = true;
      p.update(1 / 60);
      expect(p.zHeight, 0);
    });

    test('al descongelarse vuelve a correr', () {
      final p = crear(state: PintaPlayerState(id: 'a')..isFrozen = true)
        ..moveInput.setValues(1, 0);
      p.update(0.5);
      p.state.isFrozen = false;
      p.update(0.5);
      expect(p.position.x, closeTo(230, 0.01));
    });
  });
}
