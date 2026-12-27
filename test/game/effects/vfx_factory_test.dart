import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/effects/vfx_factory.dart';

void main() {
  final vfx = VfxFactory(rng: Random(1));

  for (final (nombre, crear, vida) in [
    (
      'tagBurst',
      () => vfx.tagBurst(Vector2(10, 10), const Color(0xFFE53935)),
      VfxFactory.tagLifespan,
    ),
    (
      'passBurst',
      () => vfx.passBurst(Vector2(10, 10), Vector2(1, 0)),
      VfxFactory.passLifespan,
    ),
    (
      'pickupSparkle',
      () => vfx.pickupSparkle(Vector2(10, 10), const Color(0xFFFFB300)),
      VfxFactory.pickupLifespan,
    ),
  ]) {
    testWithFlameGame('$nombre se elimina solo al terminar', (game) async {
      final efecto = crear();
      await game.world.ensureAdd(efecto);
      expect(efecto.isMounted, isTrue);

      game.update(vida / 2);
      expect(efecto.isMounted, isTrue);

      game.update(vida);
      await game.ready();
      expect(efecto.isMounted, isFalse);
    });
  }

  testWithFlameGame('un pase sin dirección no falla', (FlameGame game) async {
    await game.world.ensureAdd(vfx.passBurst(Vector2.zero(), Vector2.zero()));
    game.update(1);
  });
}
