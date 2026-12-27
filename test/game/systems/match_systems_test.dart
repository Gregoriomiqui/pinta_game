import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/arena_definition.dart';
import 'package:pinta_game/game/arena/color_tile_grid.dart';
import 'package:pinta_game/game/components/player_component.dart';
import 'package:pinta_game/game/core/color_cycle.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';
import 'package:pinta_game/game/systems/match_systems.dart';

const config = PintaVariantConfig(variant: PintaVariant.clasica);

PlayerComponent jugador(String id, double x, double y) {
  return PlayerComponent(
    state: PintaPlayerState(id: id),
    config: config,
    displayName: id,
    baseColor: const Color(0xFF42A5F5),
    position: Vector2(x, y),
  );
}

RoundController crearRonda(List<PlayerComponent> ps) {
  return RoundController(
    mode: const PintaModeController(config),
    players: [for (final p in ps) p.state],
    qualifyTarget: 1,
    rng: Random(1),
  );
}

/// Ronda ya en fase de juego y sin nadie llevándola: cada test decide quién.
RoundController rondaEnJuego(List<PlayerComponent> ps) {
  final r = crearRonda(ps);
  for (var i = 0; i < 62; i++) {
    r.update(0.05);
  }
  expect(r.phase, RoundPhase.playing);
  for (final p in ps) {
    p.state.isIt = false;
  }
  return r;
}

