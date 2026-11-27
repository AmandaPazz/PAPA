import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Conteúdo de um [GridBlock]: no modo Pintar o toque pinta a célula; no
/// modo Editar, muda o valor. Linhas e colunas com + e −.
class LabGridView extends StatefulWidget {
  final GridBlock block;
  final VoidCallback onChanged;
  final bool readOnly;

  /// Cor das células pintadas.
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
  bool _pintar = true;

  static const _lado = 36.0;

  GridBlock get _grade => widget.block;

  Future<void> _tocar(int r, int c) async {
    if (_pintar) {
      _grade.togglePaint(r, c);
      widget.onChanged();
      return;
    }
    final novo = await pedirTexto(
      context,
      titulo: 'Linha ${r + 1}, coluna ${c + 1}',
      inicial: _grade.cells[r][c],
    );
    if (novo == null) return;
    _grade.cells[r][c] = novo.trim();
    widget.onChanged();
  }

  void _tamanho(int dl, int dc) {
    _grade.resize(_grade.rowCount + dl, _grade.columnCount + dc);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final duracao = labDuration(context, 220);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              for (var r = 0; r < _grade.rowCount; r++)
                Row(
                  children: [
                    for (var c = 0; c < _grade.columnCount; c++)
                      _celula(r, c, duracao),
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
                selected: _pintar,
                color: TrailStyle.accent,
                onPressed: () => setState(() => _pintar = true),
              ),
              LabPillButton(
                label: 'Editar',
                icon: Icons.edit_rounded,
                selected: !_pintar,
                onPressed: () => setState(() => _pintar = false),
              ),
              _Tamanho('Linha', mais: true, onPressed: () => _tamanho(1, 0)),
              _Tamanho(
                'Linha',
                mais: false,
                onPressed: _grade.rowCount <= 1 ? null : () => _tamanho(-1, 0),
              ),
              _Tamanho('Coluna', mais: true, onPressed: () => _tamanho(0, 1)),
              _Tamanho(
                'Coluna',
                mais: false,
                onPressed: _grade.columnCount <= 1
                    ? null
                    : () => _tamanho(0, -1),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _celula(int r, int c, Duration duracao) {
    final pintada = _grade.isPainted(r, c);
    final valor = _grade.cells[r][c];
    return Semantics(
      container: true,
      button: !widget.readOnly,
      selected: pintada,
      label: 'Linha ${r + 1}, coluna ${c + 1}: $valor',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.readOnly ? null : () => _tocar(r, c),
        child: AnimatedContainer(
          duration: duracao,
          width: _lado,
          height: _lado,
          margin: const EdgeInsets.all(1.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: pintada ? widget.paint : ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: valor.isEmpty
              ? null
              : FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(
                      valor,
                      style: ProgressStyle.strong(
                        12,
                        pintada ? Colors.white : ProgressStyle.dark,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Pílula "+ Linha", "− Coluna"... com dica para o leitor de tela.
class _Tamanho extends StatelessWidget {
  final String parte;
  final bool mais;
  final VoidCallback? onPressed;

  const _Tamanho(this.parte, {required this.mais, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${mais ? 'Adicionar' : 'Remover'} ${parte.toLowerCase()}',
      child: LabPillButton(
        label: parte,
        icon: mais ? Icons.add_rounded : Icons.remove_rounded,
        onPressed: onPressed,
      ),
    );
  }
}
