import 'dart:math';

/// Colores de las baldosas en pinta colores.
enum TileColor { rojo, azul, amarillo, verde }

enum ColorPhase {
  /// Ya se anunció el color pero todavía no protege.
  warning,

  /// Solo quien pisa el color anunciado está a salvo.
  active,
}

/// Anunciador de pinta colores: avisa un color, lo deja activo y vuelve a
/// empezar con otro distinto.
class ColorCycle {
  ColorCycle({required Random rng, this.warningSec = 3.5, this.activeSec = 8.5})
    : _rng = rng,
      current = TileColor.values[rng.nextInt(TileColor.values.length)],
      phaseRemaining = warningSec;

  final double warningSec;
  final double activeSec;
  final Random _rng;

  TileColor current;
  ColorPhase phase = ColorPhase.warning;
  double phaseRemaining;

  double get cycleSec => warningSec + activeSec;

  /// True si [color] protege en este momento.
  bool protects(TileColor? color) =>
      phase == ColorPhase.active && color == current;

  void update(double dt) {
    if (dt <= 0) return;
    phaseRemaining -= dt;
    while (phaseRemaining <= 0) {
      if (phase == ColorPhase.warning) {
        phase = ColorPhase.active;
        phaseRemaining += activeSec;
      } else {
        phase = ColorPhase.warning;
        phaseRemaining += warningSec;
        current = _nextColor();
      }
    }
  }

  TileColor _nextColor() {
    final options = TileColor.values.where((c) => c != current).toList();
    return options[_rng.nextInt(options.length)];
  }
}
