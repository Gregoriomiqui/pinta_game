import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/pinta_game.dart';
import 'ui/hud/pinta_hud_overlay.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const PintaApp());
}

class PintaApp extends StatelessWidget {
  const PintaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Pinta Game',
      debugShowCheckedModeBanner: false,
      home: PintaGameScreen(),
    );
  }
}

class PintaGameScreen extends StatefulWidget {
  const PintaGameScreen({super.key});

  @override
  State<PintaGameScreen> createState() => _PintaGameScreenState();
}

class _PintaGameScreenState extends State<PintaGameScreen> {
  int _roundNumber = 1;
  PintaGame _game = PintaGame();

  void _restart() {
    setState(() {
      _roundNumber++;
      _game = PintaGame();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<PintaGame>(
        key: ValueKey('round_$_roundNumber'),
        game: _game,
        overlayBuilderMap: {
          'hud': (context, game) => PintaHudOverlay(
            hud: game.hud,
            onJump: game.jump,
            onDive: game.dive,
            onRestart: _restart,
          ),
        },
        initialActiveOverlays: const ['hud'],
      ),
    );
  }
}
