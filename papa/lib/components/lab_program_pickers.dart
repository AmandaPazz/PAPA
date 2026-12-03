import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_challenge.dart';
import '../models/lab_program.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Accent color for each statement family: control flow, variables, and
/// data structures.
Color blockColor(LabStmt s) => switch (s) {
  ForEachStmt() ||
  ForIndexStmt() ||
  ForRangeStmt() ||
  WhileStmt() ||
  IfStmt() => TrailStyle.accent,
  AssignStmt() => ProgressStyle.areaColors['implementation']!,
  _ => ProgressStyle.blue,
};

Future<T?> _showPickerSheet<T>(
  BuildContext context,
  String title,
  Widget Function(BuildContext) builder,
) => showModalBottomSheet<T>(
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
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: ProgressStyle.title(18)),
            const SizedBox(height: 12),
            builder(context),
          ],
        ),
      ),
    ),
  ),
);

class _PickerSection extends StatelessWidget {
  final String title;
  final List<Widget> items;

  const _PickerSection(this.title, this.items);

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ProgressStyle.strong(12.5, ProgressStyle.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: items),
        ],
      ),
    );
  }
}

/// Command block palette sheet: returns the selected [LabBlockType].
Future<LabBlockType?> pickBlock(BuildContext context, LabPalette palette) =>
    _showPickerSheet(context, 'Adicionar bloco', (context) {
      Widget option(LabBlockType t) => LabPillButton(
        label: t.label,
        color: t.isControl
            ? TrailStyle.accent
            : t.index <= LabBlockType.assignMin.index
            ? ProgressStyle.areaColors['implementation']!
            : ProgressStyle.blue,
        onPressed: () => Navigator.pop(context, t),
      );
      final types = palette.blocks;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PickerSection('Controle', [
            for (final t in types)
              if (t.isControl) option(t),
          ]),
          _PickerSection('Variáveis', [
            for (final t in types)
              if (!t.isControl && t.index <= LabBlockType.assignMin.index)
                option(t),
          ]),
          _PickerSection('Estruturas', [
            for (final t in types)
              if (t.index > LabBlockType.assignMin.index) option(t),
          ]),
        ],
      );
    });

/// Picks a name from [options]; when [variableController] is provided, allows
/// creating a new variable.
Future<String?> pickName(
  BuildContext context, {
  required String title,
  required List<String> options,
  LabProgramController? variableController,
}) => _showPickerSheet(
  context,
  title,
  (context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        LabPillButton(label: o, onPressed: () => Navigator.pop(context, o)),
      if (variableController != null)
        LabPillButton(
          label: 'Nova variável',
          icon: Icons.add_rounded,
          color: TrailStyle.accent,
          onPressed: () async {
            final name = await promptNewVariable(context, variableController);
            if (name == null || !context.mounted) return;
            Navigator.pop(context, name);
          },
        ),
    ],
  ),
);

/// Prompts for a new variable name (validated), creates it initialized to 0,
/// and returns its name (or null if canceled).
Future<String?> promptNewVariable(
  BuildContext context,
  LabProgramController controller,
) async {
  final name = (await promptText(
    context,
    title: 'Nova variável',
    hint: 'Ex.: contador',
    validate: controller.invalidName,
  ))?.trim();
  if (name == null || name.isEmpty) return null;
  controller.addVariable(name);
  return name;
}

/// Picks a value expression block. Replacing a binary/index expression with
/// another of the same kind preserves its existing inner slots.
Future<LabExpr?> pickValue(
  BuildContext context,
  LabProgramController controller, {
  LabExpr? current,
}) => _showPickerSheet(context, 'Escolher valor', (context) {
  final available = controller.challenge.palette.values;
  void select(LabExpr e) => Navigator.pop(context, _preserveSlots(current, e));
  Widget option(String label, LabExpr e) =>
      LabPillButton(label: label, onPressed: () => select(e));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (available.contains(LabValueType.number))
        _PickerSection('Número', [
          LabPillButton(
            label: 'Digitar número',
            icon: Icons.dialpad_rounded,
            onPressed: () async {
              final text = await promptText(
                context,
                title: 'Número',
                numeric: true,
                initial: current is NumExpr ? '${current.value}' : '',
              );
              final n = int.tryParse(text?.trim() ?? '');
              if (n != null) select(NumExpr(n));
            },
          ),
          for (final n in const [0, 1]) option('$n', NumExpr(n)),
        ]),
      if (available.contains(LabValueType.variable))
        _PickerSection('Variáveis', [
          for (final name in controller.variables) option(name, VarExpr(name)),
        ]),
      _PickerSection('Estruturas', [
        for (final vec in controller.vectors) ...[
          if (available.contains(LabValueType.item))
            option('$vec[?]', ItemExpr(vec, null)),
          if (available.contains(LabValueType.vecLen))
            option('tamanho de $vec', VecLenExpr(vec)),
        ],
        for (final target in controller.markTargets) ...[
          if (available.contains(LabValueType.markedCount))
            option('marcados em $target', MarkedCountExpr(target)),
          if (available.contains(LabValueType.isMarked))
            option('$target[?] marcado', IsMarkedExpr(target, null)),
        ],
        if (available.contains(LabValueType.linesCount))
          option('linhas', const LinesCountExpr()),
      ]),
      _PickerSection('Contas', [
        if (available.contains(LabValueType.textLen))
          option('tamanho(?)', const TextLenExpr(null)),
        if (available.contains(LabValueType.plus))
          option('? + ?', const BinExpr('+', null, null)),
        if (available.contains(LabValueType.minus))
          option('? − ?', const BinExpr('−', null, null)),
        if (available.contains(LabValueType.dist))
          option('distância(?, ?)', const DistExpr(null, null)),
      ]),
      if (available.contains(LabValueType.compare))
        _PickerSection('Comparações', [
          for (final op in const ['<', '≤', '>', '≥', '=', '≠'])
            option('? $op ?', CmpExpr(op, null, null)),
        ]),
      if (available.contains(LabValueType.logic))
        _PickerSection('Lógica', [
          for (final op in const ['e', 'ou'])
            option('? $op ?', LogicExpr(op, null, null)),
        ]),
    ],
  );
});

/// Same expression family: preserves both already-filled operands.
LabExpr _preserveSlots(LabExpr? previous, LabExpr next) =>
    switch ((previous, next)) {
      (BinExpr(:final a, :final b), BinExpr(:final op)) => BinExpr(op, a, b),
      (CmpExpr(:final a, :final b), CmpExpr(:final op)) => CmpExpr(op, a, b),
      (LogicExpr(:final a, :final b), LogicExpr(:final op)) =>
        LogicExpr(op, a, b),
      (ItemExpr(:final index), ItemExpr(:final vector)) =>
        ItemExpr(vector, index),
      _ => next,
    };