void main() {
  final plaza = ArenaDefinition.plaza();

  group('resolveArenaCollisions', () {
    test('un obstáculo sólido empuja al jugador hacia afuera', () {
      // Kiosco: x 730..870, y 450..550.
      final p = jugador('a', 725, 500);
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(711, 0.01));
      expect(p.position.y, closeTo(500, 0.01));
    });

    test('una banca saltable bloquea a quien va por el suelo', () {
      final p = jugador('a', 300, 200);
      resolveArenaCollisions(p, plaza);
      expect(plaza.obstacles[1].containsPoint(p.position), isFalse);
    });

    test('una banca saltable deja pasar a quien va sobre 24 px', () {
      final p = jugador('a', 300, 200)..zHeight = 30;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(300, 0.01));
      expect(p.position.y, closeTo(200, 0.01));
    });

    test('el kiosco sólido bloquea aunque el jugador vaya saltando', () {
      final p = jugador('a', 725, 500)..zHeight = 40;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(711, 0.01));
    });

    test('nadie sale de la arena', () {
      final p = jugador('a', -50, 5000);
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(19, 0.01));
      expect(p.position.y, closeTo(981, 0.01));
    });

    test('un obstáculo pegado al borde no saca al jugador de la arena', () {
      final arena = ArenaDefinition(
        name: 'test',
        size: Vector2(400, 400),
        obstacles: [RectObstacle(Vector2(30, 200), Vector2(20, 50))],
        boliZones: [],
      );
      final p = jugador('a', 12, 200);
      resolveArenaCollisions(p, arena);
      expect(p.position.x, greaterThanOrEqualTo(19));
      expect(p.position.x, lessThanOrEqualTo(381));
    });

    test('un eliminado no se toca', () {
      final p = jugador('a', -50, 500)..state.isEliminated = true;
      resolveArenaCollisions(p, plaza);
      expect(p.position.x, closeTo(-50, 0.01));
    });
  });

  group('detectTags', () {
    test('dos jugadores que se tocan traspasan la pinta', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      final tags = detectTags([a, b], r);

      expect(tags, hasLength(1));
      expect(b.state.isIt, isTrue);
      expect(a.state.isIt, isFalse);
    });

    test('a más de dos radios de distancia no hay toque', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 150, 100);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });

    test('saltando por encima del perseguidor no hay toque', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100)..zHeight = 40;
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });

    test('no hay cadena de traspasos en el mismo frame', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final c = jugador('c', 160, 100);
      final r = rondaEnJuego([a, b, c]);
      a.state.isIt = true;

      final tags = detectTags([a, b, c], r);

      expect(tags, hasLength(1));
      expect(b.state.isIt, isTrue);
      expect(c.state.isIt, isFalse);
    });

    test('los eliminados no participan', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final c = jugador('c', 900, 900);
      final r = rondaEnJuego([a, b, c]);
      a.state.isIt = true;
      b.state.isEliminated = true;

      expect(detectTags([a, b, c], r), isEmpty);
    });

    test('durante la cuenta regresiva no hay toques', () {
      final a = jugador('a', 100, 100);
      final b = jugador('b', 130, 100);
      final r = crearRonda([a, b]);
      for (final p in [a, b]) {
        p.state.isIt = false;
      }
      a.state.isIt = true;

      expect(r.phase, RoundPhase.countdown);
      expect(detectTags([a, b], r), isEmpty);
      expect(b.state.isIt, isFalse);
    });
  });

  group('updateBoli', () {
    test('entrar a la zona activa el boli', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isTrue);
      expect(b.state.isInBoli, isFalse);
    });

    test('salir de la zona termina el boli y dispara el cooldown', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);
      updateBoli([a, b], plaza, r);

      a.position = Vector2(400, 500);
      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
      expect(a.state.boliCooldown, 10.0);
    });

    test('quedarse dentro con cooldown no vuelve a activar el boli', () {
      final a = jugador('a', 150, 500)..state.boliCooldown = 5;
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
    });

    test('quien la lleva no obtiene boli aunque esté en la zona', () {
      final a = jugador('a', 150, 500);
      final b = jugador('b', 900, 900);
      final r = rondaEnJuego([a, b]);
      a.state.isIt = true;

      updateBoli([a, b], plaza, r);

      expect(a.state.isInBoli, isFalse);
    });
  });

  group('contactos en pinta congelada', () {
    const congelada = PintaVariantConfig(variant: PintaVariant.congelada);

    RoundController rondaCongelada(List<PlayerComponent> ps) {
      final r = RoundController(
        mode: PintaModeController.forVariant(congelada),
        players: [for (final p in ps) p.state],
        qualifyTarget: 1,
        rng: Random(1),
      );
      for (var i = 0; i < 62; i++) {
        r.update(0.05);
      }
      for (final p in ps) {
        p.state.isIt = false;
      }
      return r;
    }

    test('una pinta informa al perseguidor como actor', () {
      final it = jugador('it', 100, 100);
      final b = jugador('b', 130, 100);
      final c = jugador('c', 900, 900);
      final r = rondaCongelada([it, b, c]);
      it.state.isIt = true;

      final eventos = detectTags([b, it, c], r);

      expect(eventos, hasLength(1));
      expect(eventos.single.isTag, isTrue);
      expect(eventos.single.actor, same(it));
      expect(b.state.isFrozen, isTrue);
    });

    test('un rescate no cuenta como pinta y actúa el que estaba libre', () {
      final frio = jugador('frio', 100, 100)..state.isFrozen = true;
      final libre = jugador('libre', 130, 100);
      final it = jugador('it', 900, 900);
      final r = rondaCongelada([frio, libre, it]);
      it.state.isIt = true;

      final eventos = detectTags([frio, libre, it], r);

      expect(eventos, hasLength(1));
      expect(eventos.single.isTag, isFalse);
      expect(eventos.single.actor, same(libre));
      expect(frio.state.isFrozen, isFalse);
    });
  });

  group('colores seguros', () {
    final grid = ColorTileGrid(
      size: Vector2(200, 100),
      columns: 2,
      rows: 1,
      tiles: const [TileColor.rojo, TileColor.azul],
    );

    ColorCycle cicloActivo(TileColor color) {
      final c = ColorCycle(rng: Random(1), warningSec: 1, activeSec: 100)
        ..current = color;
      c.update(1.01);
      expect(c.phase, ColorPhase.active);
      return c;
    }

    test('marca a quien pisa el color activo', () {
      final rojo = jugador('r', 50, 50);
      final azul = jugador('a', 150, 50);
      updateSafeColors([rojo, azul], grid, cicloActivo(TileColor.rojo));
      expect(rojo.state.isOnSafeColor, isTrue);
      expect(azul.state.isOnSafeColor, isFalse);
      expect(rojo.state.canBeTagged, isFalse);
    });

    test('durante el aviso todavía nadie está a salvo', () {
      final rojo = jugador('r', 50, 50);
      final c = ColorCycle(rng: Random(1))..current = TileColor.rojo;
      updateSafeColors([rojo], grid, c);
      expect(rojo.state.isOnSafeColor, isFalse);
    });

    test('al salir del color deja de estar a salvo', () {
      final p = jugador('r', 50, 50);
      final c = cicloActivo(TileColor.rojo);
      updateSafeColors([p], grid, c);
      p.position.x = 150;
      updateSafeColors([p], grid, c);
      expect(p.state.isOnSafeColor, isFalse);
    });

    test('sin grilla nadie está a salvo', () {
      final p = jugador('r', 50, 50)..state.isOnSafeColor = true;
      updateSafeColors([p], null, null);
      expect(p.state.isOnSafeColor, isFalse);
    });
  });
}
