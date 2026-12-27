import 'package:material_ui/material_ui.dart';

import '../../game/participant.dart';

/// Cuadrícula de fin de ronda: clasificados en verde, eliminados en rojo.
class RoundResultOverlay extends StatelessWidget {
  const RoundResultOverlay({
    super.key,
    required this.roundNumber,
    required this.headline,
    required this.qualified,
    required this.eliminated,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  static const Color qualifiedColor = Color(0xFF43A047);
  static const Color eliminatedColor = Color(0xFFE53935);

  final int roundNumber;
  final String headline;
  final List<Participant> qualified;
  final List<Participant> eliminated;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xE6102A14),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ronda $roundNumber',
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFFEB3B),
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in qualified)
                        _PlayerChip(participant: p, qualified: true),
                      for (final p in eliminated)
                        _PlayerChip(participant: p, qualified: false),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (secondaryLabel != null && onSecondary != null)
                        OutlinedButton(
                          onPressed: onSecondary,
                          child: Text(secondaryLabel!),
                        ),
                      ElevatedButton(
                        onPressed: onPrimary,
                        child: Text(primaryLabel),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerChip extends StatelessWidget {
  const _PlayerChip({required this.participant, required this.qualified});

  final Participant participant;
  final bool qualified;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 110,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: qualified
            ? RoundResultOverlay.qualifiedColor
            : RoundResultOverlay.eliminatedColor,
        borderRadius: BorderRadius.circular(12),
        border: participant.isHuman
            ? Border.all(color: const Color(0xFFFFEB3B), width: 3)
            : null,
      ),
      child: Row(
        children: [
          CircleAvatar(radius: 8, backgroundColor: participant.color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              participant.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFFFFFF),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
