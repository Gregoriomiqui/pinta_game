import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/arena/color_tile_grid.dart';
import 'package:pinta_game/game/core/color_cycle.dart';

void main() {
  final grid = ColorTileGrid.random(Vector2(1600, 1000), Random(1));

  test('reparte los colores en partes casi iguales', () {
    expect(grid.tiles, hasLength(54));
    for (final c in TileColor.values) {
      final n = grid.tiles.where((t) => t == c).length;
      expect(n, inInclusiveRange(13, 14));
    }
  });

  test('es repetible con la semilla', () {
    final otra = ColorTileGrid.random(Vector2(1600, 1000), Random(1));
    expect(otra.tiles, grid.tiles);
  });

  test('colorAt lee la baldosa bajo el punto y null fuera de la arena', () {
    expect(grid.colorAt(Vector2(10, 10)), grid.colorOf(0, 0));
    expect(grid.colorAt(Vector2(1599, 999)), grid.colorOf(8, 5));
    expect(grid.colorAt(grid.tileCenter(4, 3)), grid.colorOf(4, 3));
    expect(grid.colorAt(Vector2(-1, 10)), isNull);
    expect(grid.colorAt(Vector2(1600, 10)), isNull);
  });

  test('nearestTileCenter devuelve la baldosa más cercana del color', () {
    final from = Vector2(800, 500);
    for (final c in TileColor.values) {
      final best = grid.nearestTileCenter(from, c)!;
      expect(grid.colorAt(best), c);
      for (var r = 0; r < grid.rows; r++) {
        for (var col = 0; col < grid.columns; col++) {
          if (grid.colorOf(col, r) != c) continue;
          expect(
            from.distanceTo(best),
            lessThanOrEqualTo(from.distanceTo(grid.tileCenter(col, r)) + 1e-9),
          );
        }
      }
    }
  });

  test('rechaza una cantidad de baldosas que no calza', () {
    expect(
      () => ColorTileGrid(
        size: Vector2(100, 100),
        columns: 2,
        rows: 2,
        tiles: const [TileColor.rojo],
      ),
      throwsArgumentError,
    );
  });
}
