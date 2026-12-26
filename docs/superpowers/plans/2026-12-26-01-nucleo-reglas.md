# Plan 1 — Núcleo de reglas de la pinta — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implementar en Dart puro las reglas de la pinta clásica (traspaso, inmunidad, boli, desgaste, sorteo de perseguidores y ciclo de ronda) con tests deterministas.

**Architecture:** Todo vive en `lib/game/core/` y no importa Flame ni Flutter. `PintaModeController` aplica las reglas sobre `PintaPlayerState`; `RoundController` es dueño del reloj, de las fases y del resultado. Los planes siguientes solo le informan contactos y le piden el estado.

**Tech Stack:** Dart 3.14, Flutter 3.47, `flutter_test`, Flame (solo se instala y verifica aquí; se usa desde el plan 2).

**Spec:** `docs/superpowers/specs/2026-12-26-pinta-game-design.md`

## Global Constraints

- `lib/game/core/` no importa `package:flame/...` ni `package:flutter/...` ni `package:material_ui/...`. Solo `dart:math` y archivos del propio directorio.
- Todo lo aleatorio recibe un `Random` por parámetro.
- Valores por defecto (copiados de la spec): ronda 75 s, inmunidad 3.0 s, boli 3.0 s, cooldown de boli 10.0 s, perseguidor ×1.07, boost de escape ×1.15, desgaste 5 HP/s, vida 100, cuenta regresiva 3 s.
- Perseguidores: `max(1, round(vivos / 5.5))`.
- `dt` por paso acotado a 0.1 s.
- Comando de tests: `flutter test`. Análisis: `flutter analyze` sin issues.
- Commits pequeños, uno por tarea, mensajes en formato `feat:` / `chore:` / `test:`.

## Review Focus

1. **Pico de `dt`** (la app vuelve de segundo plano con `dt` de varios segundos): un paso no puede descontar más de 0.1 s. → Test en Tarea 5.
2. **Menos jugadores que cupo** (ronda creada con vivos ≤ cupo): termina de inmediato, todos clasifican, nadie la lleva. → Test en Tarea 5.
3. **Corte por reloj con más perseguidores que cupos a eliminar:** solo se elimina hasta el cupo, empezando por el perseguidor con menos vida. → Test en Tarea 5.
4. **Dos eliminaciones en el mismo frame en el límite del cupo:** solo cae el primero; nunca quedan menos vivos que el cupo. → Test en Tarea 5.
5. **Contacto informado fuera de la fase de juego** (cuenta regresiva o ronda terminada): se ignora. → Test en Tarea 5.

## Estructura de archivos

| Archivo | Responsabilidad |
|---|---|
| `lib/game/core/pinta_config.dart` | Enums, `PintaVariantConfig`, `taggerCountFor` |
| `lib/game/core/pinta_player_state.dart` | Estado de reglas de un jugador |
| `lib/game/core/pinta_mode_controller.dart` | Traspaso, boli, timers, desgaste, sorteo |
| `lib/game/core/round_controller.dart` | Fases, reloj, fin de ronda, resultado |
| `test/game/core/*_test.dart` | Un archivo de test por archivo de código |

---

### Task 1: Preparar el proyecto

**Files:**
- Modify: `pubspec.yaml` (lo hace `flutter pub add`)
- Create: `.git/` (repositorio nuevo)

**Interfaces:**
- Consumes: nada.
- Produces: repositorio git en rama `main`, dependencia `flame` resuelta.

- [ ] **Step 1: Inicializar git**

```bash
git init -b main
git add -A
git commit -m "chore: plantilla inicial de Flutter"
```

- [ ] **Step 2: Agregar Flame**

Run: `flutter pub add flame`
Expected: termina con `Changed N dependencies!` y `pubspec.yaml` contiene `flame: ^1.36.0` o superior.

Si la resolución falla por incompatibilidad con el SDK, detente e informa el error completo: el resto de los planes depende de esta dependencia.

- [ ] **Step 3: Verificar que la plantilla sigue sana**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` y `All tests passed!`

- [ ] **Step 4: Commit**

```bash
git add pubspec.yaml pubspec.lock
git commit -m "chore: agregar flame"
```

---

### Task 2: Configuración y estado del jugador

**Files:**
- Create: `lib/game/core/pinta_config.dart`
- Create: `lib/game/core/pinta_player_state.dart`
- Test: `test/game/core/pinta_player_state_test.dart`

**Interfaces:**
- Consumes: nada.
- Produces:
  - `enum PintaVariant { clasica, mitosis, colores, balonEquipos, parkour, congelada }`
  - `class PintaVariantConfig` con campos `variant`, `roundDurationSec`, `countdownSec`, `immunityAfterTagSec`, `boliMaxDurationSec`, `boliCooldownSec`, `taggerSpeedMultiplier`, `escapeBoostMultiplier`, `drainHealthWhileIt`, `healthDrainPerSec`, `maxHealth`
  - `int taggerCountFor(int alivePlayers)`
  - `class PintaPlayerState` con `id`, `isIt`, `isEliminated`, `isInBoli`, `immunityTimer`, `boliRemaining`, `boliCooldown`, `health`, `bool get canBeTagged`

- [ ] **Step 1: Escribir el test que falla**

`test/game/core/pinta_player_state_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

