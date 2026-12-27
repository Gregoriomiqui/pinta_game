import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onPlay,
    this.soundOn = true,
    this.onToggleSound,
  });

  final VoidCallback onPlay;
  final bool soundOn;

  /// Si es null no se muestra el botón de sonido.
  final VoidCallback? onToggleSound;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF1B3A1F),
      child: Stack(
        children: [
          if (onToggleSound != null)
            Positioned(
              top: 16,
              right: 16,
              child: SafeArea(
                child: IconButton(
                  tooltip: soundOn ? 'Silenciar' : 'Activar sonido',
                  onPressed: onToggleSound,
                  icon: Icon(
                    soundOn ? Icons.volume_up : Icons.volume_off,
                    color: const Color(0xFFFFFFFF),
                    size: 32,
                  ),
                ),
              ),
            ),
          _content(),
        ],
      ),
    );
  }

  Widget _content() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'LA PINTA',
            style: TextStyle(
              color: Color(0xFFFFEB3B),
              fontSize: 64,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Torneo de 16 jugadores · 3 rondas · 1 ganador',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 16),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: onPlay,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
            ),
            child: const Text('Jugar torneo', style: TextStyle(fontSize: 20)),
          ),
        ],
      ),
    );
  }
}
