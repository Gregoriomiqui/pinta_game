import 'package:material_ui/material_ui.dart';

import '../../game/core/pinta_config.dart';
import '../variant_labels.dart';

/// Carrusel horizontal que gira [laps] vueltas, desacelera y se detiene en
/// [selected]. Tras una breve pausa llama a [onSelected].
class ModeRouletteOverlay extends StatefulWidget {
  const ModeRouletteOverlay({
    super.key,
    required this.title,
    required this.selected,
    required this.onSelected,
    this.laps = 3,
    this.spinDuration = const Duration(milliseconds: 2800),
    this.holdDuration = const Duration(milliseconds: 700),
  });

  final String title;
  final PintaVariant selected;
  final ValueChanged<PintaVariant> onSelected;
  final int laps;
  final Duration spinDuration;
  final Duration holdDuration;

  static const List<PintaVariant> items = PintaVariant.values;
  static const double itemWidth = 180;
  static const double cardWidth = 160;

  @override
  State<ModeRouletteOverlay> createState() => _ModeRouletteOverlayState();
}

class _ModeRouletteOverlayState extends State<ModeRouletteOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: widget.spinDuration,
  );
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: widget.holdDuration,
  );
  late final Animation<double> _position;

  @override
  void initState() {
    super.initState();
    const items = ModeRouletteOverlay.items;
    final target = widget.laps * items.length + items.indexOf(widget.selected);
    _position = Tween<double>(
      begin: 0,
      end: target.toDouble(),
    ).animate(CurvedAnimation(parent: _spin, curve: Curves.easeOutCubic));
    _run();
  }

  Future<void> _run() async {
    await _spin.forward();
    await _hold.forward();
    if (mounted) widget.onSelected(widget.selected);
  }

  @override
  void dispose() {
    _spin.dispose();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF102A14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            widget.title,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Lo que viene...',
            style: TextStyle(color: Color(0xFFFFEB3B), fontSize: 16),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 150,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final center = constraints.maxWidth / 2;
                return AnimatedBuilder(
                  animation: _position,
                  builder: (context, _) => _buildStrip(center, _position.value),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          const Icon(Icons.arrow_drop_up, color: Color(0xFFFFEB3B), size: 48),
        ],
      ),
    );
  }

  Widget _buildStrip(double center, double position) {
    const items = ModeRouletteOverlay.items;
    const itemWidth = ModeRouletteOverlay.itemWidth;
    const cardWidth = ModeRouletteOverlay.cardWidth;
    final base = position.floor();

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        for (var k = -3; k <= 3; k++)
          Positioned(
            left: center + (base + k - position) * itemWidth - cardWidth / 2,
            top: 0,
            bottom: 0,
            width: cardWidth,
            child: _VariantCard(
              variant: items[(base + k) % items.length],
              highlighted: (base + k - position).abs() < 0.5,
            ),
          ),
      ],
    );
  }
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({required this.variant, required this.highlighted});

  final PintaVariant variant;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final color = variantColor(variant);
    return AnimatedScale(
      scale: highlighted ? 1.0 : 0.85,
      duration: const Duration(milliseconds: 120),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: highlighted ? color : color.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFFFFFFF),
            width: highlighted ? 4 : 1,
          ),
        ),
        child: Text(
          variantName(variant),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
