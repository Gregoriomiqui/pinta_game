import 'dart:ui';

import 'package:flame/components.dart';

import '../arena/arena_definition.dart';

class ArenaComponent extends Component {
  ArenaComponent(this.arena) : super(priority: -1000);

  final ArenaDefinition arena;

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
}
