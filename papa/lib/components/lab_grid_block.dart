import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Contents of a [GridBlock]: in Paint mode, tapping toggles cell color; in
/// Edit mode, tapping edits cell text. Rows and columns scale via + / −.
class LabGridView extends StatefulWidget {
  final GridBlock block;
  final VoidCallback onChanged;
  final bool readOnly;

  /// Fill color for painted cells.
  final Color paint;

  const LabGridView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
    this.paint = TrailStyle.accent,
  });

  @override
  State<LabGridView> createState() => _LabGridViewState();
}

class _LabGridViewState extends State<LabGridView> {
  bool _paintMode = true;

  static const _cellSize = 36.0;

  GridBlock get _grid => widget.block;

  Future<void> _onCellTap(int r, int c) async {
    if (_paintMode) {
      _grid.togglePaint(r, c);
      widget.onChanged();
      return;
    }
    final nextValue = await promptText(
      context,
      title: 'Linha ${r + 1}, coluna ${c + 1}',
      initial: _grid.cells[r][c],
    );
    if (nextValue == null) return;
    _grid.cells[r][c] = nextValue.trim();
    widget.onChanged();
  }

  void _resize(int deltaRows, int deltaCols) {
    _grid.resize(_grid.rowCount + deltaRows, _grid.columnCount + deltaCols);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final duration = labDuration(context, 220);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              for (var r = 0; r < _grid.rowCount; r++)
                Row(
                  children: [
                    for (var c = 0; c < _grid.columnCount; c++)
                      _buildCell(r, c, duration),
                  ],
                ),
            ],
          ),
        ),
        if (!widget.readOnly) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              LabPillButton(
                label: 'Pintar',
                icon: Icons.format_color_fill_rounded,
                selected: _paintMode,
                color: TrailStyle.accent,
                onPressed: () => setState(() => _paintMode = true),
              ),
              LabPillButton(
                label: 'Editar',
                icon: Icons.edit_rounded,
                selected: !_paintMode,
                onPressed: () => setState(() => _paintMode = false),
              ),
              _SizeButton('Linha', add: true, onPressed: () => _resize(1, 0)),
              _SizeButton(
                'Linha',
                add: false,
                onPressed: _grid.rowCount <= 1 ? null : () => _resize(-1, 0),
              ),
              _SizeButton('Coluna', add: true, onPressed: () => _resize(0, 1)),
              _SizeButton(
                'Coluna',
                add: false,
                onPressed: _grid.columnCount <= 1
                    ? null
                    : () => _resize(0, -1),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCell(int r, int c, Duration duration) {
    final painted = _grid.isPainted(r, c);
    final value = _grid.cells[r][c];
    return Semantics(
      container: true,
      button: !widget.readOnly,
      selected: painted,
      label: 'Linha ${r + 1}, coluna ${c + 1}: $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.readOnly ? null : () => _onCellTap(r, c),
        child: AnimatedContainer(
          duration: duration,
          width: _cellSize,
          height: _cellSize,
          margin: const EdgeInsets.all(1.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: painted ? widget.paint : ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: value.isEmpty
              ? null
              : FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(
                      value,
                      style: ProgressStyle.strong(
                        12,
                        painted ? Colors.white : ProgressStyle.dark,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Pill button "+ Linha", "− Coluna", etc., with a screen-reader tooltip.
class _SizeButton extends StatelessWidget {
  final String axisLabel;
  final bool add;
  final VoidCallback? onPressed;

  const _SizeButton(this.axisLabel, {required this.add, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${add ? 'Adicionar' : 'Remover'} ${axisLabel.toLowerCase()}',
      child: LabPillButton(
        label: axisLabel,
        icon: add ? Icons.add_rounded : Icons.remove_rounded,
        onPressed: onPressed,
      ),
    );
  }
}
