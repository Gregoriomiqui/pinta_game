import 'package:flame/components.dart';

/// Suma teclado y joystick. El resultado nunca supera magnitud 1.
Vector2 combineInput(Vector2 keyboard, Vector2 joystick) {
  final sum = keyboard + joystick;
  if (sum.length2 > 1) sum.normalize();
  return sum;
}
