import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinta_game/game/core/color_cycle.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/ui/hud/pinta_hud_data.dart';
import 'package:pinta_game/ui/hud/pinta_hud_overlay.dart';

RoundController crearRonda(List<PintaPlayerState> players) {
  return RoundController(
    mode: const PintaModeController(
      PintaVariantConfig(variant: PintaVariant.clasica),
    ),
    players: players,
    qualifyTarget: 2,
    rng: Random(1),
  );
}

void main() {
  group('PintaHudData.fromRound', () {
    late List<PintaPlayerState> players;
    late RoundController round;
    late PintaPlayerState local;

    setUp(() {
      players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
      round = crearRonda(players);
      for (final p in players) {
        p.isIt = false;
      }
      local = players[0];
    });

    test('copia reloj, vivos, cupo y fase', () {
      final d = PintaHudData.fromRound(round, local);
      expect(d.timeRemaining, 75);
      expect(d.countdownRemaining, 3);
      expect(d.alive, 4);
      expect(d.qualifyTarget, 2);
      expect(d.phase, RoundPhase.countdown);
      expect(d.health, 100);
    });

    test('rol escapa por defecto', () {
      expect(PintaHudData.fromRound(round, local).role, HudRole.escapa);
    });

    test('rol laLlevas', () {
      local.isIt = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.laLlevas);
    });

    test('rol enBoli', () {
      local.isInBoli = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.enBoli);
    });

    test('rol eliminado tiene prioridad', () {
      local
        ..isIt = true
        ..isEliminated = true;
      expect(PintaHudData.fromRound(round, local).role, HudRole.eliminado);
    });

    test('localQualified solo con ronda terminada y jugador vivo', () {
      const jugando = PintaHudData(phase: RoundPhase.playing);
      const gano = PintaHudData(phase: RoundPhase.finished);
      const perdio = PintaHudData(
        phase: RoundPhase.finished,
        role: HudRole.eliminado,
      );
      expect(jugando.localQualified, isFalse);
      expect(gano.localQualified, isTrue);
      expect(perdio.localQualified, isFalse);
    });
  });

  group('PintaHudOverlay', () {
    late ValueNotifier<PintaHudData> hud;
    late int saltos;
    late int dives;
    late int reinicios;

    Future<void> montar(WidgetTester tester, PintaHudData data) async {
      hud = ValueNotifier(data);
      saltos = 0;
      dives = 0;
      reinicios = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PintaHudOverlay(
              hud: hud,
              onJump: () => saltos++,
              onDive: () => dives++,
              onRestart: () => reinicios++,
            ),
          ),
        ),
      );
    }

    testWidgets('muestra el rol, el reloj y los vivos', (tester) async {
      await montar(
        tester,
        const PintaHudData(
          role: HudRole.laLlevas,
          phase: RoundPhase.playing,
          timeRemaining: 42.3,
          alive: 6,
          qualifyTarget: 4,
        ),
      );
      expect(find.text('TÚ LA LLEVAS'), findsOneWidget);
      expect(find.text('43 s'), findsOneWidget);
      expect(find.text('Vivos 6 / 4'), findsOneWidget);
    });

    testWidgets('muestra cada etiqueta de rol', (tester) async {
      await montar(
        tester,
        const PintaHudData(role: HudRole.enBoli, phase: RoundPhase.playing),
      );
      expect(find.text('EN BOLI'), findsOneWidget);

      hud.value = const PintaHudData(
        role: HudRole.escapa,
        phase: RoundPhase.playing,
      );
      await tester.pump();
      expect(find.text('ESCAPA'), findsOneWidget);

      hud.value = const PintaHudData(
        role: HudRole.eliminado,
        phase: RoundPhase.playing,
      );
      await tester.pump();
      expect(find.text('ELIMINADO'), findsOneWidget);
    });

    testWidgets('muestra la cuenta regresiva redondeada hacia arriba', (
      tester,
    ) async {
      await montar(
        tester,
        const PintaHudData(
          phase: RoundPhase.countdown,
          countdownRemaining: 2.4,
        ),
      );
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('los botones SALTO y DIVE disparan sus acciones', (
      tester,
    ) async {
      await montar(tester, const PintaHudData(phase: RoundPhase.playing));
      await tester.tap(find.text('SALTO'));
      await tester.tap(find.text('DIVE'));
      expect(saltos, 1);
      expect(dives, 1);
    });

    testWidgets('al clasificar ofrece jugar de nuevo', (tester) async {
      await montar(tester, const PintaHudData(phase: RoundPhase.finished));
      expect(find.text('¡CLASIFICASTE!'), findsOneWidget);
      await tester.tap(find.text('Jugar de nuevo'));
      expect(reinicios, 1);
    });

    testWidgets('al quedar eliminado lo informa', (tester) async {
      await montar(
        tester,
        const PintaHudData(phase: RoundPhase.finished, role: HudRole.eliminado),
      );
      expect(find.text('QUEDASTE FUERA'), findsOneWidget);
      expect(find.text('¡CLASIFICASTE!'), findsNothing);
    });
  });

  group('PintaHudOverlay en torneo', () {
    Future<void> montarTorneo(
      WidgetTester tester,
      PintaHudData data, {
      VoidCallback? anterior,
      VoidCallback? siguiente,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PintaHudOverlay(
              hud: ValueNotifier(data),
              onJump: () {},
              onDive: () {},
              onSpectatePrevious: anterior,
              onSpectateNext: siguiente,
            ),
          ),
        ),
      );
    }

    testWidgets('la cuenta regresiva presenta la variante', (tester) async {
      await montarTorneo(
        tester,
        const PintaHudData(
          phase: RoundPhase.countdown,
          countdownRemaining: 1.5,
        ),
      );
      expect(find.text('Pinta Clásica'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('al empezar muestra ¡YA! solo un momento', (tester) async {
      await montarTorneo(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          roundDuration: 75,
          timeRemaining: 74.5,
        ),
      );
      expect(find.text('¡YA!'), findsOneWidget);

      await montarTorneo(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          roundDuration: 75,
          timeRemaining: 70,
        ),
      );
      expect(find.text('¡YA!'), findsNothing);
    });

    testWidgets('sin onRestart no ofrece jugar de nuevo', (tester) async {
      await montarTorneo(
        tester,
        const PintaHudData(phase: RoundPhase.finished),
      );
      expect(find.text('¡CLASIFICASTE!'), findsOneWidget);
      expect(find.text('Jugar de nuevo'), findsNothing);
    });

    testWidgets('mirando: muestra a quién sigue y cambia de jugador', (
      tester,
    ) async {
      var anteriores = 0;
      var siguientes = 0;
      await montarTorneo(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          role: HudRole.eliminado,
          spectatingName: 'Pancho',
        ),
        anterior: () => anteriores++,
        siguiente: () => siguientes++,
      );

      expect(find.text('Mirando a Pancho'), findsOneWidget);
      expect(find.text('SALTO'), findsNothing);
      expect(find.text('DIVE'), findsNothing);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.tap(find.byIcon(Icons.chevron_right));
      expect(anteriores, 1);
      expect(siguientes, 1);
    });
  });

  test('fromRound sin humano lo trata como eliminado', () {
    final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
    final d = PintaHudData.fromRound(
      crearRonda(players),
      null,
      spectatingName: 'Coté',
    );
    expect(d.role, HudRole.eliminado);
    expect(d.spectatingName, 'Coté');
    expect(d.variant, PintaVariant.clasica);
    expect(d.roundDuration, 75);
  });

  testWidgets('congelado: lo informa y esconde los botones', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PintaHudOverlay(
            hud: ValueNotifier(
              const PintaHudData(
                phase: RoundPhase.playing,
                role: HudRole.congelado,
              ),
            ),
            onJump: () {},
            onDive: () {},
          ),
        ),
      ),
    );
    expect(find.text('¡CONGELADO!'), findsOneWidget);
    expect(find.text('SALTO'), findsNothing);
  });

  test('fromRound marca congelado y cuenta solo sobrevivientes', () {
    final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
    final round = RoundController(
      mode: PintaModeController.forVariant(
        const PintaVariantConfig(variant: PintaVariant.congelada),
      ),
      players: players,
      qualifyTarget: 2,
      rng: Random(1),
    );
    players[0].isFrozen = true;
    final d = PintaHudData.fromRound(round, players[0]);
    expect(d.role, HudRole.congelado);
    expect(d.alive, 3);
  });

  Future<void> mostrar(WidgetTester tester, PintaHudData data) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PintaHudOverlay(
              hud: ValueNotifier(data),
              onJump: () {},
              onDive: () {},
            ),
          ),
        ),
      );

  group('pinta colores', () {
    test('fromRound marca a salvo y copia el anunciador', () {
      final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
      final round = RoundController(
        mode: PintaModeController.forVariant(
          const PintaVariantConfig(variant: PintaVariant.colores),
        ),
        players: players,
        qualifyTarget: 2,
        rng: Random(1),
      );
      for (final p in players) {
        p.isIt = false;
      }
      players[0].isOnSafeColor = true;
      final d = PintaHudData.fromRound(round, players[0]);
      final cycle = round.mode.colorCycle!;
      expect(d.role, HudRole.aSalvo);
      expect(d.safeColor, cycle.current);
      expect(d.colorPhase, cycle.phase);
    });

    testWidgets('el aviso dice qué color viene', (tester) async {
      await mostrar(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          variant: PintaVariant.colores,
          safeColor: TileColor.azul,
          colorPhase: ColorPhase.warning,
          colorPhaseRemaining: 2.4,
        ),
      );
      expect(find.text('Prepárate: AZUL 3'), findsOneWidget);
    });

    testWidgets('con el color activo lo grita', (tester) async {
      await mostrar(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          role: HudRole.aSalvo,
          variant: PintaVariant.colores,
          safeColor: TileColor.verde,
          colorPhase: ColorPhase.active,
        ),
      );
      expect(find.text('¡VERDE!'), findsOneWidget);
      expect(find.text('A SALVO'), findsOneWidget);
    });
  });

  group('pinta con balón', () {
    testWidgets('con el balón el dive pasa a ser PASAR', (tester) async {
      await mostrar(
        tester,
        const PintaHudData(
          phase: RoundPhase.playing,
          role: HudRole.laLlevas,
          variant: PintaVariant.balonEquipos,
          team: TeamId.atacantes,
          hasBall: true,
          defendersLeft: 3,
        ),
      );
      expect(find.text('TIENES EL BALÓN'), findsOneWidget);
      expect(find.text('PASAR'), findsOneWidget);
      expect(find.text('DIVE'), findsNothing);
      expect(find.text('Defensores 3'), findsOneWidget);
    });

    test('las etiquetas dependen del equipo', () {
      String etiqueta(HudRole role, TeamId team) => roleLabel(
        PintaHudData(
          role: role,
          team: team,
          variant: PintaVariant.balonEquipos,
        ),
      ).$1;
      expect(etiqueta(HudRole.escapa, TeamId.atacantes), 'ATACA');
      expect(etiqueta(HudRole.escapa, TeamId.defensores), 'ESCAPA');
      expect(etiqueta(HudRole.congelado, TeamId.defensores), 'FUERA');
      expect(
        roleLabel(const PintaHudData(role: HudRole.laLlevas)).$1,
        'TÚ LA LLEVAS',
      );
    });

    test('fromRound cuenta los defensores en pie', () {
      final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
      final round = RoundController(
        mode: PintaModeController.forVariant(
          PintaVariantConfig.preset(PintaVariant.balonEquipos),
        ),
        players: players,
        qualifyTarget: 2,
        rng: Random(1),
      );
      final defensores = players
          .where((p) => p.team == TeamId.defensores)
          .toList();
      defensores.first.isFrozen = true;
      final d = PintaHudData.fromRound(round, players[0]);
      expect(d.defendersLeft, defensores.length - 1);
      expect(d.team, players[0].team);
    });
  });

  testWidgets('muestra los power-ups activos', (tester) async {
    await mostrar(
      tester,
      const PintaHudData(
        phase: RoundPhase.playing,
        hasShield: true,
        speedModifier: 1.5,
      ),
    );
    expect(find.text('ESCUDO'), findsOneWidget);
    expect(find.text('TURBO'), findsOneWidget);
    expect(find.text('LENTO'), findsNothing);
  });

  test('fromRound solo informa la velocidad mientras dura', () {
    final players = List.generate(4, (i) => PintaPlayerState(id: 'p$i'));
    final round = crearRonda(players);
    players[0]
      ..speedModifier = 0.5
      ..speedEffectTimer = 2;
    expect(PintaHudData.fromRound(round, players[0]).speedModifier, 0.5);
    players[0].speedEffectTimer = 0;
    expect(PintaHudData.fromRound(round, players[0]).speedModifier, 1);
  });
}
