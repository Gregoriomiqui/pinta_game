import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/main.dart';

void main() {
  testWidgets('la app arranca en la pantalla de inicio', (tester) async {
    await tester.pumpWidget(const PintaApp());
    expect(find.text('LA PINTA'), findsOneWidget);
    expect(find.text('Jugar torneo'), findsOneWidget);
  });
}
