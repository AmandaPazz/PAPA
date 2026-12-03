import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_program.dart';
import 'lab_program_pickers.dart';
import 'lab_vector_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Block-based program editor: control blocks have reorderable bodies, and
/// value slots open the expression picker.
class LabProgramEditor extends StatelessWidget {
  final LabProgramController controller;

  /// ID of the currently executing block (highlighted in blue).
  final String? running;

  /// ID of the block where an error occurred (highlighted in red).
  final String? error;

  const LabProgramEditor({
    super.key,
    required this.controller,
    this.running,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _StmtList(
        statements: controller.program,
        controller: controller,
        running: running,
        error: error,
        emptyText: 'Toque em "+ bloco" para começar seu algoritmo.',
      ),
    );
  }
}

class _StmtList extends StatelessWidget {
  final List<LabStmt> statements;
  final LabProgramController controller;
  final String? running;
  final String? error;
  final String? emptyText;

  const _StmtList({
    required this.statements,
    required this.controller,
    required this.running,
    required this.error,
    this.emptyText,
  });

  Future<void> _addBlock(BuildContext context) async {
    final type = await pickBlock(context, controller.challenge.palette);
    if (type != null) controller.add(statements, controller.create(type));
  }

  @override
  Widget build(BuildContext context) {
    final editable = !controller.readOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (statements.isEmpty && emptyText != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(emptyText!, style: ProgressStyle.text(13)),
          ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: statements.length,
          onReorderItem: (from, to) =>
              controller.reorder(statements, from, to),
          proxyDecorator: (child, _, _) =>
              Material(color: Colors.transparent, child: child),
          itemBuilder: (context, i) => _StmtBlockCard(
            key: ValueKey(statements[i].id),
            stmt: statements[i],
            index: i,
            controller: controller,
            running: running,
            error: error,
          ),
        ),
        if (editable)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: LabPillButton(
                label: 'bloco',
                icon: Icons.add_rounded,
                onPressed: () => _addBlock(context),
              ),
            ),
          ),
      ],
    );
  }
}

/// A statement block: header with interactive slots and, for control blocks,
/// nested statement bodies.
class _StmtBlockCard extends StatelessWidget {
  final LabStmt stmt;
  final int index;
  final LabProgramController controller;
  final String? running;
  final String? error;

  const _StmtBlockCard({
    super.key,
    required this.stmt,
    required this.index,
    required this.controller,
    required this.running,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    final color = blockColor(stmt);
    final isRunning = stmt.id == running;
    final hasError = stmt.id == error;
    final borderColor = hasError
        ? ProgressStyle.red
        : isRunning
        ? ProgressStyle.blue
        : color.withValues(alpha: 0.35);
    final compact = MediaQuery.sizeOf(context).width < 360;
    Widget buildBody(List<LabStmt> body) => Container(
      margin: EdgeInsets.only(left: compact ? 4 : 6, top: 6),
      padding: EdgeInsets.only(left: compact ? 6 : 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: _StmtList(
        statements: body,
        controller: controller,
        running: running,
        error: error,
      ),
    );
    return Semantics(
      container: true,
      label:
          'Bloco ${_StmtHeader.describe(stmt)}'
          '${isRunning ? ', rodando' : ''}${hasError ? ', com erro' : ''}',
      child: AnimatedContainer(
        duration: labDuration(context, 200),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
        decoration: BoxDecoration(
          color: isRunning
              ? ProgressStyle.softBlue
              : hasError
              ? TrailStyle.tint(ProgressStyle.red)
              : TrailStyle.tint(color),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: isRunning || hasError ? 2.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _StmtHeader(
                    stmt: stmt,
                    controller: controller,
                    color: color,
                  ),
                ),
                if (!controller.readOnly) ...[
                  IconButton(
                    tooltip: 'Apagar bloco',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    iconSize: 18,
                    color: ProgressStyle.muted,
                    onPressed: () => controller.remove(stmt.id),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: ProgressStyle.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (stmt case IfStmt(:final then, :final otherwise)) ...[
              buildBody(then),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('senão', style: ProgressStyle.title(13, color)),
              ),
              buildBody(otherwise),
            ] else
              for (final b in stmt.bodies) buildBody(b),
          ],
        ),
      ),
    );
  }
}

/// Statement header text and interactive slots, wrapping across lines if needed.
class _StmtHeader extends StatelessWidget {
  final LabStmt stmt;
  final LabProgramController controller;
  final Color color;

  const _StmtHeader({
    required this.stmt,
    required this.controller,
    required this.color,
  });

