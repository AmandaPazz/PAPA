import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Tons derivados da paleta do app para as trilhas: laranja como destaque e a
/// cor de cada trilha em fundos, linhas e círculos.
abstract final class TrailStyle {
  /// Destaque: problema atual, botões de ação e comemorações.
  static const accent = ProgressStyle.orange;

  /// Confete do Figma (conclusao_desafio): azul, laranja e verde.
  static const confetti = [
    ProgressStyle.blue,
    ProgressStyle.orange,
    ProgressStyle.green,
  ];

  /// Cor de [progresso] em caminho, círculos, barra, anel e cartão: o verde de
  /// sucesso quando todos os problemas estão concluídos, senão a da trilha.
  static Color of(TrailProgress progresso) =>
      progresso.finished && progresso.nodes.isNotEmpty
      ? ProgressStyle.green
      : progresso.trail.color;

  /// Sombra bem suave e larga dos cartões brancos "flutuando".
  static final floatingShadow = [
    BoxShadow(
      color: ProgressStyle.dark.withValues(alpha: 0.07),
      blurRadius: 24,
      offset: const Offset(0, 6),
    ),
  ];

  /// Fundo claro de cartão na cor [cor].
  static Color tint(Color cor) => Color.lerp(cor, Colors.white, 0.9)!;

  /// Versão de [cor] legível como texto pequeno sobre o branco.
  static Color ink(Color cor) => Color.lerp(cor, ProgressStyle.dark, 0.2)!;

  /// Botão cheio laranja das trilhas.
  static final ctaButton = FilledButton.styleFrom(
    backgroundColor: accent,
    foregroundColor: Colors.white,
    minimumSize: const Size(48, 48),
    textStyle: ProgressStyle.title(15, Colors.white),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}

/// Etiqueta branca em pílula com texto colorido (as tags do Figma).
class TrailTag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const TrailTag({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tinta = TrailStyle.ink(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: tinta),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ProgressStyle.strong(11.5, tinta),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selo das funcionalidades em teste (Trilhas e Oficina).
const betaPill = PillLabel(text: 'Beta', color: ProgressStyle.orange);

/// Título [text] seguido do selo Beta.
class BetaTitle extends StatelessWidget {
  final String text;
  final double size;

  const BetaTitle(this.text, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: ProgressStyle.title(size),
          ),
        ),
        const SizedBox(width: 8),
        betaPill,
      ],
    );
  }
}
