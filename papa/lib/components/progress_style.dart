import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/activity.dart';
import '../models/problem_progress.dart';

/// Cores e textos das telas de perfil e progresso (mesma paleta do app).
abstract final class ProgressStyle {
  static const blue = Color(0xFF0047FF);
  static const softBlue = Color(0xFFEEF3FF);
  static const dark = Color(0xFF0F172A);
  static const body = Color(0xFF475569);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const neutral = Color(0xFFF1F5F9);
  static const green = Color(0xFF16A34A);
  static const yellow = Color(0xFFEAB308);
  static const red = Color(0xFFDC2626);
  static const orange = Color(0xFFFF4D00);

  /// Grade do radar: visível, mas suave atrás da área preenchida.
  static const grid = Color(0xFFD0D5DD);

  /// Cor de cada área do mapa de habilidades, pela chave. Todas legíveis como
  /// texto sobre o branco (contraste de 4.5:1 ou mais).
  static const areaColors = {
    'implementation': Color(0xFF7C3AED),
    'brute_force': Color(0xFF0E7490),
    'techniques': Color(0xFFB45309),
    'strategy': Color(0xFFBE185D),
    'reasoning': Color(0xFF15803D),
  };

  static Color area(String key) => areaColors[key] ?? blue;

  /// Tom da cor da área para o tópico de posição [index]: mais claro e depois
  /// mais escuros, nunca igual ao da própria área.
  static Color topicShade(String areaKey, int index) {
    final base = area(areaKey);
    return switch (index % 3) {
      0 => Color.lerp(base, Colors.white, 0.2)!,
      1 => Color.lerp(base, dark, 0.3)!,
      _ => Color.lerp(base, dark, 0.55)!,
    };
  }

  /// Cores do calendário de estudo, do nível 0 ao 4.
  static const heat = [
    border,
    Color(0xFFB3C8FF),
    Color(0xFF8AABFF),
    Color(0xFF3D72FF),
    blue,
  ];

  static TextStyle title([double size = 16, Color color = dark]) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: FontWeight.w700,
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
    'medium' => yellow,
    'hard' => red,
    _ => muted,
  };

  static Color level(ProgressLevel level) => switch (level) {
    ProgressLevel.mastered => green,
    ProgressLevel.good => blue,
    ProgressLevel.practice => orange,
    ProgressLevel.none => muted,
  };
}

/// Nota de 0 a 100 mostrada de 0 a 10: 84 vira "8,4".
String formatarNota(double nota) =>
    (nota / 10).toStringAsFixed(1).replaceAll('.', ',');

/// Diferença de notas com sinal: 18 vira "+1,8".
String formatarEvolucao(double diferenca) {
  final texto = formatarNota(diferenca);
  if (texto == '-0,0') return '0,0';
  return diferenca > 0 ? '+$texto' : texto;
}

/// Fração de 0 a 1 como porcentagem inteira: 0.386 vira "39%".
String formatarPorcentagem(double fracao) => '${(fracao * 100).round()}%';

/// Duração curta: "45s", "20m", "4h 20m".
String formatarTempo(int segundos) {
  if (segundos > 0 && segundos < 60) return '${segundos}s';
  final horas = segundos ~/ 3600;
  final minutos = segundos % 3600 ~/ 60;
  return horas == 0 ? '${minutos}m' : '${horas}h ${minutos}m';
}

/// Data como "25/11/2026".
String formatarData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// "12 nov".
String formatarDiaMes(DateTime d) =>
    '${d.day} ${_meses[d.month - 1].substring(0, 3).toLowerCase()}';

/// Dias do mês que a semana cobre: "2–8", ou "30" se for um dia só.
String formatarSemana(List<ActivityDay?> semana) {
  final dias = semana.nonNulls.map((d) => d.date.day);
  return dias.length == 1 ? '${dias.first}' : '${dias.first}–${dias.last}';
}

/// "1 dia", "5 dias": escolhe entre singular e plural.
String formatarQuantidade(int n, String singular, String plural) =>
    '$n ${n == 1 ? singular : plural}';

const _meses = [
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

/// "Novembro 2026".
String formatarMes(DateTime mes) => '${_meses[mes.month - 1]} ${mes.year}';
