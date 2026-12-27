import 'dart:ui';

/// Un jugador del torneo: su identidad se mantiene entre rondas.
class Participant {
  const Participant({
    required this.id,
    required this.name,
    required this.color,
    this.isHuman = false,
  });

  final String id;
  final String name;
  final Color color;
  final bool isHuman;
}

const String humanId = 'p0';

const List<String> _botNames = [
  'Coté',
  'Pancho',
  'Nacho',
  'Cami',
  'Benja',
  'Trini',
  'Vicho',
  'Javi',
  'Feña',
  'Rorro',
  'Maca',
  'Seba',
  'Pili',
  'Tomi',
  'Flo',
];

const List<Color> _palette = [
  Color(0xFF42A5F5),
  Color(0xFFFFCA28),
  Color(0xFFAB47BC),
  Color(0xFF26A69A),
  Color(0xFFFF7043),
  Color(0xFF8D6E63),
  Color(0xFFEC407A),
  Color(0xFF5C6BC0),
  Color(0xFF9CCC65),
  Color(0xFF29B6F6),
  Color(0xFFFFA726),
  Color(0xFF7E57C2),
  Color(0xFF66BB6A),
  Color(0xFFD4E157),
  Color(0xFF26C6DA),
  Color(0xFFBDBDBD),
];

/// El humano ('p0', "Tú") más [count] - 1 bots con nombre.
List<Participant> defaultParticipants(int count) => [
  for (var i = 0; i < count; i++)
    Participant(
      id: 'p$i',
      name: i == 0 ? 'Tú' : _botNames[(i - 1) % _botNames.length],
      color: _palette[i % _palette.length],
      isHuman: i == 0,
    ),
];
