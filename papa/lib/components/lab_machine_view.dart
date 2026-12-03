import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_block.dart';
import '../models/lab_machine.dart';
import 'lab_block_card.dart';
import 'lab_program_pickers.dart';
import 'lab_vector_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Read-only view of the machine state rendered as workspace blocks: vectors
/// (highlights and pointers), timelines, text lines, and variables.
class LabMachineView extends StatelessWidget {
  final LabMachine machine;

  /// When provided, the variables card gains "+ variável" and student-created
  /// variables can be renamed or deleted.
  final LabProgramController? variables;

  const LabMachineView({super.key, required this.machine, this.variables});

  /// Renames or deletes a student-created variable [name].
  static Future<void> _editVariable(
    BuildContext context,
    LabProgramController controller,
    String name,
  ) async {
    final inUse = controller.inUse(name);
    final action = await pickName(
      context,
      title: inUse ? '$name (em uso nos blocos)' : name,
      options: ['Renomear', if (!inUse) 'Apagar'],
    );
    if (!context.mounted) return;
    if (action == 'Apagar') return controller.removeVariable(name);
    if (action != 'Renomear') return;
    final nextName = (await promptText(
      context,
      title: 'Renomear variável',
      initial: name,
      validate: (t) => controller.invalidName(t, renaming: name),
    ))?.trim();
    if (nextName != null && nextName.isNotEmpty) {
      controller.renameVariable(name, nextName);
    }
  }

  /// Blocks representing the current machine state (stable IDs animate diffs).
  static List<LabBlock> buildBlocksFromMachine(LabMachine m) => [
    for (final MapEntry(key: name, value: values) in m.vectors.entries)
      VectorBlock(
        id: 'vetor_$name',
        title: name,
        values: [for (final v in values) '$v'],
        highlighted: {...?m.marks[name]},
        pointers: {
          for (final MapEntry(key: p, value: (vector, i)) in m.pointers.entries)
            if (vector == name) p: i,
        },
      ),
    for (final MapEntry(key: target, value: size) in m.markSizes.entries)
      if (!m.vectors.containsKey(target))
        GridBlock(
          id: 'marcas_$target',
          title: target == 'horas' ? 'horas (linha do tempo)' : target,
          cells: [
            [
              for (var c = 0; c < size; c++)
                target == 'horas' ? '${c}h' : '$c',
            ],
            List.filled(size, ''),
          ],
          painted: {
            for (final c in m.marks[target] ?? const <int>{}) size + c,
          },
        ),
    if (m.hasLines)
      TableBlock(
        id: 'linhas',
        title: 'linhas',
        headers: ['Linha', 'Texto', 'Letras'],
        rows: [
          for (final (i, l) in m.lines.indexed)
            ['${i + 1}', l.join(' '), '${l.fold(0, (s, p) => s + p.length)}'],
        ],
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final visibleVars = machine.visibleVars;
    final controller = variables;
    final created = controller?.created.toSet() ?? const <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in buildBlocksFromMachine(machine))
          Padding(
            key: ValueKey(b.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: LabCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.title, style: ProgressStyle.title(14)),
                  const SizedBox(height: 6),
                  buildBlockContent(b, () {}, readOnly: true),
                ],
              ),
            ),
          ),
        if (visibleVars.isNotEmpty || controller != null)
          LabCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('variáveis', style: ProgressStyle.title(14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final MapEntry(:key, :value) in visibleVars.entries)
                      _VariablePill(
                        name: key,
                        value: '$value',
                        color: machine.loopVars.contains(key)
                            ? variableColor(key)
                            : null,
                        onTap: controller != null && created.contains(key)
                            ? () => _editVariable(context, controller, key)
                            : null,
                      ),
                    if (controller != null && !controller.readOnly)
                      LabPillButton(
                        label: 'variável',
                        icon: Icons.add_rounded,
                        color: TrailStyle.accent,
                        onPressed: () => promptNewVariable(context, controller),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// `"name = value"` pill; scales up briefly on change. Loop variables use
/// their assigned [color].
class _VariablePill extends StatelessWidget {
  final String name;
  final String value;
  final Color? color;

  /// Student-created variable: tap to rename or delete.
  final VoidCallback? onTap;

  const _VariablePill({
    required this.name,
    required this.value,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pillColor = color ?? ProgressStyle.areaColors['implementation']!;
    return Semantics(
      container: true,
      button: onTap != null,
      onTap: onTap,
      label: '$name vale $value',
      hint: onTap == null ? null : 'Renomear ou apagar',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          decoration: BoxDecoration(
            color: TrailStyle.tint(pillColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  '$name =',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ProgressStyle.strong(13, TrailStyle.ink(pillColor)),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(value),
                  tween: Tween(begin: 1.3, end: 1),
                  duration: labDuration(context, 260),
                  curve: Curves.easeOutBack,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.title(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
