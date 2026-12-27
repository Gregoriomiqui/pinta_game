import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/systems/push_system.dart';

PlayerComponent jugador(String id, double x, double y) => PlayerComponent(
  state: PintaPlayerState(id: id),
  config: const PintaVariantConfig(variant: PintaVariant.clasica),
  displayName: id,
  baseColor: const Color(0xFF42A5F5),
  position: Vector2(x, y),
);

void main() {
  group('separación', () {
    test('dos jugadores superpuestos se separan de a poco', () {
      final a = jugador('a', 500, 500);
      final b = jugador('b', 510, 500);
      for (var i = 0; i < 30; i++) {
        separatePlayers([a, b]);
      }
      expect(a.position.distanceTo(b.position), closeTo(minSeparation, 0.5));
      // Simétrico: el punto medio no se mueve.
      expect((a.position.x + b.position.x) / 2, closeTo(505, 1e-3));
    });

    test('la separación no impide pintar: queda dentro del alcance', () {
      expect(minSeparation, lessThan(PlayerComponent.bodyRadius * 2));
    });

    test('un congelado no se mueve: el otro se corre', () {
      final a = jugador('a', 500, 500)..state.isFrozen = true;
      final b = jugador('b', 505, 500);
      for (var i = 0; i < 30; i++) {
        separatePlayers([a, b]);
      }
      expect(a.position, Vector2(500, 500));
      expect(b.position.x, greaterThan(525));
    });

    test('en el mismo punto también se separan', () {
      final a = jugador('a', 500, 500);
      final b = jugador('b', 500, 500);
      separatePlayers([a, b]);
      expect(a.position.distanceTo(b.position), greaterThan(0));
    });

    test('ignora a eliminados y a quien salta por encima', () {
      final a = jugador('a', 500, 500);
      final b = jugador('b', 505, 500)..state.isEliminated = true;
      final c = jugador('c', 495, 500)..zHeight = 60;
      separatePlayers([a, b, c]);
      expect(a.position, Vector2(500, 500));
    });
  });

  group('empujón del dive', () {
    test('quien recibe un dive sale empujado, una sola vez por dive', () {
      final diver = jugador('d', 500, 500)..moveInput.setValues(1, 0);
      final target = jugador('t', 535, 500);
      final third = jugador('x', 465, 500);
      expect(diver.triggerDive(), isTrue);

      final hit = applyDiveKnockback([diver, target, third]);
      expect(hit, hasLength(1));
      expect(diver.isDiving, isTrue);
      expect(applyDiveKnockback([diver, target, third]), isEmpty);

      final empujado = hit.single;
      final antes = empujado.position.clone();
      empujado.update(0.05);
      expect(empujado.position.distanceTo(antes), greaterThan(10));
      expect(empujado.isKnockedBack, isTrue);
    });

    test('el empujón se aleja de quien hizo el dive', () {
      final diver = jugador('d', 500, 500)..moveInput.setValues(1, 0);
      final target = jugador('t', 535, 500);
      diver.triggerDive();
      applyDiveKnockback([diver, target]);
      target.update(0.05);
      expect(target.position.x, greaterThan(535));
      for (var i = 0; i < 10; i++) {
        target.update(0.05);
      }
      expect(target.isKnockedBack, isFalse);
    });

    test('sin dive no hay empujón', () {
      final a = jugador('a', 500, 500);
      final b = jugador('b', 530, 500);
      expect(applyDiveKnockback([a, b]), isEmpty);
    });

    test('a un congelado no se lo empuja', () {
      final diver = jugador('d', 500, 500)..moveInput.setValues(1, 0);
      final target = jugador('t', 535, 500)..state.isFrozen = true;
      diver.triggerDive();
      expect(applyDiveKnockback([diver, target]), isEmpty);
    });

    test('empujado no puede hacer dive', () {
      final diver = jugador('d', 500, 500)..moveInput.setValues(1, 0);
      final target = jugador('t', 535, 500);
      diver.triggerDive();
      applyDiveKnockback([diver, target]);
      expect(target.triggerDive(), isFalse);
    });
  });
}