  /// Plain-text summary of [s] (for screen readers and step captions).
  static String describe(LabStmt s) => switch (s) {
    ForEachStmt(:final varName, :final vector) =>
      'Para cada elemento $varName em $vector',
    ForIndexStmt(:final varName, :final vector) =>
      'Para cada posição $varName em $vector',
    ForRangeStmt(:final varName, :final from, :final to) =>
      'Para $varName de ${from?.label ?? '?'} até ${to?.label ?? '?'}',
    WhileStmt(:final cond) => 'Repetir enquanto ${cond?.label ?? '?'}',
    IfStmt(:final cond) => 'Se ${cond?.label ?? '?'}',
    AssignStmt(:final kind, :final varName, :final expr) =>
      '${kind.label} $varName: ${expr?.label ?? '?'}',
    VecAddStmt(:final vector, :final index, :final expr) =>
      'somar ${expr?.label ?? '?'} em $vector[${index?.label ?? '?'}]',
    MarkStmt(:final target, :final index) =>
      'marcar $target[${index?.label ?? '?'}]',
    ClearMarksStmt(:final target) => 'desmarcar tudo em $target',
    AppendWordStmt(:final expr) =>
      'adicionar ${expr?.label ?? '?'} na linha atual',
    NewLineStmt() => 'começar nova linha',
    PointerStmt(:final pointer, :final vector, :final index) =>
      'mover seta $pointer em $vector para ${index?.label ?? '?'}',
  };

  @override
  Widget build(BuildContext context) {
    // Plain text is already included in the block's semantic label.
    Widget plain(String text) => ExcludeSemantics(
      child: Text(text, style: ProgressStyle.strong(13.5, ProgressStyle.dark)),
    );
    Widget keyword(String text) => ExcludeSemantics(
      child: Text(text, style: ProgressStyle.title(13.5, color)),
    );
    Widget nameSlot(
      String value,
      List<String> options,
      void Function(String) update, {
      bool isVariable = false,
    }) => _NameSlot(
      value: value,
      controller: controller,
      options: options,
      isVariable: isVariable,
      onChanged: (v) {
        update(v);
        controller.changed();
      },
    );
    Widget exprSlot(LabExpr? e, void Function(LabExpr) update) => LabExprSlot(
      expr: e,
      controller: controller,
      onChanged: (v) {
        update(v);
        controller.changed();
      },
    );
    final parts = switch (stmt) {
      ForEachStmt b => [
        keyword('Para cada elemento'),
        nameSlot(
          b.varName,
          controller.variables,
          (v) => b.varName = v,
          isVariable: true,
        ),
        plain('em'),
        nameSlot(b.vector, controller.vectors, (v) => b.vector = v),
      ],
      ForIndexStmt b => [
        keyword('Para cada posição'),
        nameSlot(
          b.varName,
          controller.variables,
          (v) => b.varName = v,
          isVariable: true,
        ),
        plain('em'),
        nameSlot(b.vector, controller.vectors, (v) => b.vector = v),
      ],
      ForRangeStmt b => [
        keyword('Para'),
        nameSlot(
          b.varName,
          controller.variables,
          (v) => b.varName = v,
          isVariable: true,
        ),
        plain('de'),
        exprSlot(b.from, (v) => b.from = v),
        plain('até'),
        exprSlot(b.to, (v) => b.to = v),
      ],
      WhileStmt b => [
        keyword('Repetir enquanto'),
        exprSlot(b.cond, (v) => b.cond = v),
      ],
      IfStmt b => [keyword('Se'), exprSlot(b.cond, (v) => b.cond = v)],
      AssignStmt b => [
        keyword(b.kind.label),
        nameSlot(
          b.varName,
          controller.variables,
          (v) => b.varName = v,
          isVariable: true,
        ),
        plain(':'),
        exprSlot(b.expr, (v) => b.expr = v),
      ],
      VecAddStmt b => [
        keyword('somar'),
        exprSlot(b.expr, (v) => b.expr = v),
        plain('em'),
        nameSlot(b.vector, controller.vectors, (v) => b.vector = v),
        plain('['),
        exprSlot(b.index, (v) => b.index = v),
        plain(']'),
      ],
      MarkStmt b => [
        keyword('marcar'),
        nameSlot(b.target, controller.markTargets, (v) => b.target = v),
        plain('['),
        exprSlot(b.index, (v) => b.index = v),
        plain(']'),
      ],
      ClearMarksStmt b => [
        keyword('desmarcar tudo em'),
        nameSlot(b.target, controller.markTargets, (v) => b.target = v),
      ],
      AppendWordStmt b => [
        keyword('adicionar'),
        exprSlot(b.expr, (v) => b.expr = v),
        plain('na linha atual'),
      ],
      NewLineStmt() => [keyword('começar nova linha')],
      PointerStmt b => [
        keyword('mover seta'),
        nameSlot(
          b.pointer,
          const ['p', 'q', 'esq', 'dir'],
          (v) => b.pointer = v,
        ),
        plain('em'),
        nameSlot(b.vector, controller.vectors, (v) => b.vector = v),
        plain('para'),
        exprSlot(b.index, (v) => b.index = v),
      ],
    };
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: parts,
    );
  }
}

/// Name slot (variable, vector, or mark target).
class _NameSlot extends StatelessWidget {
  final String value;
  final LabProgramController controller;
  final List<String> options;
  final bool isVariable;
  final ValueChanged<String> onChanged;

