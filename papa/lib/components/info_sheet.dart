import 'package:flutter/material.dart';

import 'progress_style.dart';

/// Abre a janela inferior que explica os números de um cartão.
Future<void> showInfoSheet(
  BuildContext context,
  String title,
  List<String> paragraphs,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(title, style: ProgressStyle.title(17)),
            for (final paragrafo in paragraphs)
              Text(
                paragrafo,
                style: ProgressStyle.text(
                  14,
                  ProgressStyle.body,
                ).copyWith(height: 1.45),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Ícone "i" ao lado do título de um cartão.
class InfoButton extends StatelessWidget {
  final String title;
  final List<String> paragraphs;

  const InfoButton({super.key, required this.title, required this.paragraphs});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Entenda: $title',
      onPressed: () => showInfoSheet(context, title, paragraphs),
      icon: const Icon(
        Icons.info_outline_rounded,
        size: 18,
        color: ProgressStyle.muted,
      ),
    );
  }
}
