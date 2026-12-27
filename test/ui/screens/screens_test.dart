import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/tournament_controller.dart';
import 'package:pinta_game/game/participant.dart';
import 'package:pinta_game/ui/screens/home_screen.dart';
import 'package:pinta_game/ui/screens/mode_roulette_overlay.dart';
import 'package:pinta_game/ui/screens/round_result_overlay.dart';
import 'package:pinta_game/ui/screens/round_summary.dart';

Widget envolver(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('el inicio ofrece jugar el torneo', (tester) async {
    var jugar = 0;
    await tester.pumpWidget(envolver(HomeScreen(onPlay: () => jugar++)));
    expect(find.text('LA PINTA'), findsOneWidget);
    await tester.tap(find.text('Jugar torneo'));
    expect(jugar, 1);
  });

  testWidgets('inicio: el botón de sonido alterna', (tester) async {
    var toques = 0;
    await tester.pumpWidget(
      envolver(HomeScreen(onPlay: () {}, onToggleSound: () => toques++)),
    );
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    await tester.tap(find.byIcon(Icons.volume_up));
    expect(toques, 1);

    await tester.pumpWidget(
      envolver(HomeScreen(onPlay: () {}, soundOn: false, onToggleSound: () {})),
    );
    expect(find.byIcon(Icons.volume_off), findsOneWidget);
  });

  testWidgets('inicio: sin sonido configurado no hay botón', (tester) async {
    await tester.pumpWidget(envolver(HomeScreen(onPlay: () {})));
    expect(find.byIcon(Icons.volume_up), findsNothing);
  });

  group('ruleta', () {
    for (final variante in PintaVariant.values) {
      testWidgets('se detiene en ${variante.name} y avisa una vez', (
        tester,
      ) async {
        final elegidas = <PintaVariant>[];
        await tester.pumpWidget(
          envolver(
            ModeRouletteOverlay(
              title: 'Ronda 1 de 3',
              selected: variante,
              onSelected: elegidas.add,
            ),
          ),
        );
        expect(find.text('Ronda 1 de 3'), findsOneWidget);

        await tester.pump(const Duration(seconds: 1));
        expect(elegidas, isEmpty);

        await tester.pumpAndSettle();
        expect(elegidas, [variante]);
      });
    }

    testWidgets('si se desmonta antes de terminar no avisa', (tester) async {
      final elegidas = <PintaVariant>[];
      await tester.pumpWidget(
        envolver(
          ModeRouletteOverlay(
            title: 'Ronda 1 de 3',
            selected: PintaVariant.clasica,
            onSelected: elegidas.add,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(envolver(const SizedBox()));
      await tester.pumpAndSettle();
      expect(elegidas, isEmpty);
    });
  });

  group('resultado de ronda', () {
    final todos = defaultParticipants(16);

    testWidgets('muestra 8 clasificados y 8 eliminados', (tester) async {
      var siguiente = 0;
      await tester.pumpWidget(
        envolver(
          RoundResultOverlay(
            roundNumber: 1,
            headline: '¡CLASIFICASTE!',
            qualified: todos.take(8).toList(),
            eliminated: todos.skip(8).toList(),
            primaryLabel: 'Siguiente ronda',
            onPrimary: () => siguiente++,
          ),
        ),
      );

      expect(find.text('Ronda 1'), findsOneWidget);
      expect(find.text('¡CLASIFICASTE!'), findsOneWidget);
      for (final p in todos) {
        expect(find.text(p.name), findsOneWidget);
      }
      expect(find.text('Volver al inicio'), findsNothing);

      await tester.tap(find.text('Siguiente ronda'));
      expect(siguiente, 1);
    });

    testWidgets('cabe en una pantalla angosta', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        envolver(
          RoundResultOverlay(
            roundNumber: 1,
            headline: 'QUEDASTE FUERA',
            qualified: todos.take(8).toList(),
            eliminated: todos.skip(8).toList(),
            primaryLabel: 'Seguir mirando',
            onPrimary: () {},
            secondaryLabel: 'Volver al inicio',
            onSecondary: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Volver al inicio'), findsOneWidget);
    });
  });

  testWidgets('el podio muestra al ganador y el puesto del humano', (
    tester,
  ) async {
    final todos = defaultParticipants(16);
    var inicio = 0;
    await tester.pumpWidget(
      envolver(
        TournamentSummaryScreen(
          podium: [todos[3], todos[0], todos[5]],
          humanPlacement: 2,
          totalPlayers: 16,
          humanStats: PlayerStats()
            ..tagsGiven = 4
            ..secondsAsIt = 12.4,
          onHome: () => inicio++,
        ),
      ),
    );

    expect(find.text('¡${todos[3].name} ganó el torneo!'), findsOneWidget);
    expect(find.text('Quedaste en el puesto 2 de 16'), findsOneWidget);
    expect(find.text('Pintas dadas: 4'), findsOneWidget);
    expect(find.text('Segundos llevándola: 12'), findsOneWidget);
    expect(find.text('1°'), findsOneWidget);

    await tester.tap(find.text('Volver al inicio'));
    expect(inicio, 1);
  });

  testWidgets('si gana el humano lo celebra', (tester) async {
    final todos = defaultParticipants(16);
    await tester.pumpWidget(
      envolver(
        TournamentSummaryScreen(
          podium: [todos[0]],
          humanPlacement: 1,
          totalPlayers: 16,
          humanStats: PlayerStats(),
          onHome: () {},
        ),
      ),
    );
    expect(find.text('¡GANASTE EL TORNEO!'), findsOneWidget);
  });
}