  const _NameSlot({
    required this.value,
    required this.controller,
    required this.options,
    required this.isVariable,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _SlotPill(
      text: value,
      semanticLabel: 'Trocar $value',
      color: isVariable && controller.loopVariables.contains(value)
          ? variableColor(value)
          : null,
      onTap: controller.readOnly
          ? null
          : () async {
              final next = await pickName(
                context,
                title: isVariable ? 'Escolher variável' : 'Escolher',
                options: options,
                variableController: isVariable ? controller : null,
              );
              if (next != null) onChanged(next);
            },
    );
  }
}

/// Value expression slot: empty (`?`), a leaf value, or a nested expression
/// with its own inner slots.
class LabExprSlot extends StatelessWidget {
  final LabExpr? expr;
  final LabProgramController controller;
  final ValueChanged<LabExpr> onChanged;

  const LabExprSlot({
    super.key,
    required this.expr,
    required this.controller,
    required this.onChanged,
  });

  Future<void> _replace(BuildContext context) async {
    final next = await pickValue(context, controller, current: expr);
    if (next != null) onChanged(next);
  }

  Widget _childSlot(LabExpr? e, LabExpr Function(LabExpr) wrap) => LabExprSlot(
    expr: e,
    controller: controller,
    onChanged: (v) => onChanged(wrap(v)),
  );

  @override
  Widget build(BuildContext context) {
    final onTap = controller.readOnly ? null : () => _replace(context);
    final e = expr;
    Widget operatorPill(String text) =>
        _SlotPill(text: text, onTap: onTap, isOperator: true);
    final parts = switch (e) {
      null => null,
      BinExpr(:final op, :final a, :final b) => [
        _childSlot(a, (v) => BinExpr(op, v, b)),
        operatorPill(op),
        _childSlot(b, (v) => BinExpr(op, a, v)),
      ],
      CmpExpr(:final op, :final a, :final b) => [
        _childSlot(a, (v) => CmpExpr(op, v, b)),
        operatorPill(op),
        _childSlot(b, (v) => CmpExpr(op, a, v)),
      ],
      LogicExpr(:final op, :final a, :final b) => [
        _childSlot(a, (v) => LogicExpr(op, v, b)),
        operatorPill(op),
        _childSlot(b, (v) => LogicExpr(op, a, v)),
      ],
      DistExpr(:final a, :final b) => [
        operatorPill('distância('),
        _childSlot(a, (v) => DistExpr(v, b)),
        _childSlot(b, (v) => DistExpr(a, v)),
        operatorPill(')'),
      ],
      TextLenExpr(:final of) => [
        operatorPill('tamanho('),
        _childSlot(of, TextLenExpr.new),
        operatorPill(')'),
      ],
      ItemExpr(:final vector, :final index) => [
        operatorPill('$vector['),
        _childSlot(index, (v) => ItemExpr(vector, v)),
        operatorPill(']'),
      ],
      IsMarkedExpr(:final target, :final index) => [
        operatorPill('$target['),
        _childSlot(index, (v) => IsMarkedExpr(target, v)),
        operatorPill('] marcado'),
      ],
      NumExpr() ||
      VarExpr() ||
      VecLenExpr() ||
      MarkedCountExpr() ||
      LinesCountExpr() => null,
    };
    if (parts == null) {
      return _SlotPill(
        text: e?.label ?? '?',
        isEmpty: e == null,
        color: e is VarExpr && controller.loopVariables.contains(e.name)
            ? variableColor(e.name)
            : null,
        semanticLabel: e == null ? 'Encaixe vazio' : 'Trocar ${e.label}',
        onTap: onTap,
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ProgressStyle.border),
      ),
      child: Wrap(
        spacing: 3,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: parts,
      ),
    );
  }
}

/// Tappable white pill for expression and name slots.
class _SlotPill extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool isEmpty;
  final bool isOperator;
  final String? semanticLabel;

  /// Loop variable color shown by this pill (null for other values).
  final Color? color;

  const _SlotPill({
    required this.text,
    required this.onTap,
    this.isEmpty = false,
    this.isOperator = false,
    this.semanticLabel,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel ?? text,
      excludeSemantics: true,
      child: Material(
        color: isOperator
            ? Colors.transparent
            : isEmpty
            ? TrailStyle.tint(TrailStyle.accent)
            : color != null
            ? TrailStyle.tint(color!)
            : Colors.white,
        shape: StadiumBorder(
          side: isOperator
              ? BorderSide.none
              : BorderSide(
                  color: isEmpty
                      ? TrailStyle.accent
                      : color ?? ProgressStyle.border,
                  width: color != null ? 1.5 : 1,
                ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isOperator ? 2 : 9,
              vertical: 5,
            ),
            child: Text(
              text,
              style: ProgressStyle.strong(
                13,
                isEmpty
                    ? TrailStyle.ink(TrailStyle.accent)
                    : color != null
                    ? TrailStyle.ink(color!)
                    : ProgressStyle.dark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain-text description of statement [s].
String blockLabel(LabStmt s) => _StmtHeader.describe(s);
