import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

void main() {
  const clasica = PintaModeController(
    PintaVariantConfig(variant: PintaVariant.clasica),
  );

  group('handleContact', () {
    test('quien la lleva se la traspasa al que toca', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');

      expect(clasica.handleContact(a, b), isTrue);
      expect(a.isIt, isFalse);
      expect(b.isIt, isTrue);
    });

    test('funciona igual sin importar el orden de los argumentos', () {
      final a = PintaPlayerState(id: 'a');
      final b = PintaPlayerState(id: 'b')..isIt = true;

      expect(clasica.handleContact(a, b), isTrue);
      expect(a.isIt, isTrue);
      expect(b.isIt, isFalse);
    });

    test('anti-devolución: quien la traspasó queda inmune 3 s', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');
      clasica.handleContact(a, b);

      expect(a.immunityTimer, 3.0);
      expect(clasica.handleContact(a, b), isFalse);
      expect(b.isIt, isTrue);
      expect(a.isIt, isFalse);
    });

    test('dos jugadores libres no se traspasan nada', () {
      final a = PintaPlayerState(id: 'a');
      final b = PintaPlayerState(id: 'b');
      expect(clasica.handleContact(a, b), isFalse);
    });

    test('dos perseguidores no se traspasan nada', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b')..isIt = true;
      expect(clasica.handleContact(a, b), isFalse);
      expect(a.isIt, isTrue);
      expect(b.isIt, isTrue);
    });

    test('un jugador consigo mismo no cuenta', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      expect(clasica.handleContact(a, a), isFalse);
      expect(a.isIt, isTrue);
    });

    test('un eliminado ni pinta ni es pintado', () {
      final muerto = PintaPlayerState(id: 'a')
        ..isIt = true
        ..isEliminated = true;
      final b = PintaPlayerState(id: 'b');
      expect(clasica.handleContact(muerto, b), isFalse);
      expect(b.isIt, isFalse);
    });

    test('en mitosis el que pinta sigue llevándola', () {
      final mitosis = PintaModeController.forVariant(
        const PintaVariantConfig(variant: PintaVariant.mitosis),
      );
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');

      expect(mitosis.handleContact(a, b), isTrue);
      expect(a.isIt, isTrue);
      expect(b.isIt, isTrue);
      expect(a.immunityTimer, 0);
    });
  });

  group('boli', () {
    test('un jugador libre entra a boli por 3 s', () {
      final p = PintaPlayerState(id: 'a');
      expect(clasica.tryEnterBoli(p), isTrue);
      expect(p.isInBoli, isTrue);
      expect(p.boliRemaining, 3.0);
    });

    test('en boli no te pueden pintar', () {
      final it = PintaPlayerState(id: 'a')..isIt = true;
      final p = PintaPlayerState(id: 'b');
      clasica.tryEnterBoli(p);
      expect(clasica.handleContact(it, p), isFalse);
      expect(p.isIt, isFalse);
    });

    test('quien la lleva no puede pedir boli', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      expect(clasica.tryEnterBoli(p), isFalse);
      expect(p.isInBoli, isFalse);
    });

    test('no se puede pedir boli con cooldown', () {
      final p = PintaPlayerState(id: 'a')..boliCooldown = 0.5;
      expect(clasica.tryEnterBoli(p), isFalse);
    });

    test('un eliminado no puede pedir boli', () {
      final p = PintaPlayerState(id: 'a')..isEliminated = true;
      expect(clasica.tryEnterBoli(p), isFalse);
    });

    test('pedir boli estando en boli no reinicia el tiempo', () {
      final p = PintaPlayerState(id: 'a');
      clasica.tryEnterBoli(p);
      p.boliRemaining = 1.0;
      expect(clasica.tryEnterBoli(p), isFalse);
      expect(p.boliRemaining, 1.0);
    });

    test('salir de boli dispara el cooldown de 10 s', () {
      final p = PintaPlayerState(id: 'a');
      clasica.tryEnterBoli(p);
      clasica.leaveBoli(p);
      expect(p.isInBoli, isFalse);
      expect(p.boliRemaining, 0);
      expect(p.boliCooldown, 10.0);
    });

    test('leaveBoli fuera de boli no hace nada', () {
      final p = PintaPlayerState(id: 'a');
      clasica.leaveBoli(p);
      expect(p.boliCooldown, 0);
    });
  });
}
