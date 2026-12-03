import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Loop variable colors, kept distinct from block colors (orange, purple, blue)
/// so they are easy to tell apart.
const _loopColors = [
  Color(0xFF0F8B8D), // teal
  Color(0xFFC2185B), // pink
  Color(0xFFB45309), // amber
  Color(0xFF15803D), // green
  Color(0xFF4338CA), // indigo
  Color(0xFF0369A1), // sky blue
];
const _colorByName = {'i': 0, 'j': 1, 'k': 2, 'p': 3, 'x': 4, 'y': 5, 'z': 2};

/// Color for a loop variable: shared across the block, expression slots, and
/// pointer arrow. Standard names (`i`, `j`, `k`, `p`, `x`, `y`) have distinct
/// colors.
Color variableColor(String name) =>
    _loopColors[_colorByName[name] ??
        // Other names (e.g. `palavra`) avoid the colors of i, j, and k.
        3 + name.codeUnits.fold(0, (a, b) => a + b) % 3];

/// Color for a vector pointer: standalone pointers (`"seta p"`) use dark gray,
/// while loop pointers match their loop variable color.
Color pointerColor(String name) =>
    name.startsWith('seta ') ? ProgressStyle.dark : variableColor(name);

/// Contents of a [VectorBlock]: indexed cells (tap to highlight, long press to
/// edit) and named pointer arrows that slide smoothly between cells.
class LabVectorView extends StatelessWidget {
  final VectorBlock block;
  final VoidCallback onChanged;

  /// Hides editing controls (used for read-only solution inspection).
  final bool readOnly;

  const LabVectorView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
  });

  static const cellSize = 44.0;
  static const cellStep = 49.0;

  static double _arrowWidth(String name) =>
      name.length > 2 ? cellSize + 30 : cellSize;

  /// Shared font size across all cells: 15, or scaled down so the widest value
  /// fits inside the cell (minus padding and highlighted border width).
  static double cellFontSize(List<String> values, TextScaler textScaler) {
    const usableWidth = cellSize - 6 - 4;
    var maxWidth = 0.0;
    for (final v in values) {
      final tp = TextPainter(
        text: TextSpan(text: v, style: ProgressStyle.title(15)),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      if (tp.width > maxWidth) maxWidth = tp.width;
      tp.dispose();
    }
    return maxWidth > usableWidth ? 15 * usableWidth / maxWidth : 15;
  }

  Future<void> _editCell(BuildContext context, int i) async {
    final nextValue = await promptText(
      context,
      title: 'Valor da posição $i',
      initial: block.values[i],
    );
    if (nextValue == null) return;
    block.values[i] = nextValue.trim();
    onChanged();
  }

  Future<void> _editAll(BuildContext context) async {
    final nextText = await promptText(
      context,
      title: 'Valores do vetor',
      initial: block.values.join(' '),
      hint: 'Separe com espaços: 3 1 4 1 5',
    );
    if (nextText == null) return;
    final values = nextText.trim().split(RegExp(r'[\s,;]+'))
      ..removeWhere((v) => v.isEmpty);
    block.values
      ..clear()
      ..addAll(values);
    block.highlighted.removeWhere((i) => i >= values.length);
    for (final name in block.pointers.keys.toList()) {
      if (values.isEmpty) {
        block.pointers.remove(name);
      } else {
        block.pointers[name] = block.pointers[name]!.clamp(
          0,
          values.length - 1,
        );
      }
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final n = block.values.length;
    final duration = labDuration(context, 260);
    final textScaler = MediaQuery.textScalerOf(context);
    final fontSize = cellFontSize(block.values, textScaler);
    final textScale = textScaler.scale(1);
    final arrowHeight = math.max(34.0, 18.0 * textScale + 18.0);
    final indexHeight = math.max(20.0, 14.0 * textScale + 6.0);
    // Pointers targeting the same cell sit side-by-side, centered.
    final groups = <int, List<String>>{};
    for (final MapEntry(:key, :value) in block.pointers.entries) {
      groups.putIfAbsent(value, () => []).add(key);
    }
    final offsetByPointer = {
      for (final g in groups.values)
        for (final (k, name) in g.indexed) name: (k - (g.length - 1) / 2) * 18,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: n == 0 ? 0 : n * cellStep - (cellStep - cellSize),
            height: arrowHeight + cellSize + indexHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < n; i++)
                  Positioned(
                    left: i * cellStep,
                    top: arrowHeight,
                    child: _VectorCell(
                      value: block.values[i],
                      fontSize: fontSize,
                      index: i,
                      highlighted: block.highlighted.contains(i),
                      duration: duration,
                      onTap: readOnly
                          ? null
                          : () {
                              block.toggleHighlight(i);
                              onChanged();
                            },
                      onLongPress: readOnly
                          ? null
                          : () => _editCell(context, i),
                    ),
                  ),
                for (final MapEntry(key: name, value: i)
                    in block.pointers.entries)
                  AnimatedPositioned(
                    key: ValueKey('ponteiro_$name'),
                    duration: duration,
                    curve: Curves.easeOutBack,
                    // Long names ("seta esq") get a wider arrow container.
                    left:
                        i * cellStep +
                        offsetByPointer[name]! -
                        (_arrowWidth(name) - cellSize) / 2,
                    top: 0,
                    width: _arrowWidth(name),
                    child: LabPointerArrow(name: name),
                  ),
              ],
            ),
          ),
        ),
        if (!readOnly) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LabIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Adicionar célula',
                onPressed: () {
                  block.addCell();
                  onChanged();
                },
              ),
              LabIconButton(
                icon: Icons.remove_rounded,
                tooltip: 'Remover última célula',
                onPressed: n == 0
                    ? null
                    : () {
                        block.removeLast();
                        onChanged();
                      },
              ),
              LabIconButton(
                icon: Icons.edit_rounded,
                tooltip: 'Editar valores',
                onPressed: () => _editAll(context),
              ),
              for (final name in const ['i', 'j'])
                _PointerControl(
                  name: name,
                  active: block.pointers.containsKey(name),
                  onToggle: n == 0
                      ? null
                      : () {
                          block.togglePointer(name);
                          onChanged();
                        },
                  onMove: (d) {
                    block.movePointer(name, d);
                    onChanged();
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Toque para destacar; segure para editar.',
            style: ProgressStyle.text(11.5),
          ),
        ],
      ],
    );
  }
}

