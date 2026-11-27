import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';

/// Conteúdo de um [TableBlock]: cabeçalhos e células editáveis com um toque,
/// linhas e colunas com + e −.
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

  static const _largura = 76.0;

  Future<void> _editar(
    BuildContext context,
    String titulo,
    String atual,
    void Function(String) salvar,
  ) async {
    final novo = await pedirTexto(context, titulo: titulo, inicial: atual);
    if (novo == null) return;
    salvar(novo.trim());
    onChanged();
  }

  Widget _celula(
    BuildContext context,
    String texto, {
    required bool cabecalho,
    required String titulo,
    required void Function(String) salvar,
  }) {
    return Semantics(
      container: true,
      button: !readOnly,
      label: '$titulo: $texto',
      excludeSemantics: true,
      child: InkWell(
        onTap: readOnly ? null : () => _editar(context, titulo, texto, salvar),
        child: Container(
          width: _largura,
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          color: cabecalho ? ProgressStyle.softBlue : Colors.white,
          child: Text(
            texto,
            textAlign: TextAlign.center,
            style: cabecalho
                ? ProgressStyle.strong(13, ProgressStyle.blue)
                : ProgressStyle.text(13, ProgressStyle.dark),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(_largura),
              defaultVerticalAlignment:
                  TableCellVerticalAlignment.intrinsicHeight,
              border: TableBorder.all(color: ProgressStyle.border),
              children: [
                TableRow(
                  children: [
                    for (final (c, h) in block.headers.indexed)
                      _celula(
                        context,
                        h,
                        cabecalho: true,
                        titulo: 'Cabeçalho da coluna ${c + 1}',
                        salvar: (v) => block.headers[c] = v,
                      ),
                  ],
                ),
                for (final (r, linha) in block.rows.indexed)
                  TableRow(
                    children: [
                      for (final (c, v) in linha.indexed)
                        _celula(
                          context,
                          v,
                          cabecalho: false,
                          titulo: '${block.headers[c]}, linha ${r + 1}',
                          salvar: (novo) => linha[c] = novo,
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
