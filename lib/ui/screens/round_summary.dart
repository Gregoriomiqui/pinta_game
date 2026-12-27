import 'package:material_ui/material_ui.dart';

import '../../game/core/tournament_controller.dart';
import '../../game/participant.dart';

/// Podio y resumen del torneo.
class TournamentSummaryScreen extends StatelessWidget {
  const TournamentSummaryScreen({
    super.key,
    required this.podium,
    required this.humanPlacement,
    required this.totalPlayers,
    required this.humanStats,
    required this.onHome,
  });

  /// Los mejores, del primero hacia abajo (hasta 3).
  final List<Participant> podium;

  /// Puesto del humano (1 = ganador).
  final int humanPlacement;
  final int totalPlayers;
  final PlayerStats humanStats;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final winner = podium.first;
    final headline = winner.isHuman
        ? '¡GANASTE EL TORNEO!'
        : '¡${winner.name} ganó el torneo!';

    return ColoredBox(
      color: const Color(0xFF102A14),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFFFEB3B),
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (podium.length > 1) _Step(podium[1], place: 2),
                    _Step(podium[0], place: 1),
                    if (podium.length > 2) _Step(podium[2], place: 3),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Quedaste en el puesto $humanPlacement de $totalPlayers',
                  style: _stat(20),
                ),
                const SizedBox(height: 8),
                Text('Pintas dadas: ${humanStats.tagsGiven}', style: _stat(16)),
                Text(
                  'Segundos llevándola: '
                  '${humanStats.secondsAsIt.round()}',
                  style: _stat(16),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: onHome,
                  child: const Text('Volver al inicio'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.participant, {required this.place});

  final Participant participant;
  final int place;

  @override
  Widget build(BuildContext context) {
    final height = switch (place) {
      1 => 120.0,
      2 => 85.0,
      _ => 60.0,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 18, backgroundColor: participant.color),
          const SizedBox(height: 4),
          Text(participant.name, style: _stat(14)),
          const SizedBox(height: 4),
          Container(
            width: 90,
            height: height,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFF6D4C41),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Text('$place°', style: _stat(28)),
          ),
        ],
      ),
    );
  }
}

TextStyle _stat(double size) => TextStyle(
  color: const Color(0xFFFFFFFF),
  fontSize: size,
  fontWeight: FontWeight.bold,
);
