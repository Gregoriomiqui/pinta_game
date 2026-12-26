import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/main.dart';

void main() {
  testWidgets('la app arranca y muestra el juego', (tester) async {
    await tester.pumpWidget(const PintaApp());
    expect(find.byType(GameWidget<PintaGame>), findsOneWidget);
  });
}
