/// Sonidos del juego. Los archivos están en `assets/audio/`.
enum GameSound {
  jump('jump.wav'),
  dive('dive.wav'),
  tag('tag.wav'),
  pass('pass.wav'),
  pickup('pickup.wav'),
  boli('boli.wav');

  const GameSound(this.file);

  final String file;
}

/// Lo que efectivamente reproduce audio. Se reemplaza en los tests.
abstract interface class AudioBackend {
  Future<void> preload(List<String> files);
  void play(String file, double volume);
}

/// Punto único para disparar sonidos; se puede silenciar.
class SoundManager {
  SoundManager({required this.backend, this.enabled = true, this.volume = 0.7});

  /// Tiempo mínimo entre dos veces el mismo sonido, para no saturar
  /// cuando muchos bots saltan a la vez.
  static const double minGapSec = 0.06;

  final AudioBackend backend;
  bool enabled;
  double volume;

  final Map<GameSound, double> _lastPlayed = {};
  double _clock = 0;

  Future<void> preload() async {
    if (!enabled) return;
    await backend.preload([for (final s in GameSound.values) s.file]);
  }

  /// Avanza el reloj que limita las repeticiones.
  void update(double dt) => _clock += dt;

  void play(GameSound sound, {double volumeScale = 1}) {
    if (!enabled || volume <= 0) return;
    final last = _lastPlayed[sound];
    if (last != null && _clock - last < minGapSec) return;
    _lastPlayed[sound] = _clock;
    backend.play(sound.file, (volume * volumeScale).clamp(0.0, 1.0));
  }
}

/// Backend que no suena: para tests y para cuando el audio falla.
class SilentAudioBackend implements AudioBackend {
  const SilentAudioBackend();

  @override
  Future<void> preload(List<String> files) async {}

  @override
  void play(String file, double volume) {}
}
