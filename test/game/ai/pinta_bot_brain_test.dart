import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/ai/bot_types.dart';
import 'package:pinta_game/game/ai/pinta_bot_brain.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

ArenaDefinition arenaVacia({
  List<RectObstacle> obstacles = const [],
  List<BoliZone> boli = const [],
}) {
  return ArenaDefinition(
    name: 'test',
    size: Vector2(2000, 2000),
    obstacles: obstacles,
    boliZones: boli,
  );
}

BotPerceptionPlayer otro(
  double x,
  double y, {
  bool it = false,
  double vx = 0,
  double vy = 0,
  double immunity = 0,
  bool inBoli = false,
}) {
  final state = PintaPlayerState(id: 'o')
    ..isIt = it
    ..immunityTimer = immunity
    ..isInBoli = inBoli;
  return BotPerceptionPlayer(Vector2(x, y), Vector2(vx, vy), state);
}

PintaBotBrain cerebro({BotPersonality? personality, int seed = 1}) {
  return PintaBotBrain(personality: personality, rng: Random(seed));
}

/// Un paso con dt grande para forzar la reevaluación del estado.
BotDecision paso(
  PintaBotBrain brain, {
  required Vector2 pos,
  required PintaPlayerState me,
  List<BotPerceptionPlayer> others = const [],
  ArenaDefinition? arena,
  double dt = 1.0,
}) {
  return brain.update(
    dt: dt,
    myPos: pos,
    myState: me,
    others: others,
    arena: arena ?? arenaVacia(),
  );
}

