import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Contents of a [VariablesBlock]: each variable has an editable name and
/// integer value, − / + buttons, and a remove button. Changed values pop briefly.
class LabVariablesView extends StatelessWidget {
  final VariablesBlock block;
  final VoidCallback onChanged;
  final bool readOnly;

  const LabVariablesView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
  });

  Future<void> _renameVariable(BuildContext context, LabVariable v) async {
    final nextName = await promptText(context, title: 'Nome', initial: v.name);
    if (nextName == null || nextName.trim().isEmpty) return;
    v.name = nextName.trim();
    onChanged();
  }

  Future<void> _editValue(BuildContext context, LabVariable v) async {
    final nextValue = await promptText(
      context,
      title: 'Valor de ${v.name}',
      initial: '${v.value}',
      numeric: true,
    );
    final parsed = int.tryParse(nextValue?.trim() ?? '');
    if (parsed == null) return;
    v.value = parsed;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final v in block.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: readOnly ? null : () => _renameVariable(context, v),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        v.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProgressStyle.strong(14),
                      ),
                    ),
                  ),
                ),
                if (!readOnly)
                  LabIconButton(
                    icon: Icons.remove_rounded,
                    tooltip: 'Diminuir ${v.name}',
                    color: TrailStyle.accent,
                    onPressed: () {
                      v.value--;
                      onChanged();
                    },
                  ),
                _VariableValueBadge(
                  value: v.value,
                  onTap: readOnly ? null : () => _editValue(context, v),
                ),
                if (!readOnly) ...[
                  LabIconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Aumentar ${v.name}',
                    color: TrailStyle.accent,
                    onPressed: () {
                      v.value++;
                      onChanged();
                    },
                  ),
                  IconButton(
                    tooltip: 'Remover ${v.name}',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    color: ProgressStyle.muted,
                    onPressed: () {
                      block.entries.remove(v);
                      onChanged();
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ],
            ),
          ),
        if (!readOnly)
          LabPillButton(
            label: 'Variável',
            icon: Icons.add_rounded,
            onPressed: () {
              block.entries.add(LabVariable('x${block.entries.length + 1}', 0));
              onChanged();
            },
          ),
      ],
    );
  }
}

/// Variable value badge; scales up briefly when the value changes.
class _VariableValueBadge extends StatelessWidget {
  final int value;
  final VoidCallback? onTap;

  const _VariableValueBadge({required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Valor $value',
      button: onTap != null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, maxWidth: 96),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(value),
            tween: Tween(begin: 1.25, end: 1),
            duration: labDuration(context, 280),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$value', style: ProgressStyle.title(17)),
            ),
          ),
        ),
      ),
    );
  }
}
