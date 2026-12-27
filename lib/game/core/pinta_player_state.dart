class PintaPlayerState {
  PintaPlayerState({required this.id, this.health = 100});

  final String id;

  bool isIt = false;
  bool isEliminated = false;
  bool isInBoli = false;

  /// Pinta congelada: no se mueve hasta que un compañero lo descongele.
  bool isFrozen = false;
  double immunityTimer = 0;
  double boliRemaining = 0;
  double boliCooldown = 0;
  double health;

  bool get canBeTagged =>
      !isIt && !isEliminated && !isInBoli && !isFrozen && immunityTimer <= 0;
}
