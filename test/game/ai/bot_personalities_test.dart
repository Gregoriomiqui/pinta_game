import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/ai/bot_personalities.dart';

void main() {
  test('hay cuatro personalidades con valores válidos', () {
    expect(BotPersonalities.all, hasLength(4));
    for (final p in BotPersonalities.all) {
      expect(p.threatRadius, greaterThan(0));
      expect(p.diveChance, inInclusiveRange(0, 1));
      expect(p.boliPreference, inInclusiveRange(0, 1));
      expect(p.reactionInterval, greaterThan(0));
      expect(p.reactionInterval, lessThanOrEqualTo(0.5));
    }
  });

  test('pick elige una de las personalidades y es repetible', () {
    final a = Random(3);
    final b = Random(3);
    for (var i = 0; i < 20; i++) {
      final p = BotPersonalities.pick(a);
      expect(BotPersonalities.all, contains(p));
      expect(identical(p, BotPersonalities.pick(b)), isTrue);
    }
  });
}
