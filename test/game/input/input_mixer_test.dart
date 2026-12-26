import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/input/input_mixer.dart';

void main() {
  test('sin entrada devuelve cero', () {
    expect(combineInput(Vector2.zero(), Vector2.zero()).length, 0);
  });

  test('solo teclado pasa tal cual', () {
    final v = combineInput(Vector2(1, 0), Vector2.zero());
    expect(v.x, closeTo(1, 0.01));
    expect(v.y, closeTo(0, 0.01));
  });

  test('solo joystick conserva la inclinación parcial', () {
    final v = combineInput(Vector2.zero(), Vector2(0, 0.5));
    expect(v.y, closeTo(0.5, 0.01));
  });

  test('teclado y joystick juntos no superan magnitud 1', () {
    final v = combineInput(Vector2(1, 0), Vector2(1, 0));
    expect(v.length, closeTo(1, 0.01));
  });

  test('entradas opuestas se cancelan', () {
    final v = combineInput(Vector2(1, 0), Vector2(-1, 0));
    expect(v.length, closeTo(0, 0.01));
  });

  test('no modifica los vectores de entrada', () {
    final k = Vector2(1, 0);
    final j = Vector2(1, 0);
    combineInput(k, j);
    expect(k.x, 1);
    expect(j.x, 1);
  });
}