/// Downward-pointing arrow badge with the pointer's name.
class LabPointerArrow extends StatelessWidget {
  final String name;

  const LabPointerArrow({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final color = pointerColor(name);
    return Semantics(
      container: true,
      label: 'Ponteiro $name',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(name, style: ProgressStyle.title(12, Colors.white)),
            ),
          ),
          Icon(Icons.arrow_drop_down_rounded, color: color, size: 16),
        ],
      ),
    );
  }
}

class _VectorCell extends StatelessWidget {
  final String value;

  /// Shared font size across all cells in the vector.
  final double fontSize;
  final int index;
  final bool highlighted;
  final Duration duration;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _VectorCell({
    required this.value,
    required this.fontSize,
    required this.index,
    required this.highlighted,
    required this.duration,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    const side = LabVectorView.cellSize;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: highlighted,
      label: 'Posição $index: $value',
      excludeSemantics: true,
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            onLongPress: onLongPress,
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOut,
              width: side,
              height: side,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: highlighted
                    ? TrailStyle.tint(TrailStyle.accent)
                    : ProgressStyle.softBlue,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: highlighted ? TrailStyle.accent : ProgressStyle.border,
                  width: highlighted ? 2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: ProgressStyle.title(fontSize)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text('$index', style: ProgressStyle.text(11)),
        ],
      ),
    );
  }
}

class _PointerControl extends StatelessWidget {
  final String name;
  final bool active;
  final VoidCallback? onToggle;
  final ValueChanged<int> onMove;

  const _PointerControl({
    required this.name,
    required this.active,
    required this.onToggle,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final color = pointerColor(name);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LabPillButton(
          label: name,
          icon: Icons.south_rounded,
          color: color,
          selected: active,
          onPressed: onToggle,
        ),
        if (active) ...[
          IconButton(
            tooltip: 'Mover $name para a esquerda',
            visualDensity: VisualDensity.compact,
            color: color,
            onPressed: () => onMove(-1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Mover $name para a direita',
            visualDensity: VisualDensity.compact,
            color: color,
            onPressed: () => onMove(1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ],
    );
  }
}
