import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui/tournament_flow.dart';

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
      title: 'La Pinta',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: TournamentFlow()),
    );
  }
}
