import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';
import '../arena/color_tile_grid.dart';
import '../core/color_cycle.dart';

class ArenaComponent extends Component {
  ArenaComponent(this.arena, {this.grid, this.cycle}) : super(priority: -1000);

  final ArenaDefinition arena;

  /// Pinta colores: baldosas del piso y el anunciador que las resalta.
  final ColorTileGrid? grid;
  final ColorCycle? cycle;

  double _clock = 0;
  final Paint _tilePaint = Paint();
  static final Paint _tileEdge = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5;

  static final Paint _floor = Paint()..color = const Color(0xFF7CB342);
  static final Paint _border = Paint()
    ..color = const Color(0xFF33691E)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8;
  static final Paint _solid = Paint()..color = const Color(0xFF6D4C41);
  static final Paint _jumpable = Paint()..color = const Color(0xFFBCAAA4);
  static final Paint _boliFill = Paint()..color = const Color(0x5540C4FF);
  static final Paint _boliEdge = Paint()
    ..color = const Color(0xFF40C4FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;

  @override
  void render(Canvas canvas) {
    final bounds = Rect.fromLTWH(0, 0, arena.size.x, arena.size.y);
    canvas.drawRect(bounds, _floor);
    _renderTiles(canvas);
    canvas.drawRect(bounds, _border);

    for (final zone in arena.boliZones) {
      final c = Offset(zone.center.x, zone.center.y);
      canvas.drawCircle(c, zone.radius, _boliFill);
      canvas.drawCircle(c, zone.radius, _boliEdge);
    }

    for (final obs in arena.obstacles) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(obs.left, obs.top, obs.right, obs.bottom),
          const Radius.circular(8),
        ),
        obs.isJumpable ? _jumpable : _solid,
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  void _renderTiles(Canvas canvas) {
    final g = grid;
    if (g == null) return;
    final announced = cycle?.current;
    final phase = cycle?.phase;
    // Aviso: el color anunciado parpadea. Activo: se ve fuerte y el resto
    // se apaga.
    final pulse = 0.55 + 0.45 * sin(_clock * 12).abs();

    for (var r = 0; r < g.rows; r++) {
      for (var c = 0; c < g.columns; c++) {
        final color = g.colorOf(c, r);
        final highlighted = color == announced;
        final double alpha = switch (phase) {
          ColorPhase.warning => highlighted ? pulse : 0.55,
          ColorPhase.active => highlighted ? 1.0 : 0.25,
          null => 0.55,
        };
        final rect = g.tileRect(c, r).deflate(3);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
        _tilePaint.color = tileColorValue(color).withValues(alpha: alpha);
        canvas.drawRRect(rrect, _tilePaint);
        if (highlighted && phase == ColorPhase.active) {
          canvas.drawRRect(rrect, _tileEdge);
        }
      }
    }
  }
}
