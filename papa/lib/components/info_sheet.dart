import 'package:flutter/material.dart';

import 'progress_style.dart';

/// Opens a bottom sheet explaining the metrics displayed on a card.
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
            for (final paragraph in paragraphs)
              Text(
                paragraph,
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

/// Info ("i") icon button placed next to a card title.
class InfoButton extends StatelessWidget {
  final String title;
  final List<String> paragraphs;

  const InfoButton({super.key, required this.title, required this.paragraphs});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Entenda: $title',
      visualDensity: VisualDensity.compact,
      onPressed: () => showInfoSheet(context, title, paragraphs),
      icon: const Icon(
        Icons.info_outline_rounded,
        size: 18,
        color: ProgressStyle.muted,
      ),
    );
  }
}
