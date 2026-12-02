import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/activity.dart';
import '../models/problem_progress.dart';

/// Official PAPA color tokens, typography helpers, and localized formatters
/// shared across profile and progress screens.
abstract final class ProgressStyle {
  static const blue = Color(0xFF0047F7);
  static const softBlue = Color(0xFFEAF0FF);
  static const dark = Color(0xFF14213D);
  static const body = Color(0xFF334155);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFEAF0FF);
  static const neutral = Color(0xFFF8FAFC);
  static const green = Color(0xFF16A34A);
  static const softGreen = Color(0xFFDCFCE7);
  static const yellow = Color(0xFFEAB308);
  static const red = Color(0xFFDC2626);
  static const orange = Color(0xFFFA4802);
  static const softOrange = Color(0xFFFFF1EB);

  /// Soft radar grid color highlighting the student's blue polygon.
  static const grid = Color(0xFFDCE5FF);

  /// Harmonious palette within PAPA's visual identity.
  static const areaColors = {
    'implementation': blue,
    'brute_force': Color(0xFF2563EB),
    'techniques': Color(0xFF0284C7),
    'strategy': orange,
    'reasoning': green,
  };

  /// Pedagogical area labels focused on logical reasoning (no coding jargon).
  static const areaLabels = {
    'implementation': 'Passo a Passo',
    'brute_force': 'Análise de Casos',
    'techniques': 'Padrões e Regras',
    'strategy': 'Estratégia',
    'reasoning': 'Dedução Lógica',
  };

  static String areaLabel(String key, [String? fallback]) =>
      areaLabels[key] ?? fallback ?? key;

  static Color area(String key) => areaColors[key] ?? blue;

  static Color topicShade(String areaKey, int index) {
    final base = area(areaKey);
    return switch (index % 3) {
      0 => Color.lerp(base, Colors.white, 0.15)!,
      1 => Color.lerp(base, dark, 0.25)!,
      _ => Color.lerp(base, dark, 0.45)!,
    };
  }

  /// Study calendar heatmap colors (GitHub style), levels 0 through 4.
  static const heat = [
    softBlue,
    Color(0xFFBFDBFE),
    Color(0xFF60A5FA),
    Color(0xFF2563EB),
    blue,
  ];

  static TextStyle title([double size = 16, Color color = dark]) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle text([double size = 13, Color color = muted]) =>
      GoogleFonts.inter(fontSize: size, color: color);

  static TextStyle strong([double size = 13, Color color = dark]) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static Color difficulty(String key) => switch (key) {
    'easy' => green,
    'medium' => blue,
    'hard' => orange,
    _ => muted,
  };

  static Color level(ProgressLevel level) => switch (level) {
    ProgressLevel.mastered => green,
    ProgressLevel.good => blue,
    ProgressLevel.practice => orange,
    ProgressLevel.none => muted,
  };
}

String formatScore(double score) =>
    (score / 10).toStringAsFixed(1).replaceAll('.', ',');

String formatEvolution(double delta) {
  final formatted = formatScore(delta);
  if (formatted == '-0,0') return '0,0';
  return delta > 0 ? '+$formatted' : formatted;
}

String formatPercentage(double fraction) => '${(fraction * 100).round()}%';

String formatDuration(int seconds) {
  if (seconds > 0 && seconds < 60) return '${seconds}s';
  final hours = seconds ~/ 3600;
  final minutes = seconds % 3600 ~/ 60;
  return hours == 0 ? '${minutes}m' : '${hours}h ${minutes}m';
}

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String formatDayMonth(DateTime date) =>
    '${date.day} ${_months[date.month - 1].substring(0, 3).toLowerCase()}';

String formatWeekRange(List<ActivityDay?> week) {
  final days = week.nonNulls.map((d) => d.date.day);
  return days.length == 1 ? '${days.first}' : '${days.first}–${days.last}';
}

String formatQuantity(int count, String singular, String plural) =>
    '$count ${count == 1 ? singular : plural}';

const _months = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

String formatMonthYear(DateTime month) =>
    '${_months[month.month - 1]} ${month.year}';
