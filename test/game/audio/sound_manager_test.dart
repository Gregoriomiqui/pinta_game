import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/audio/sound_manager.dart';

class FakeBackend implements AudioBackend {
  final played = <(String, double)>[];
  final preloaded = <String>[];

  @override
  Future<void> preload(List<String> files) async => preloaded.addAll(files);

  @override
  void play(String file, double volume) => played.add((file, volume));
}

void main() {
  late FakeBackend backend;
  late SoundManager sound;

  setUp(() {
    backend = FakeBackend();
    sound = SoundManager(backend: backend, volume: 0.5);
  });

  test('reproduce el archivo de cada sonido con el volumen', () {
    sound.play(GameSound.tag);
    expect(backend.played, [('tag.wav', 0.5)]);
  });

  test('con el audio desactivado no llama al backend', () async {
    sound.enabled = false;
    sound.play(GameSound.jump);
    await sound.preload();
    expect(backend.played, isEmpty);
    expect(backend.preloaded, isEmpty);
  });

  test('precarga todos los sonidos', () async {
    await sound.preload();
    expect(backend.preloaded, [for (final s in GameSound.values) s.file]);
  });

  test('no repite el mismo sonido dos veces en el mismo instante', () {
    sound.play(GameSound.jump);
    sound.play(GameSound.jump);
    sound.play(GameSound.dive);
    expect(backend.played, hasLength(2));
    sound.update(0.1);
    sound.play(GameSound.jump);
    expect(backend.played, hasLength(3));
  });

  test('el volumen nunca pasa de 1', () {
    sound.volume = 0.9;
    sound.play(GameSound.pickup, volumeScale: 2);
    expect(backend.played.single.$2, 1.0);
  });

  test('cada sonido tiene su archivo en assets/audio', () {
    for (final s in GameSound.values) {
      expect(s.file, endsWith('.wav'));
    }
  });
}
