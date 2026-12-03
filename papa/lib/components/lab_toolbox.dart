import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import '../services/lab_service.dart';
import 'lab_block_card.dart';
import 'progress_style.dart';

/// Bottom toolbar with workspace tools: tapping adds a block of that kind.
class LabToolbox extends StatelessWidget {
  final ValueChanged<LabBlockKind> onAdd;

  const LabToolbox({super.key, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
              child: Row(
                children: [
                  for (final kind in LabBlockKind.values)
                    Expanded(
                      child: _ToolButton(kind: kind, onTap: () => onAdd(kind)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  final LabBlockKind kind;
  final VoidCallback onTap;

  const _ToolButton({required this.kind, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icon, color) = toolAppearance(kind);
    return Semantics(
      container: true,
      button: true,
      label: 'Adicionar ${kind.label}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(kind.label, style: ProgressStyle.strong(11.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet displaying the full problem statement.
Future<void> showLabProblemSheet(BuildContext context, LabProblem problem) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${problem.id}. ${problem.title}',
              style: ProgressStyle.title(19),
            ),
            const SizedBox(height: 12),
            Text(
              problem.summary.isEmpty
                  ? 'Enunciado indisponível no momento.'
                  : problem.summary,
              style: ProgressStyle.text(
                14.5,
                ProgressStyle.body,
              ).copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    ),
    ),
  );
}
