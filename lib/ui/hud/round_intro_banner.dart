import 'package:material_ui/material_ui.dart';

import '../../game/core/pinta_config.dart';
import '../variant_labels.dart';

/// Presentación de la ronda durante la cuenta regresiva: nombre de la
/// variante, su objetivo y el número que va bajando.
class RoundIntroBanner extends StatelessWidget {
  const RoundIntroBanner({
    super.key,
    required this.variant,
    required this.countdownRemaining,
  });

  final PintaVariant variant;
  final double countdownRemaining;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xCC000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: variantColor(variant), width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            variantName(variant),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: variantColor(variant),
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            variantObjective(variant),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 16),
          ),
          const SizedBox(height: 12),
          Text(
            '${countdownRemaining.ceil()}',
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 56,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
