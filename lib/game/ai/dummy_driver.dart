import 'dart:math';

import '../components/player_component.dart';

/// Rival sin inteligencia: cambia de dirección al azar cada ~1 s.
/// El plan 3 lo reemplaza por bots con IA.
class DummyDriver {
  DummyDriver(this.player, this._rng);

  final PlayerComponent player;
  final Random _rng;
  double _timer = 0;

  void update(double dt, {required bool playing}) {
    if (!playing) {
      player.moveInput.setZero();
      return;
    }
    _timer -= dt;
    if (_timer <= 0) {
      _timer = 0.8 + _rng.nextDouble();
      final angle = _rng.nextDouble() * 2 * pi;
      player.moveInput.setValues(cos(angle), sin(angle));
    }
  }
}
