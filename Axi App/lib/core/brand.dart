import 'package:flutter/material.dart';

const appName = 'Axi';
const teamLearningName = 'Aprendemos en equipo';

/// Display precision must never round an achievement across a level boundary.
String formatMasteryPercentage(num value) {
  final hundredths = (value * 100 + 0.0000001).floor();
  final whole = hundredths ~/ 100;
  final fraction = hundredths % 100;
  return fraction == 0
      ? '$whole'
      : '$whole.${fraction.toString().padLeft(2, '0')}';
}

class AxiColors {
  static const ink = Color(0xFF18203A),
      muted = Color(0xFF4A5573),
      primary = Color(0xFF4D43AD),
      dark = Color(0xFF332B82),
      lilac = Color(0xFFECE8FF),
      bg = Color(0xFFF2F4FC),
      border = Color(0xFFDDE1F1),
      teal = Color(0xFFD0F0E8),
      yellow = Color(0xFFFFE49A),
      coral = Color(0xFFFAAD9D),
      cream = Color(0xFFFFF1CC);
  static const levels = [
    Color(0xFFF8D8D0),
    Color(0xFFFFE49A),
    Color(0xFFBDE4D2),
    Color(0xFFD2C9F3),
  ];
  static String level(num p) => p < 25
      ? 'Necesita apoyo'
      : p < 50
      ? 'En proceso'
      : p < 75
      ? 'Logrado'
      : 'Dominado';
  static Color levelColor(num p) =>
      levels[p < 25
          ? 0
          : p < 50
          ? 1
          : p < 75
          ? 2
          : 3];
}
