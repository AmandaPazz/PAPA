import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/activity.dart';
import '../models/problem_progress.dart';

/// Cores e textos das telas de perfil e progresso (identidade oficial PAPA).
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

  /// Grade do radar suave para destacar a malha azul do aluno.
  static const grid = Color(0xFFDCE5FF);

  /// Paleta harmônica dentro da identidade do PAPA (sem cores aleatórias).
  static const areaColors = {
    'implementation': blue,
    'brute_force': Color(0xFF2563EB),
    'techniques': Color(0xFF0284C7),
    'strategy': orange,
    'reasoning': green,
  };

  /// Rótulos pedagógicos focados em raciocínio lógico (sem jargão de código).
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

  /// Cores do calendário de estudo (estilo GitHub), do nível 0 ao 4.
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

String formatarNota(double nota) =>
    (nota / 10).toStringAsFixed(1).replaceAll('.', ',');

String formatarEvolucao(double diferenca) {
  final texto = formatarNota(diferenca);
  if (texto == '-0,0') return '0,0';
  return diferenca > 0 ? '+$texto' : texto;
}

String formatarPorcentagem(double fracao) => '${(fracao * 100).round()}%';

String formatarTempo(int segundos) {
  if (segundos > 0 && segundos < 60) return '${segundos}s';
  final horas = segundos ~/ 3600;
  final minutos = segundos % 3600 ~/ 60;
  return horas == 0 ? '${minutos}m' : '${horas}h ${minutos}m';
}

String formatarData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

String formatarDiaMes(DateTime d) =>
    '${d.day} ${_meses[d.month - 1].substring(0, 3).toLowerCase()}';

String formatarSemana(List<ActivityDay?> semana) {
  final dias = semana.nonNulls.map((d) => d.date.day);
  return dias.length == 1 ? '${dias.first}' : '${dias.first}–${dias.last}';
}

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

String formatarMes(DateTime mes) => '${_meses[mes.month - 1]} ${mes.year}';
