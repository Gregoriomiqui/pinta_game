import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../core/color_cycle.dart';

/// Color de pantalla de cada baldosa.
Color tileColorValue(TileColor c) => switch (c) {
  TileColor.rojo => const Color(0xFFE53935),
  TileColor.azul => const Color(0xFF1E88E5),
  TileColor.amarillo => const Color(0xFFFDD835),
  TileColor.verde => const Color(0xFF43A047),
};

/// Pinta colores: el piso de la arena dividido en baldosas de colores.
class ColorTileGrid {
  ColorTileGrid({
    required this.size,
    required this.columns,
    required this.rows,
    required List<TileColor> tiles,
  }) : tiles = List.unmodifiable(tiles) {
    if (tiles.length != columns * rows) {
      throw ArgumentError('Se esperaban ${columns * rows} baldosas');
    }
  }

  /// Reparte los colores en partes iguales (±1) y los mezcla.
  factory ColorTileGrid.random(
    Vector2 size,
    Random rng, {
    int columns = 9,
    int rows = 6,
  }) {
    final count = columns * rows;
    final tiles = [
      for (var i = 0; i < count; i++)
        TileColor.values[i % TileColor.values.length],
    ]..shuffle(rng);
    return ColorTileGrid(
      size: size,
      columns: columns,
      rows: rows,
      tiles: tiles,
    );
  }

  final Vector2 size;
  final int columns;
  final int rows;

  /// Fila por fila, de arriba hacia abajo.
  final List<TileColor> tiles;

  double get tileWidth => size.x / columns;
  double get tileHeight => size.y / rows;

  TileColor colorOf(int column, int row) => tiles[row * columns + column];

  /// Color bajo [p], o null fuera de la arena.
  TileColor? colorAt(Vector2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= size.x || p.y >= size.y) return null;
    final c = (p.x / tileWidth).floor();
    final r = (p.y / tileHeight).floor();
    return colorOf(c, r);
  }

  Vector2 tileCenter(int column, int row) =>
      Vector2((column + 0.5) * tileWidth, (row + 0.5) * tileHeight);

  Rect tileRect(int column, int row) => Rect.fromLTWH(
    column * tileWidth,
    row * tileHeight,
    tileWidth,
    tileHeight,
  );

  /// Centro de la baldosa de [color] más cercana a [from], o null si no hay.
  Vector2? nearestTileCenter(Vector2 from, TileColor color) {
    Vector2? best;
    var bestDistSq = double.infinity;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < columns; c++) {
        if (colorOf(c, r) != color) continue;
        final center = tileCenter(c, r);
        final d = from.distanceToSquared(center);
        if (d < bestDistSq) {
          bestDistSq = d;
          best = center;
        }
      }
    }
    return best;
  }
}