void main() {
  test('BotPersonality usa los valores por defecto de la spec', () {
    const p = BotPersonality();
    expect(p.threatRadius, 320);
    expect(p.diveChance, 0.65);
    expect(p.boliPreference, 0.5);
    expect(p.reactionInterval, 0.15);
  });

  group('máquina de estados', () {
    test('si la lleva, persigue', () {
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1300, 1000)],
      );
      expect(b.currentState, BotAIState.chase);
    });

    test('si está en boli, se queda en boli', () {
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')
          ..isInBoli = true
          ..boliRemaining = 2,
        others: [otro(1100, 1000, it: true)],
      );
      expect(b.currentState, BotAIState.inBoli);
    });

    test('sin perseguidores deambula', () {
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(1100, 1000)],
      );
      expect(b.currentState, BotAIState.wander);
    });

    test('con un perseguidor lejano deambula', () {
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(1500, 1000, it: true)],
      );
      expect(b.currentState, BotAIState.wander);
    });

    test('con un perseguidor cerca y sin boli, huye', () {
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(1200, 1000, it: true)],
      );
      expect(b.currentState, BotAIState.flee);
    });

    test('histéresis: huyendo sigue huyendo hasta 1.25 veces el radio', () {
      final me = PintaPlayerState(id: 'yo');
      final b = cerebro();
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: me,
        others: [otro(1200, 1000, it: true)],
      );
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: me,
        others: [otro(1360, 1000, it: true)],
      );
      expect(b.currentState, BotAIState.flee);

      final nuevo = cerebro();
      paso(
        nuevo,
        pos: Vector2(1000, 1000),
        me: me,
        others: [otro(1360, 1000, it: true)],
      );
      expect(nuevo.currentState, BotAIState.wander);
    });

    group('boli', () {
      final arena = arenaVacia(boli: [BoliZone(Vector2(900, 1000), 70)]);
      final cercano = [otro(1150, 1000, it: true)];

      test('con boli cerca y preferencia total, va al boli', () {
        final b = cerebro(personality: const BotPersonality(boliPreference: 1));
        final d = paso(
          b,
          pos: Vector2(1000, 1000),
          me: PintaPlayerState(id: 'yo'),
          others: cercano,
          arena: arena,
        );
        expect(b.currentState, BotAIState.seekBoli);
        expect(d.moveDirection.x, closeTo(-1, 0.01));
      });

      test('sin preferencia por el boli, huye', () {
        final b = cerebro(personality: const BotPersonality(boliPreference: 0));
        paso(
          b,
          pos: Vector2(1000, 1000),
          me: PintaPlayerState(id: 'yo'),
          others: cercano,
          arena: arena,
        );
        expect(b.currentState, BotAIState.flee);
      });

      test('con el boli en cooldown, huye', () {
        final b = cerebro(personality: const BotPersonality(boliPreference: 1));
        paso(
          b,
          pos: Vector2(1000, 1000),
          me: PintaPlayerState(id: 'yo')..boliCooldown = 4,
          others: cercano,
          arena: arena,
        );
        expect(b.currentState, BotAIState.flee);
      });
    });
  });

  group('persecución', () {
    test('apunta a la posición predicha del objetivo', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1300, 1000, vy: 400)],
      );
      final esperado = Vector2(300, 100).normalized();
      expect(d.moveDirection.x, closeTo(esperado.x, 0.01));
      expect(d.moveDirection.y, closeTo(esperado.y, 0.01));
    });

    test('persigue al pintable más cercano e ignora al inmune', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1050, 1000, immunity: 2), otro(1000, 1300)],
      );
      expect(d.moveDirection.x, closeTo(0, 0.01));
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });

    test('sin nadie pintable sigue moviéndose', () {
      final b = cerebro();
      final d = paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1050, 1000, immunity: 2), otro(900, 1000, inBoli: true)],
      );
      expect(b.currentState, BotAIState.chase);
      expect(d.moveDirection.length, closeTo(1, 0.01));
    });

    test('hace dive cuando el objetivo está a media distancia', () {
      final b = cerebro(personality: const BotPersonality(diveChance: 1));
      final me = PintaPlayerState(id: 'yo')..isIt = true;
      var dives = 0;
      for (var i = 0; i < 60; i++) {
        final d = paso(
          b,
          pos: Vector2(1000, 1000),
          me: me,
          others: [otro(1080, 1000)],
          dt: 1 / 60,
        );
        if (d.shouldDive) dives++;
      }
      expect(dives, greaterThan(0));
    });

    test('no hace dive cuando el objetivo está lejos', () {
      final b = cerebro(personality: const BotPersonality(diveChance: 1));
      final me = PintaPlayerState(id: 'yo')..isIt = true;
      for (var i = 0; i < 60; i++) {
        final d = paso(
          b,
          pos: Vector2(1000, 1000),
          me: me,
          others: [otro(1300, 1000)],
          dt: 1 / 60,
        );
        expect(d.shouldDive, isFalse);
      }
    });
  });

  group('huida', () {
    test('se aleja de dos perseguidores a la vez', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(900, 1000, it: true), otro(1000, 900, it: true)],
      );
      expect(d.moveDirection.x, greaterThan(0.5));
      expect(d.moveDirection.y, greaterThan(0.5));
    });

    test('pegado a la pared izquierda escapa a lo largo de ella', () {
      final d = paso(
        cerebro(),
        pos: Vector2(20, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(120, 1000, it: true)],
      );
      expect(d.moveDirection.x, greaterThanOrEqualTo(0));
      expect(d.moveDirection.length, closeTo(1, 0.01));
    });

    test('arrinconado en una esquina no se queda quieto', () {
      final d = paso(
        cerebro(),
        pos: Vector2(30, 30),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(120, 120, it: true)],
      );
      expect(d.moveDirection.x, greaterThanOrEqualTo(0));
      expect(d.moveDirection.y, greaterThanOrEqualTo(0));
      expect(d.moveDirection.length, closeTo(1, 0.01));
    });

    test('con el perseguidor encima no produce NaN', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [otro(1000, 1000, it: true)],
      );
      expect(d.moveDirection.x.isNaN, isFalse);
      expect(d.moveDirection.y.isNaN, isFalse);
    });
  });

  group('en boli', () {
    test('se queda quieto mientras le queda tiempo', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')
          ..isInBoli = true
          ..boliRemaining = 2,
        others: [otro(1100, 1000, it: true)],
      );
      expect(d.moveDirection.length, 0);
    });

    test('sale huyendo cuando quedan menos de 0.45 s', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')
          ..isInBoli = true
          ..boliRemaining = 0.3,
        others: [otro(1100, 1000, it: true)],
      );
      expect(d.moveDirection.x, lessThan(0));
    });
  });

  group('obstáculos', () {
    test('salta una banca saltable que tiene adelante', () {
      final arena = arenaVacia(
        obstacles: [
          RectObstacle(Vector2(1000, 1000), Vector2(60, 18), isJumpable: true),
        ],
      );
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 920),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1000, 1300)],
        arena: arena,
      );
      expect(d.shouldJump, isTrue);
    });

    test('rodea un obstáculo sólido en vez de frenar', () {
      final arena = arenaVacia(
        obstacles: [RectObstacle(Vector2(1000, 1000), Vector2(70, 50))],
      );
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 880),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [otro(1000, 1300)],
        arena: arena,
      );
      expect(d.shouldJump, isFalse);
      expect(d.moveDirection.x.abs(), greaterThan(0.3));
    });
  });

  group('deambular', () {
    test('nunca produce NaN y siempre se mueve', () {
      final b = cerebro();
      final arena = ArenaDefinition.plaza();
      final me = PintaPlayerState(id: 'yo');
      for (var i = 0; i < 200; i++) {
        final d = paso(
          b,
          pos: Vector2(400, 400),
          me: me,
          arena: arena,
          dt: 0.05,
        );
        expect(d.moveDirection.x.isNaN, isFalse);
        expect(d.moveDirection.length, closeTo(1, 0.01));
      }
    });

    test('con la misma semilla decide lo mismo', () {
      final a = cerebro(seed: 42);
      final b = cerebro(seed: 42);
      final arena = ArenaDefinition.plaza();
      final me = PintaPlayerState(id: 'yo');
      for (var i = 0; i < 50; i++) {
        final da = paso(
          a,
          pos: Vector2(400, 400),
          me: me,
          arena: arena,
          dt: 0.05,
        );
        final db = paso(
          b,
          pos: Vector2(400, 400),
          me: me,
          arena: arena,
          dt: 0.05,
        );
        expect(da.moveDirection.x, db.moveDirection.x);
        expect(da.moveDirection.y, db.moveDirection.y);
      }
    });
  });

  test('un eliminado no hace nada', () {
    final d = paso(
      cerebro(personality: const BotPersonality(diveChance: 1)),
      pos: Vector2(1000, 1000),
      me: PintaPlayerState(id: 'yo')
        ..isIt = true
        ..isEliminated = true,
      others: [otro(1080, 1000)],
    );
    expect(d.moveDirection.length, 0);
    expect(d.shouldDive, isFalse);
    expect(d.shouldJump, isFalse);
  });

  group('rescate (pinta congelada)', () {
    test('sin perseguidores cerca va a descongelar al compañero', () {
      final b = cerebro();
      final frio = PintaPlayerState(id: 'f')..isFrozen = true;
      final d = paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [
          BotPerceptionPlayer(Vector2(1000, 1300), Vector2.zero(), frio),
          otro(1800, 1800, it: true),
        ],
      );
      expect(b.currentState, BotAIState.rescue);
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });

    test('con un perseguidor cerca prefiere huir', () {
      final b = cerebro();
      final frio = PintaPlayerState(id: 'f')..isFrozen = true;
      paso(
        b,
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo'),
        others: [
          BotPerceptionPlayer(Vector2(1000, 1300), Vector2.zero(), frio),
          otro(1150, 1000, it: true),
        ],
      );
      expect(b.currentState, BotAIState.flee);
    });

    test('un bot congelado no hace nada', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isFrozen = true,
        others: [otro(1100, 1000, it: true)],
      );
      expect(d.moveDirection.length, 0);
      expect(d.shouldJump, isFalse);
    });

    test('el perseguidor no persigue congelados', () {
      final frio = PintaPlayerState(id: 'f')..isFrozen = true;
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [
          BotPerceptionPlayer(Vector2(1050, 1000), Vector2.zero(), frio),
          otro(1000, 1300),
        ],
      );
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });
  });

  group('pinta colores', () {
    test('sin perseguidor encima va a pararse en el color seguro', () {
      final b = cerebro();
      final d = b.update(
        dt: 1,
        myPos: Vector2(1000, 1000),
        myState: PintaPlayerState(id: 'yo'),
        others: [otro(1800, 1800, it: true)],
        arena: arenaVacia(),
        context: BotContext(safeSpot: Vector2(1000, 1200)),
      );
      expect(b.currentState, BotAIState.seekColor);
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });

    test('ya sobre el color seguro se queda quieto', () {
      final b = cerebro();
      final d = b.update(
        dt: 1,
        myPos: Vector2(1000, 1000),
        myState: PintaPlayerState(id: 'yo')..isOnSafeColor = true,
        others: [otro(1100, 1000, it: true)],
        arena: arenaVacia(),
        context: BotContext(safeSpot: Vector2(1005, 1000)),
      );
      expect(b.currentState, BotAIState.seekColor);
      expect(d.moveDirection.length, 0);
    });

    test('si el color seguro queda muy lejos sigue huyendo', () {
      final b = cerebro();
      b.update(
        dt: 1,
        myPos: Vector2(100, 100),
        myState: PintaPlayerState(id: 'yo'),
        others: [otro(200, 100, it: true)],
        arena: arenaVacia(),
        context: BotContext(safeSpot: Vector2(1900, 1900)),
      );
      expect(b.currentState, BotAIState.flee);
    });

    test('el perseguidor ignora a quien está a salvo', () {
      final salvo = PintaPlayerState(id: 's')..isOnSafeColor = true;
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: PintaPlayerState(id: 'yo')..isIt = true,
        others: [
          BotPerceptionPlayer(Vector2(1050, 1000), Vector2.zero(), salvo),
          otro(1000, 1300),
        ],
      );
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });
  });

  group('pinta con balón', () {
    PintaPlayerState jugadorDe(TeamId team, {bool ball = false}) =>
        PintaPlayerState(id: team.name)
          ..team = team
          ..hasBall = ball
          ..isIt = ball && team == TeamId.atacantes;

    BotPerceptionPlayer en(double x, double y, PintaPlayerState s) =>
        BotPerceptionPlayer(Vector2(x, y), Vector2.zero(), s);

    test('el portador no persigue a sus compañeros', () {
      final d = paso(
        cerebro(),
        pos: Vector2(1000, 1000),
        me: jugadorDe(TeamId.atacantes, ball: true),
        others: [
          en(1050, 1000, jugadorDe(TeamId.atacantes)),
          en(1000, 1300, jugadorDe(TeamId.defensores)),
        ],
      );
      expect(d.moveDirection.y, closeTo(1, 0.01));
    });

    test('un atacante sin balón va a buscar el balón suelto', () {
      final b = cerebro();
      final d = b.update(
        dt: 1,
        myPos: Vector2(1000, 1000),
        myState: jugadorDe(TeamId.atacantes),
        others: [en(1500, 1000, jugadorDe(TeamId.defensores))],
        arena: arenaVacia(),
        context: BotContext(looseBall: Vector2(1000, 700)),
      );
      expect(b.currentState, BotAIState.fetchBall);
      expect(d.moveDirection.y, closeTo(-1, 0.01));
    });

    test('un atacante sin balón se acerca a los defensores', () {
      final b = cerebro();
      final d = paso(
        b,
        pos: Vector2(1000, 1000),
        me: jugadorDe(TeamId.atacantes),
        others: [
          en(1400, 1000, jugadorDe(TeamId.defensores)),
          en(1000, 1300, jugadorDe(TeamId.atacantes, ball: true)),
        ],
      );
      expect(b.currentState, BotAIState.support);
      expect(d.moveDirection.x, closeTo(1, 0.01));
    });

    test('un defensor no rescata a sus compañeros fuera', () {
      final b = cerebro();
      final fuera = jugadorDe(TeamId.defensores)..isFrozen = true;
      b.update(
        dt: 1,
        myPos: Vector2(1000, 1000),
        myState: jugadorDe(TeamId.defensores),
        others: [en(1000, 1200, fuera)],
        arena: arenaVacia(),
        context: const BotContext(canRescue: false),
      );
      expect(b.currentState, BotAIState.wander);
    });

    test('pasa a un compañero bastante más cerca de un defensor', () {
      final b = cerebro();
      final me = jugadorDe(TeamId.atacantes, ball: true);
      final others = [
        en(1500, 1000, jugadorDe(TeamId.defensores)),
        en(1350, 1000, jugadorDe(TeamId.atacantes)),
      ];
      BotDecision d = paso(b, pos: Vector2(900, 1000), me: me, others: others);
      // Pasa al cumplir el tiempo mínimo con el balón.
      for (var i = 0; i < 20 && d.passTarget == null; i++) {
        d = paso(b, pos: Vector2(900, 1000), me: me, others: others, dt: 0.1);
      }
      expect(d.passTarget, isNotNull);
      expect(d.passTarget!.x, closeTo(1350, 1));
    });

    test('no pasa si ningún compañero queda mejor ubicado', () {
      final b = cerebro();
      final me = jugadorDe(TeamId.atacantes, ball: true);
      final others = [
        en(1100, 1000, jugadorDe(TeamId.defensores)),
        en(600, 1000, jugadorDe(TeamId.atacantes)),
      ];
      for (var i = 0; i < 20; i++) {
        final d = paso(
          b,
          pos: Vector2(900, 1000),
          me: me,
          others: others,
          dt: 0.1,
        );
        expect(d.passTarget, isNull);
      }
    });
  });
}
