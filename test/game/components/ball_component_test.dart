import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/components/ball_component.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

PlayerComponent jugador(String id, double x, double y, TeamId team) {
  return PlayerComponent(
    state: PintaPlayerState(id: id)..team = team,
    config: const PintaVariantConfig(variant: PintaVariant.balonEquipos),
    displayName: id,
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(x, y),
  );
}

ArenaDefinition arenaVacia({List<RectObstacle> obstacles = const []}) =>
    ArenaDefinition(
      name: 'test',
      size: Vector2(1000, 1000),
      obstacles: obstacles,
      boliZones: const [],
    );

void simular(
  BallComponent b,
  List<PlayerComponent> ps,
  ArenaDefinition arena,
  double segundos,
) {
  for (var i = 0; i < (segundos / 0.02).ceil(); i++) {
    b.step(0.02, ps, arena);
  }
}

void main() {
  final arena = arenaVacia();

  test('quien lo lleva lo arrastra y queda marcado con hasBall', () {
    final a = jugador('a', 200, 200, TeamId.atacantes);
    final b = BallComponent()..giveTo(a);
    a.position.setValues(300, 300);
    b.step(0.02, [a], arena);
    expect(a.state.hasBall, isTrue);
    expect(b.position.distanceTo(a.position), lessThan(25));
  });

  test('un pase llega al compañero, que pasa a llevarlo', () {
    final a = jugador('a', 200, 500, TeamId.atacantes);
    final c = jugador('c', 500, 500, TeamId.atacantes);
    final b = BallComponent()..giveTo(a);
    expect(b.passTowards(c.position), isTrue);
    expect(b.isLoose, isTrue);

    simular(b, [a, c], arena, 1);
    expect(b.carrier, same(c));
    expect(c.state.hasBall, isTrue);
    expect(a.state.hasBall, isFalse);
  });

  test('quien pasa no lo recoge de inmediato', () {
    final a = jugador('a', 200, 500, TeamId.atacantes);
    final b = BallComponent()..giveTo(a);
    b.passTowards(Vector2(210, 500));
    b.step(0.02, [a], arena);
    expect(b.isLoose, isTrue);
  });

  test('sin pases el balón suelto se frena', () {
    final b = BallComponent(position: Vector2(500, 500));
    b.velocity.setValues(300, 0);
    simular(b, [], arena, 1);
    expect(b.velocity.length, 0);
    expect(b.position.x, lessThan(500 + 300));
  });

  test('rebota en las paredes y no sale de la arena', () {
    final b = BallComponent(position: Vector2(980, 500));
    b.velocity.setValues(600, 0);
    simular(b, [], arena, 0.1);
    expect(b.velocity.x, lessThan(0));
    expect(b.position.x, lessThanOrEqualTo(1000 - BallComponent.radius));
  });

  test('rebota en un obstáculo', () {
    final muro = RectObstacle(Vector2(600, 500), Vector2(20, 100));
    final conMuro = arenaVacia(obstacles: [muro]);
    final b = BallComponent(position: Vector2(540, 500));
    b.velocity.setValues(600, 0);
    simular(b, [], conMuro, 0.1);
    expect(b.velocity.x, lessThan(0));
    expect(b.position.x, lessThan(muro.left));
  });

  test('un defensor no lo recoge: lo patea lejos', () {
    final d = jugador('d', 500, 500, TeamId.defensores);
    final b = BallComponent(position: Vector2(520, 500));
    b.step(0.02, [d], arena);
    expect(b.isLoose, isTrue);
    expect(b.velocity.x, greaterThan(0));
    expect(d.state.hasBall, isFalse);
  });

  test('un defensor fuera no lo toca', () {
    final d = jugador('d', 500, 500, TeamId.defensores)..state.isFrozen = true;
    final b = BallComponent(position: Vector2(520, 500));
    b.step(0.02, [d], arena);
    expect(b.velocity.length, 0);
  });

  test('se suelta si quien lo lleva queda eliminado', () {
    final a = jugador('a', 200, 200, TeamId.atacantes);
    final b = BallComponent()..giveTo(a);
    a.state.isEliminated = true;
    b.step(0.02, [a], arena);
    expect(b.isLoose, isTrue);
    expect(a.state.hasBall, isFalse);
  });

  group('aimPass', () {
    final desde = Vector2(0, 0);

    test('elige al compañero dentro del cono', () {
      final t = aimPass(desde, Vector2(1, 0), [
        Vector2(0, 300),
        Vector2(300, 60),
      ]);
      expect(t, Vector2(300, 60));
    });

    test('sin nadie en el cono sigue la dirección apuntada', () {
      final t = aimPass(desde, Vector2(1, 0), [Vector2(0, 300)]);
      expect(t.y, closeTo(0, 1e-9));
      expect(t.x, greaterThan(0));
    });

    test('ignora a los compañeros demasiado lejos', () {
      final t = aimPass(desde, Vector2(1, 0), [Vector2(900, 0)]);
      expect(t, isNot(Vector2(900, 0)));
    });

    test('sin dirección pasa al compañero más cercano', () {
      final t = aimPass(desde, Vector2.zero(), [
        Vector2(400, 0),
        Vector2(0, 200),
      ]);
      expect(t, Vector2(0, 200));
    });
  });
}
