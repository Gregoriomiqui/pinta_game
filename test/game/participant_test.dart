import 'package:flutter_test/flutter_test.dart';
import 'package:pinta_game/game/participant.dart';

void main() {
  test('16 participantes: un humano primero, ids y nombres únicos', () {
    final ps = defaultParticipants(16);
    expect(ps, hasLength(16));
    expect(ps.first.id, humanId);
    expect(ps.first.name, 'Tú');
    expect(ps.where((p) => p.isHuman), hasLength(1));
    expect(ps.map((p) => p.id).toSet(), hasLength(16));
    expect(ps.map((p) => p.name).toSet(), hasLength(16));
    expect(ps.map((p) => p.color).toSet(), hasLength(16));
  });
}
