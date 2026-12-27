import 'package:flame_audio/flame_audio.dart';

import 'sound_manager.dart';

/// Reproduce con `flame_audio` (archivos en `assets/audio/`).
class FlameAudioBackend implements AudioBackend {
  const FlameAudioBackend();

  @override
  Future<void> preload(List<String> files) async {
    await FlameAudio.audioCache.loadAll(files);
  }

  @override
  void play(String file, double volume) {
    // Un sonido que no carga no debe romper la partida.
    FlameAudio.play(file, volume: volume).ignore();
  }
}
