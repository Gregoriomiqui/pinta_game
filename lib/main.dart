import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/audio/flame_audio_backend.dart';
import 'game/audio/sound_manager.dart';
import 'ui/tournament_flow.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final sound = SoundManager(backend: const FlameAudioBackend());
  // Si el audio no carga se juega igual, en silencio.
  sound.preload().ignore();
  runApp(PintaApp(sound: sound));
}

class PintaApp extends StatelessWidget {
  const PintaApp({super.key, this.sound});

  final SoundManager? sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'La Pinta',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: TournamentFlow(sound: sound)),
    );
  }
}
