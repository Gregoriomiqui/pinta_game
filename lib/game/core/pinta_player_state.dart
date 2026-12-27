/// Pinta con balón: a qué equipo pertenece cada jugador.
enum TeamId { ninguno, atacantes, defensores }

class PintaPlayerState {
  PintaPlayerState({required this.id, this.health = 100});

  final String id;

  bool isIt = false;
  bool isEliminated = false;
  bool isInBoli = false;

  /// Pinta congelada: no se mueve hasta que un compañero lo descongele.
  /// En pinta con balón marca al defensor que quedó fuera.
  bool isFrozen = false;

  /// Pinta colores: está parado sobre el color que protege ahora.
  bool isOnSafeColor = false;

  /// Pinta con balón.
  TeamId team = TeamId.ninguno;
  bool hasBall = false;

  /// Power-ups: multiplicador de velocidad y cuánto le queda.
  double speedModifier = 1;
  double speedEffectTimer = 0;

  /// Power-ups: el escudo absorbe un toque mientras dure.
  bool hasShield = false;
  double shieldTimer = 0;

  double immunityTimer = 0;
  double boliRemaining = 0;
  double boliCooldown = 0;
  double health;

  bool get canBeTagged =>
      !isIt &&
      !isEliminated &&
      !isInBoli &&
      !isFrozen &&
      !isOnSafeColor &&
      immunityTimer <= 0;
}