void main() {
  group('PintaVariantConfig', () {
    test('usa los valores por defecto de la spec', () {
      const c = PintaVariantConfig(variant: PintaVariant.clasica);
      expect(c.roundDurationSec, 75);
      expect(c.countdownSec, 3);
      expect(c.immunityAfterTagSec, 3.0);
      expect(c.boliMaxDurationSec, 3.0);
      expect(c.boliCooldownSec, 10.0);
      expect(c.taggerSpeedMultiplier, 1.07);
      expect(c.escapeBoostMultiplier, 1.15);
      expect(c.drainHealthWhileIt, isTrue);
      expect(c.healthDrainPerSec, 5.0);
      expect(c.maxHealth, 100);
    });
  });

  group('taggerCountFor', () {
    test('un perseguidor por cada 5 a 6 jugadores, mínimo 1', () {
      expect(taggerCountFor(1), 1);
      expect(taggerCountFor(4), 1);
      expect(taggerCountFor(8), 1);
      expect(taggerCountFor(12), 2);
      expect(taggerCountFor(16), 3);
      expect(taggerCountFor(32), 6);
    });
  });

  group('PintaPlayerState.canBeTagged', () {
    test('un jugador libre puede ser pintado', () {
      expect(PintaPlayerState(id: 'a').canBeTagged, isTrue);
    });

    test('empieza con 100 de vida', () {
      expect(PintaPlayerState(id: 'a').health, 100);
    });

    test('no se puede pintar a quien la lleva', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a un eliminado', () {
      final p = PintaPlayerState(id: 'a')..isEliminated = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a quien está en boli', () {
      final p = PintaPlayerState(id: 'a')..isInBoli = true;
      expect(p.canBeTagged, isFalse);
    });

    test('no se puede pintar a quien tiene inmunidad', () {
      final p = PintaPlayerState(id: 'a')..immunityTimer = 0.1;
      expect(p.canBeTagged, isFalse);
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/game/core/pinta_player_state_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/core/pinta_config.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/core/pinta_config.dart`:

```dart
import 'dart:math';

enum PintaVariant { clasica, mitosis, colores, balonEquipos, parkour, congelada }

class PintaVariantConfig {
  const PintaVariantConfig({
    required this.variant,
    this.roundDurationSec = 75,
    this.countdownSec = 3,
    this.immunityAfterTagSec = 3.0,
    this.boliMaxDurationSec = 3.0,
    this.boliCooldownSec = 10.0,
    this.taggerSpeedMultiplier = 1.07,
    this.escapeBoostMultiplier = 1.15,
    this.drainHealthWhileIt = true,
    this.healthDrainPerSec = 5.0,
    this.maxHealth = 100,
  });

  final PintaVariant variant;
  final double roundDurationSec;
  final double countdownSec;
  final double immunityAfterTagSec;
  final double boliMaxDurationSec;
  final double boliCooldownSec;
  final double taggerSpeedMultiplier;
  final double escapeBoostMultiplier;
  final bool drainHealthWhileIt;
  final double healthDrainPerSec;
  final double maxHealth;
}

/// Un perseguidor por cada 5 a 6 jugadores vivos, mínimo 1.
int taggerCountFor(int alivePlayers) => max(1, (alivePlayers / 5.5).round());
```

`lib/game/core/pinta_player_state.dart`:

```dart
class PintaPlayerState {
  PintaPlayerState({required this.id, this.health = 100});

  final String id;

  bool isIt = false;
  bool isEliminated = false;
  bool isInBoli = false;
  double immunityTimer = 0;
  double boliRemaining = 0;
  double boliCooldown = 0;
  double health;

  bool get canBeTagged =>
      !isIt && !isEliminated && !isInBoli && immunityTimer <= 0;
}
```

- [ ] **Step 4: Correr el test y verificar que pasa**

Run: `flutter test test/game/core/pinta_player_state_test.dart`
Expected: PASS, 8 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/core/pinta_config.dart lib/game/core/pinta_player_state.dart test/game/core/pinta_player_state_test.dart
git commit -m "feat: configuración de variante y estado del jugador"
```

---

### Task 3: Traspaso de la pinta y boli

**Files:**
- Create: `lib/game/core/pinta_mode_controller.dart`
- Test: `test/game/core/pinta_mode_controller_test.dart`

**Interfaces:**
- Consumes: `PintaVariantConfig`, `PintaVariant`, `PintaPlayerState` (Tarea 2).
- Produces:
  - `class PintaModeController { const PintaModeController(this.config); final PintaVariantConfig config; }`
  - `bool handleContact(PintaPlayerState a, PintaPlayerState b)` — `true` si hubo traspaso.
  - `bool tryEnterBoli(PintaPlayerState p)` — `true` si entró.
  - `void leaveBoli(PintaPlayerState p)`

- [ ] **Step 1: Escribir el test que falla**

`test/game/core/pinta_mode_controller_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

void main() {
  const clasica = PintaModeController(
    PintaVariantConfig(variant: PintaVariant.clasica),
  );

  group('handleContact', () {
    test('quien la lleva se la traspasa al que toca', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');

      expect(clasica.handleContact(a, b), isTrue);
      expect(a.isIt, isFalse);
      expect(b.isIt, isTrue);
    });

    test('funciona igual sin importar el orden de los argumentos', () {
      final a = PintaPlayerState(id: 'a');
      final b = PintaPlayerState(id: 'b')..isIt = true;

      expect(clasica.handleContact(a, b), isTrue);
      expect(a.isIt, isTrue);
      expect(b.isIt, isFalse);
    });

    test('anti-devolución: quien la traspasó queda inmune 3 s', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');
      clasica.handleContact(a, b);

      expect(a.immunityTimer, 3.0);
      expect(clasica.handleContact(a, b), isFalse);
      expect(b.isIt, isTrue);
      expect(a.isIt, isFalse);
    });

    test('dos jugadores libres no se traspasan nada', () {
      final a = PintaPlayerState(id: 'a');
      final b = PintaPlayerState(id: 'b');
      expect(clasica.handleContact(a, b), isFalse);
    });

    test('dos perseguidores no se traspasan nada', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b')..isIt = true;
      expect(clasica.handleContact(a, b), isFalse);
      expect(a.isIt, isTrue);
      expect(b.isIt, isTrue);
    });

    test('un jugador consigo mismo no cuenta', () {
      final a = PintaPlayerState(id: 'a')..isIt = true;
      expect(clasica.handleContact(a, a), isFalse);
      expect(a.isIt, isTrue);
    });

    test('un eliminado ni pinta ni es pintado', () {
      final muerto = PintaPlayerState(id: 'a')
        ..isIt = true
        ..isEliminated = true;
      final b = PintaPlayerState(id: 'b');
      expect(clasica.handleContact(muerto, b), isFalse);
      expect(b.isIt, isFalse);
    });

    test('en mitosis el que pinta sigue llevándola', () {
      const mitosis = PintaModeController(
        PintaVariantConfig(variant: PintaVariant.mitosis),
      );
      final a = PintaPlayerState(id: 'a')..isIt = true;
      final b = PintaPlayerState(id: 'b');

      expect(mitosis.handleContact(a, b), isTrue);
      expect(a.isIt, isTrue);
      expect(b.isIt, isTrue);
      expect(a.immunityTimer, 0);
    });
  });

  group('boli', () {
    test('un jugador libre entra a boli por 3 s', () {
      final p = PintaPlayerState(id: 'a');
      expect(clasica.tryEnterBoli(p), isTrue);
      expect(p.isInBoli, isTrue);
      expect(p.boliRemaining, 3.0);
    });

    test('en boli no te pueden pintar', () {
      final it = PintaPlayerState(id: 'a')..isIt = true;
      final p = PintaPlayerState(id: 'b');
      clasica.tryEnterBoli(p);
      expect(clasica.handleContact(it, p), isFalse);
      expect(p.isIt, isFalse);
    });

    test('quien la lleva no puede pedir boli', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      expect(clasica.tryEnterBoli(p), isFalse);
      expect(p.isInBoli, isFalse);
    });

    test('no se puede pedir boli con cooldown', () {
      final p = PintaPlayerState(id: 'a')..boliCooldown = 0.5;
      expect(clasica.tryEnterBoli(p), isFalse);
    });

    test('un eliminado no puede pedir boli', () {
      final p = PintaPlayerState(id: 'a')..isEliminated = true;
      expect(clasica.tryEnterBoli(p), isFalse);
    });

    test('pedir boli estando en boli no reinicia el tiempo', () {
      final p = PintaPlayerState(id: 'a');
      clasica.tryEnterBoli(p);
      p.boliRemaining = 1.0;
      expect(clasica.tryEnterBoli(p), isFalse);
      expect(p.boliRemaining, 1.0);
    });

    test('salir de boli dispara el cooldown de 10 s', () {
      final p = PintaPlayerState(id: 'a');
      clasica.tryEnterBoli(p);
      clasica.leaveBoli(p);
      expect(p.isInBoli, isFalse);
      expect(p.boliRemaining, 0);
      expect(p.boliCooldown, 10.0);
    });

    test('leaveBoli fuera de boli no hace nada', () {
      final p = PintaPlayerState(id: 'a');
      clasica.leaveBoli(p);
      expect(p.boliCooldown, 0);
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/game/core/pinta_mode_controller_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/core/pinta_mode_controller.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/core/pinta_mode_controller.dart`:

```dart
import 'pinta_config.dart';
import 'pinta_player_state.dart';

class PintaModeController {
  const PintaModeController(this.config);

  final PintaVariantConfig config;

  /// Informa que [a] y [b] se están tocando. Devuelve true si hubo traspaso.
  bool handleContact(PintaPlayerState a, PintaPlayerState b) {
    if (identical(a, b)) return false;
    if (_canTag(a) && b.canBeTagged) return _applyTag(tagger: a, target: b);
    if (_canTag(b) && a.canBeTagged) return _applyTag(tagger: b, target: a);
    return false;
  }

  bool _canTag(PintaPlayerState p) => p.isIt && !p.isEliminated;

  bool _applyTag({
    required PintaPlayerState tagger,
    required PintaPlayerState target,
  }) {
    target.isIt = true;
    if (config.variant != PintaVariant.mitosis) {
      tagger.isIt = false;
      tagger.immunityTimer = config.immunityAfterTagSec;
    }
    return true;
  }

  bool tryEnterBoli(PintaPlayerState p) {
    if (p.isEliminated || p.isIt || p.isInBoli || p.boliCooldown > 0) {
      return false;
    }
    p.isInBoli = true;
    p.boliRemaining = config.boliMaxDurationSec;
    return true;
  }

  void leaveBoli(PintaPlayerState p) {
    if (!p.isInBoli) return;
    p.isInBoli = false;
    p.boliRemaining = 0;
    p.boliCooldown = config.boliCooldownSec;
  }
}
```

- [ ] **Step 4: Correr el test y verificar que pasa**

Run: `flutter test test/game/core/pinta_mode_controller_test.dart`
Expected: PASS, 16 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/core/pinta_mode_controller.dart test/game/core/pinta_mode_controller_test.dart
git commit -m "feat: traspaso de la pinta, anti-devolución y boli"
```

---

### Task 4: Timers, desgaste y sorteo de perseguidores

**Files:**
- Modify: `lib/game/core/pinta_mode_controller.dart`
- Test: `test/game/core/pinta_mode_update_test.dart`

**Interfaces:**
- Consumes: `PintaModeController` (Tarea 3), `taggerCountFor` (Tarea 2).
- Produces (métodos nuevos de `PintaModeController`):
  - `void updatePlayer(PintaPlayerState p, double dt)`
  - `List<PintaPlayerState> assignInitialTaggers(List<PintaPlayerState> players, Random rng)` — devuelve los sorteados.
  - `PintaPlayerState? ensureTagger(List<PintaPlayerState> players, Random rng)` — si ningún vivo la lleva, sortea uno y lo devuelve; si no, `null`.

- [ ] **Step 1: Escribir el test que falla**

`test/game/core/pinta_mode_update_test.dart`:

```dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';

List<PintaPlayerState> crearJugadores(int n) =>
    List.generate(n, (i) => PintaPlayerState(id: 'p$i'));

void main() {
  const mode = PintaModeController(
    PintaVariantConfig(variant: PintaVariant.clasica),
  );

  group('updatePlayer', () {
    test('la inmunidad baja con el tiempo y no pasa de cero', () {
      final p = PintaPlayerState(id: 'a')..immunityTimer = 3.0;
      mode.updatePlayer(p, 1.0);
      expect(p.immunityTimer, 2.0);
      mode.updatePlayer(p, 5.0);
      expect(p.immunityTimer, 0);
    });

    test('el boli expira a los 3 s y deja 10 s de cooldown', () {
      final p = PintaPlayerState(id: 'a');
      mode.tryEnterBoli(p);
      mode.updatePlayer(p, 2.0);
      expect(p.isInBoli, isTrue);
      mode.updatePlayer(p, 1.5);
      expect(p.isInBoli, isFalse);
      expect(p.boliRemaining, 0);
      expect(p.boliCooldown, 10.0);
    });

    test('cuando termina el cooldown se puede volver a pedir boli', () {
      final p = PintaPlayerState(id: 'a')..boliCooldown = 10.0;
      mode.updatePlayer(p, 9.0);
      expect(mode.tryEnterBoli(p), isFalse);
      mode.updatePlayer(p, 1.0);
      expect(mode.tryEnterBoli(p), isTrue);
    });

    test('quien la lleva pierde 5 de vida por segundo', () {
      final p = PintaPlayerState(id: 'a')..isIt = true;
      mode.updatePlayer(p, 2.0);
      expect(p.health, 90);
    });

    test('quien no la lleva no pierde vida', () {
      final p = PintaPlayerState(id: 'a');
      mode.updatePlayer(p, 2.0);
      expect(p.health, 100);
    });

    test('al llegar a 0 de vida queda eliminado y deja de llevarla', () {
      final p = PintaPlayerState(id: 'a', health: 4)..isIt = true;
      mode.updatePlayer(p, 1.0);
      expect(p.health, 0);
      expect(p.isEliminated, isTrue);
      expect(p.isIt, isFalse);
    });

    test('sin desgaste configurado no se pierde vida', () {
      const sinDesgaste = PintaModeController(
        PintaVariantConfig(
          variant: PintaVariant.clasica,
          drainHealthWhileIt: false,
        ),
      );
      final p = PintaPlayerState(id: 'a')..isIt = true;
      sinDesgaste.updatePlayer(p, 10.0);
      expect(p.health, 100);
    });

    test('un eliminado no cambia', () {
      final p = PintaPlayerState(id: 'a')
        ..isEliminated = true
        ..immunityTimer = 2.0;
      mode.updatePlayer(p, 1.0);
      expect(p.immunityTimer, 2.0);
    });
  });

  group('assignInitialTaggers', () {
    test('sortea 3 perseguidores entre 16', () {
      final players = crearJugadores(16);
      final elegidos = mode.assignInitialTaggers(players, Random(1));
      expect(elegidos, hasLength(3));
      expect(players.where((p) => p.isIt), hasLength(3));
    });

    test('con la misma semilla elige a los mismos', () {
      final a = crearJugadores(16);
      final b = crearJugadores(16);
      final idsA = mode.assignInitialTaggers(a, Random(7)).map((p) => p.id);
      final idsB = mode.assignInitialTaggers(b, Random(7)).map((p) => p.id);
      expect(idsA.toList(), idsB.toList());
    });

    test('no sortea eliminados', () {
      final players = crearJugadores(4);
      players[0].isEliminated = true;
      players[1].isEliminated = true;
      players[2].isEliminated = true;
      final elegidos = mode.assignInitialTaggers(players, Random(1));
      expect(elegidos.single.id, 'p3');
    });

    test('sin jugadores vivos devuelve lista vacía', () {
      final players = crearJugadores(2);
      for (final p in players) {
        p.isEliminated = true;
      }
      expect(mode.assignInitialTaggers(players, Random(1)), isEmpty);
    });
  });

  group('ensureTagger', () {
    test('si alguien vivo la lleva no hace nada', () {
      final players = crearJugadores(4);
      players[2].isIt = true;
      expect(mode.ensureTagger(players, Random(1)), isNull);
      expect(players.where((p) => p.isIt), hasLength(1));
    });

    test('si nadie la lleva sortea a un vivo', () {
      final players = crearJugadores(4);
      players[0].isEliminated = true;
      final nuevo = mode.ensureTagger(players, Random(1));
      expect(nuevo, isNotNull);
      expect(nuevo!.isEliminated, isFalse);
      expect(nuevo.isIt, isTrue);
    });

    test('el sorteado sale del boli sin cooldown', () {
      final players = crearJugadores(1);
      mode.tryEnterBoli(players[0]);
      final nuevo = mode.ensureTagger(players, Random(1));
      expect(nuevo!.isInBoli, isFalse);
      expect(nuevo.boliRemaining, 0);
    });

    test('sin vivos devuelve null', () {
      final players = crearJugadores(2);
      for (final p in players) {
        p.isEliminated = true;
      }
      expect(mode.ensureTagger(players, Random(1)), isNull);
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/game/core/pinta_mode_update_test.dart`
Expected: FAIL de compilación, `The method 'updatePlayer' isn't defined for the type 'PintaModeController'`.

- [ ] **Step 3: Implementar**

En `lib/game/core/pinta_mode_controller.dart`, agregar `import 'dart:math';` como primera línea y estos métodos dentro de la clase, después de `leaveBoli`:

```dart
  void updatePlayer(PintaPlayerState p, double dt) {
    if (p.isEliminated) return;

    if (p.immunityTimer > 0) {
      p.immunityTimer = max(0.0, p.immunityTimer - dt);
    }
    if (p.boliCooldown > 0) {
      p.boliCooldown = max(0.0, p.boliCooldown - dt);
    }

    if (p.isInBoli) {
      p.boliRemaining -= dt;
      if (p.boliRemaining <= 0) leaveBoli(p);
    }

    if (p.isIt && config.drainHealthWhileIt) {
      p.health -= config.healthDrainPerSec * dt;
      if (p.health <= 0) {
        p.health = 0;
        p.isIt = false;
        p.isEliminated = true;
      }
    }
  }

  List<PintaPlayerState> assignInitialTaggers(
    List<PintaPlayerState> players,
    Random rng,
  ) {
    final alive = players.where((p) => !p.isEliminated).toList()..shuffle(rng);
    if (alive.isEmpty) return const [];
    final chosen = alive.take(taggerCountFor(alive.length)).toList();
    for (final p in chosen) {
      p.isIt = true;
    }
    return chosen;
  }

  PintaPlayerState? ensureTagger(List<PintaPlayerState> players, Random rng) {
    final alive = players.where((p) => !p.isEliminated).toList();
    if (alive.isEmpty || alive.any((p) => p.isIt)) return null;
    final chosen = alive[rng.nextInt(alive.length)];
    chosen.isIt = true;
    chosen.isInBoli = false;
    chosen.boliRemaining = 0;
    return chosen;
  }
```

- [ ] **Step 4: Correr todos los tests del núcleo**

Run: `flutter test test/game/core/`
Expected: PASS, 40 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/game/core/pinta_mode_controller.dart test/game/core/pinta_mode_update_test.dart
git commit -m "feat: timers, desgaste y sorteo de perseguidores"
```

---

### Task 5: Controlador de ronda

**Files:**
- Create: `lib/game/core/round_controller.dart`
- Test: `test/game/core/round_controller_test.dart`

**Interfaces:**
- Consumes: `PintaModeController` completo (Tareas 3 y 4), `PintaPlayerState`.
- Produces:
  - `enum RoundPhase { countdown, playing, finished }`
  - `class RoundResult { final List<String> qualifiedIds; final List<String> eliminatedIds; }` — `eliminatedIds` en orden de eliminación.
  - `class RoundController` con constructor `RoundController({required PintaModeController mode, required List<PintaPlayerState> players, required int qualifyTarget, Random? rng})`
  - Campos y getters: `mode`, `players`, `qualifyTarget`, `phase`, `countdownRemaining`, `timeRemaining`, `aliveCount`, `eliminationOrder`, `RoundResult? result`
  - `static const double maxStepSec = 0.1`
  - `void update(double dt)`, `bool reportContact(PintaPlayerState a, PintaPlayerState b)`, `bool requestBoli(PintaPlayerState p)`

- [ ] **Step 1: Escribir el test que falla**

`test/game/core/round_controller_test.dart`:

```dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/core/pinta_config.dart';
import 'package:pinta_game/game/core/pinta_mode_controller.dart';
import 'package:pinta_game/game/core/pinta_player_state.dart';
import 'package:pinta_game/game/core/round_controller.dart';

List<PintaPlayerState> crearJugadores(int n) =>
    List.generate(n, (i) => PintaPlayerState(id: 'p$i'));

/// Avanza la ronda en pasos de 0.05 s.
void avanzar(RoundController c, double segundos) {
  final pasos = (segundos / 0.05).ceil();
  for (var i = 0; i < pasos; i++) {
    c.update(0.05);
  }
}

RoundController crearRonda({
  required int jugadores,
  required int cupo,
  PintaVariantConfig config = const PintaVariantConfig(
    variant: PintaVariant.clasica,
  ),
}) {
  return RoundController(
    mode: PintaModeController(config),
    players: crearJugadores(jugadores),
    qualifyTarget: cupo,
    rng: Random(1),
  );
}

void main() {
  group('inicio', () {
    test('empieza en cuenta regresiva con los perseguidores sorteados', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      expect(r.phase, RoundPhase.countdown);
      expect(r.countdownRemaining, 3);
      expect(r.timeRemaining, 75);
      expect(r.players.where((p) => p.isIt), hasLength(3));
      expect(r.result, isNull);
    });

    test('pasa a juego cuando termina la cuenta regresiva', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      avanzar(r, 2.5);
      expect(r.phase, RoundPhase.countdown);
      avanzar(r, 0.6);
      expect(r.phase, RoundPhase.playing);
    });

    test('durante la cuenta regresiva no corre el reloj ni el desgaste', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      avanzar(r, 2.0);
      expect(r.timeRemaining, 75);
      expect(r.players.every((p) => p.health == 100), isTrue);
    });

    test('con vivos menores o iguales al cupo termina de inmediato', () {
      final r = crearRonda(jugadores: 2, cupo: 2);
      expect(r.phase, RoundPhase.finished);
      expect(r.players.any((p) => p.isIt), isFalse);
      expect(r.result!.qualifiedIds, ['p0', 'p1']);
      expect(r.result!.eliminatedIds, isEmpty);
    });
  });

  group('pasos de tiempo', () {
    test('un pico de dt descuenta como máximo 0.1 s', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      r.update(5.0);
      expect(r.countdownRemaining, closeTo(2.9, 1e-9));
      expect(r.phase, RoundPhase.countdown);
    });

    test('un dt negativo no hace retroceder el reloj', () {
      final r = crearRonda(jugadores: 16, cupo: 8);
      r.update(-1.0);
      expect(r.countdownRemaining, 3);
    });
  });

  group('contactos y boli', () {
    test('los contactos se ignoran durante la cuenta regresiva', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      final it = r.players.firstWhere((p) => p.isIt);
      final otro = r.players.firstWhere((p) => !p.isIt);
      expect(r.reportContact(it, otro), isFalse);
      expect(otro.isIt, isFalse);
    });

    test('los contactos traspasan la pinta durante el juego', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      avanzar(r, 3.1);
      final it = r.players.firstWhere((p) => p.isIt);
      final otro = r.players.firstWhere((p) => !p.isIt);
      expect(r.reportContact(it, otro), isTrue);
      expect(otro.isIt, isTrue);
      expect(it.isIt, isFalse);
    });

    test('el boli solo se puede pedir durante el juego', () {
      final r = crearRonda(jugadores: 4, cupo: 2);
      final libre = r.players.firstWhere((p) => !p.isIt);
      expect(r.requestBoli(libre), isFalse);
      avanzar(r, 3.1);
      expect(r.requestBoli(libre), isTrue);
      expect(libre.isInBoli, isTrue);
    });

    test('con la ronda terminada los contactos se ignoran', () {
      final r = crearRonda(jugadores: 2, cupo: 2);
      r.players[0].isIt = true;
      expect(r.reportContact(r.players[0], r.players[1]), isFalse);
      expect(r.players[1].isIt, isFalse);
    });
  });

  group('eliminación por desgaste', () {
    const rapido = PintaVariantConfig(
      variant: PintaVariant.clasica,
      healthDrainPerSec: 50,
    );

    test('al caer un perseguidor la pinta se reasigna', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      avanzar(r, 2.2);

      expect(r.eliminationOrder, hasLength(1));
      expect(r.aliveCount, 3);
      expect(r.phase, RoundPhase.playing);
      expect(
        r.players.where((p) => p.isIt && !p.isEliminated),
        hasLength(1),
      );
    });

    test('la ronda termina apenas los vivos igualan el cupo', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      avanzar(r, 2.2);
      avanzar(r, 2.2);

      expect(r.phase, RoundPhase.finished);
      expect(r.aliveCount, 2);
      expect(r.result!.qualifiedIds, hasLength(2));
      expect(r.result!.eliminatedIds, r.eliminationOrder);
      expect(r.timeRemaining, greaterThan(60));
    });

    test('dos caídas en el mismo frame no bajan del cupo', () {
      final r = crearRonda(jugadores: 3, cupo: 2, config: rapido);
      avanzar(r, 3.1);
      for (final p in r.players) {
        p.isIt = false;
      }
      r.players[0]
        ..isIt = true
        ..health = 1;
      r.players[1]
        ..isIt = true
        ..health = 1;

      r.update(0.05);

      expect(r.phase, RoundPhase.finished);
      expect(r.aliveCount, 2);
      expect(r.result!.eliminatedIds, ['p0']);
      expect(r.players[1].isEliminated, isFalse);
    });

    test('una ronda terminada no sigue cambiando', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: rapido);
      avanzar(r, 10);
      final vivos = r.result!.qualifiedIds;
      avanzar(r, 10);
      expect(r.result!.qualifiedIds, vivos);
    });
  });

  group('corte por reloj', () {
    const sinDesgaste = PintaVariantConfig(
      variant: PintaVariant.clasica,
      roundDurationSec: 1,
      drainHealthWhileIt: false,
    );

    test('cae primero quien la lleva y luego el de menos vida', () {
      final r = crearRonda(jugadores: 4, cupo: 2, config: sinDesgaste);
      final it = r.players.firstWhere((p) => p.isIt);
      final libres = r.players.where((p) => !p.isIt).toList();
      libres[0].health = 60;
      libres[1].health = 30;
      libres[2].health = 90;

      avanzar(r, 3.1 + 1.1);

      expect(r.phase, RoundPhase.finished);
      expect(r.timeRemaining, 0);
      expect(r.result!.eliminatedIds, [it.id, libres[1].id]);
      expect(
        r.result!.qualifiedIds.toSet(),
        {libres[0].id, libres[2].id},
      );
    });

    test('con más perseguidores que cupos a eliminar cae el de menos vida', () {
      final r = crearRonda(jugadores: 4, cupo: 3, config: sinDesgaste);
      for (final p in r.players) {
        p.isIt = false;
      }
      r.players[0]
        ..isIt = true
        ..health = 80;
      r.players[1]
        ..isIt = true
        ..health = 20;

      avanzar(r, 3.1 + 1.1);

      expect(r.result!.eliminatedIds, ['p1']);
      expect(r.aliveCount, 3);
    });

    test('en la final queda exactamente un ganador', () {
      final r = crearRonda(jugadores: 4, cupo: 1, config: sinDesgaste);
      avanzar(r, 3.1 + 1.1);
      expect(r.result!.qualifiedIds, hasLength(1));
      expect(r.result!.eliminatedIds, hasLength(3));
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/game/core/round_controller_test.dart`
Expected: FAIL de compilación, `Error when reading 'lib/game/core/round_controller.dart'`.

- [ ] **Step 3: Implementar**

`lib/game/core/round_controller.dart`:

```dart
import 'dart:math';

import 'pinta_mode_controller.dart';
import 'pinta_player_state.dart';

enum RoundPhase { countdown, playing, finished }

class RoundResult {
  const RoundResult({required this.qualifiedIds, required this.eliminatedIds});

  final List<String> qualifiedIds;

  /// En orden de eliminación: el primero cayó primero.
  final List<String> eliminatedIds;
}

class RoundController {
  RoundController({
    required this.mode,
    required this.players,
    required this.qualifyTarget,
    Random? rng,
  })  : assert(qualifyTarget >= 1),
        _rng = rng ?? Random(),
        countdownRemaining = mode.config.countdownSec,
        timeRemaining = mode.config.roundDurationSec {
    if (aliveCount <= qualifyTarget) {
      phase = RoundPhase.finished;
    } else {
      mode.assignInitialTaggers(players, _rng);
    }
  }

  static const double maxStepSec = 0.1;

  final PintaModeController mode;
  final List<PintaPlayerState> players;
  final int qualifyTarget;
  final Random _rng;
  final List<String> _eliminationOrder = [];

  RoundPhase phase = RoundPhase.countdown;
  double countdownRemaining;
  double timeRemaining;

  int get aliveCount => players.where((p) => !p.isEliminated).length;

  List<String> get eliminationOrder => List.unmodifiable(_eliminationOrder);

  RoundResult? get result {
    if (phase != RoundPhase.finished) return null;
    return RoundResult(
      qualifiedIds: [
        for (final p in players)
          if (!p.isEliminated) p.id,
      ],
      eliminatedIds: eliminationOrder,
    );
  }

  void update(double dt) {
    if (phase == RoundPhase.finished) return;
    final step = dt.clamp(0.0, maxStepSec).toDouble();

    if (phase == RoundPhase.countdown) {
      countdownRemaining -= step;
      if (countdownRemaining <= 0) {
        countdownRemaining = 0;
        phase = RoundPhase.playing;
      }
      return;
    }

    for (final p in players) {
      final wasAlive = !p.isEliminated;
      mode.updatePlayer(p, step);
      if (wasAlive && p.isEliminated) {
        _eliminationOrder.add(p.id);
        if (aliveCount <= qualifyTarget) {
          phase = RoundPhase.finished;
          return;
        }
      }
    }

    mode.ensureTagger(players, _rng);

    timeRemaining -= step;
    if (timeRemaining <= 0) {
      timeRemaining = 0;
      _applyTimeUp();
      phase = RoundPhase.finished;
    }
  }

  bool reportContact(PintaPlayerState a, PintaPlayerState b) =>
      phase == RoundPhase.playing && mode.handleContact(a, b);

  bool requestBoli(PintaPlayerState p) =>
      phase == RoundPhase.playing && mode.tryEnterBoli(p);

  /// Corte por reloj: caen primero quienes la llevan, luego los de menor
  /// vida, hasta que los vivos igualan el cupo.
  void _applyTimeUp() {
    final alive = players.where((p) => !p.isEliminated).toList()
      ..sort((x, y) {
        if (x.isIt != y.isIt) return x.isIt ? -1 : 1;
        final byHealth = x.health.compareTo(y.health);
        if (byHealth != 0) return byHealth;
        return players.indexOf(x).compareTo(players.indexOf(y));
      });
    final toEliminate = alive.length - qualifyTarget;
    for (var i = 0; i < toEliminate; i++) {
      alive[i]
        ..isIt = false
        ..isEliminated = true;
      _eliminationOrder.add(alive[i].id);
    }
  }
}
```

- [ ] **Step 4: Correr el test y verificar que pasa**

Run: `flutter test test/game/core/round_controller_test.dart`
Expected: PASS, 17 tests.

- [ ] **Step 5: Verificación completa del plan**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` y `All tests passed!` (57 tests del núcleo + 1 de la plantilla).

Run: `grep -rn "package:flame\|package:flutter\|package:material_ui" lib/game/core/`
Expected: sin resultados (el núcleo es Dart puro).

- [ ] **Step 6: Commit**

```bash
git add lib/game/core/round_controller.dart test/game/core/round_controller_test.dart
git commit -m "feat: controlador de ronda con cuenta regresiva y corte por reloj"
```
