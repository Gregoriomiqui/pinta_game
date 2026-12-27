import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/pinta_game.dart';
import 'package:pinta_game/ui/tournament_flow.dart';

/// Rondas de 1 s sin desgaste para recorrer el torneo rápido.
PintaVariantConfig rondaCorta(PintaVariant v) => PintaVariantConfig(
  variant: v,
  roundDurationSec: 1,
  countdownSec: 0.2,
  drainHealthWhileIt: false,
);

const botonesDeAvance = ['Siguiente ronda', 'Seguir mirando', 'Ver podio'];

/// Avanza el reloj en pasos de 100 ms hasta que aparezca [encontrar].
Future<void> esperarHasta(
  WidgetTester tester,
  bool Function() encontrar, {
  int maxPasos = 100,
}) async {
  for (var i = 0; i < maxPasos && !encontrar(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(encontrar(), isTrue, reason: 'no apareció lo esperado a tiempo');
}

bool hayBotonDeAvance() =>
    botonesDeAvance.any((b) => find.text(b).evaluate().isNotEmpty);

void main() {
  testWidgets('recorre el torneo completo hasta el podio y vuelve al inicio', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TournamentFlow(
            configFor: rondaCorta,
            resultDelay: const Duration(milliseconds: 100),
            rng: Random(1),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Jugar torneo'));
    await tester.pump();

    for (var ronda = 1; ronda <= 3; ronda++) {
      expect(find.text('Ronda $ronda de 3'), findsOneWidget);

      // La ruleta gira y arranca la ronda.
      await esperarHasta(
        tester,
        () => find.byType(GameWidget<PintaGame>).evaluate().isNotEmpty,
      );

      // La ronda termina y aparece la pantalla de resultados.
      await esperarHasta(tester, hayBotonDeAvance);
      final boton = botonesDeAvance.firstWhere(
        (b) => find.text(b).evaluate().isNotEmpty,
      );
      if (ronda < 3) expect(boton, isNot('Ver podio'));

      await tester.tap(find.text(boton));
      await tester.pump();
    }

    expect(find.textContaining('Quedaste en el puesto'), findsOneWidget);
    await tester.tap(find.text('Volver al inicio'));
    await tester.pump();
    expect(find.text('Jugar torneo'), findsOneWidget);
  });
}
