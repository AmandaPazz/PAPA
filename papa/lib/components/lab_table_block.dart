import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';

/// Contents of a [TableBlock]: tap-to-edit headers and cells, plus + / −
/// controls for rows and columns.
class LabTableView extends StatelessWidget {
  final TableBlock block;
  final VoidCallback onChanged;
  final bool readOnly;

  const LabTableView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
  });

  static const _columnWidth = 76.0;

  Future<void> _editCell(
    BuildContext context,
    String title,
    String current,
    void Function(String) save,
  ) async {
    final nextValue = await promptText(context, title: title, initial: current);
    if (nextValue == null) return;
    save(nextValue.trim());
    onChanged();
  }

  Widget _buildCell(
    BuildContext context,
    String text, {
    required bool isHeader,
    required String title,
    required double colWidth,
    required void Function(String) save,
  }) {
    return Semantics(
      container: true,
      button: !readOnly,
      label: '$title: $text',
      excludeSemantics: true,
      child: InkWell(
        onTap: readOnly ? null : () => _editCell(context, title, text, save),
        child: Container(
          width: colWidth,
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          color: isHeader ? ProgressStyle.softBlue : Colors.white,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: isHeader
                ? ProgressStyle.strong(13, ProgressStyle.blue)
                : ProgressStyle.text(13, ProgressStyle.dark),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textScale =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4).scale(1);
    final colWidth = _columnWidth * textScale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Table(
              defaultColumnWidth: FixedColumnWidth(colWidth),
              defaultVerticalAlignment:
                  TableCellVerticalAlignment.intrinsicHeight,
              border: TableBorder.all(color: ProgressStyle.border),
              children: [
                TableRow(
                  children: [
                    for (final (c, h) in block.headers.indexed)
                      _buildCell(
                        context,
                        h,
                        isHeader: true,
                        colWidth: colWidth,
                        title: 'Cabeçalho da coluna ${c + 1}',
                        save: (v) => block.headers[c] = v,
                      ),
                  ],
                ),
                for (final (r, row) in block.rows.indexed)
                  TableRow(
                    children: [
                      for (final (c, v) in row.indexed)
                        _buildCell(
                          context,
                          v,
                          isHeader: false,
                          colWidth: colWidth,
                          title: '${block.headers[c]}, linha ${r + 1}',
                          save: (nextValue) => row[c] = nextValue,
                        ),
                    ],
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
            children: [
              LabPillButton(
                label: 'Linha',
                icon: Icons.add_rounded,
                onPressed: () {
                  block.addRow();
                  onChanged();
                },
              ),
              LabPillButton(
                label: 'Linha',
                icon: Icons.remove_rounded,
                onPressed: block.rows.isEmpty
                    ? null
                    : () {
                        block.removeRow();
                        onChanged();
                      },
              ),
              LabPillButton(
                label: 'Coluna',
                icon: Icons.add_rounded,
                onPressed: () {
                  block.addColumn();
                  onChanged();
                },
              ),
              LabPillButton(
                label: 'Coluna',
                icon: Icons.remove_rounded,
                onPressed: block.headers.length <= 1
                    ? null
                    : () {
                        block.removeColumn();
                        onChanged();
                      },
              ),
            ],
          ),
        ],
      ],
    );
  }
}
