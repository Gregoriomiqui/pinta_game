import 'package:material_ui/material_ui.dart';

import '../game/core/pinta_config.dart';

String variantName(PintaVariant v) => switch (v) {
  PintaVariant.clasica => 'Pinta Clásica',
  PintaVariant.mitosis => 'Pinta Mitosis',
  PintaVariant.colores => 'Pinta Colores',
  PintaVariant.balonEquipos => 'Pinta con Balón',
  PintaVariant.parkour => 'Pinta Relámpago',
  PintaVariant.congelada => 'Pinta Congelada',
};

String variantObjective(PintaVariant v) => switch (v) {
  PintaVariant.clasica =>
    'Si la llevas pierdes vida: ¡pásala antes de quedarte sin energía!',
  PintaVariant.mitosis =>
    'Cada pintado se suma a perseguir. ¡Que no te pillen!',
  PintaVariant.colores => 'Párate en el color anunciado para estar a salvo.',
  PintaVariant.balonEquipos =>
    'Solo pinta quien tiene el balón. Atacantes: ¡pínténlos a todos! '
        'Defensores: aguanten hasta el final.',
  PintaVariant.parkour => 'Ronda corta y rápida: esquiva y sobrevive.',
  PintaVariant.congelada =>
    'Si te pintan quedas congelado hasta que un amigo te salve.',
};

Color variantColor(PintaVariant v) => switch (v) {
  PintaVariant.clasica => const Color(0xFFE53935),
  PintaVariant.mitosis => const Color(0xFF8E24AA),
  PintaVariant.colores => const Color(0xFFFDD835),
  PintaVariant.balonEquipos => const Color(0xFF1E88E5),
  PintaVariant.parkour => const Color(0xFFFB8C00),
  PintaVariant.congelada => const Color(0xFF00ACC1),
};
