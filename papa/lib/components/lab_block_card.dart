import 'package:flutter/material.dart';

import '../controllers/lab_workspace.dart';
import '../models/lab_block.dart';
import 'lab_grid_block.dart';
import 'lab_note_block.dart';
import 'lab_table_block.dart';
import 'lab_variables_block.dart';
import 'lab_vector_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Ícone e cor de cada ferramenta.
(IconData, Color) visualDaFerramenta(LabBlockKind kind) => switch (kind) {
  LabBlockKind.vector => (Icons.view_week_rounded, ProgressStyle.blue),
  LabBlockKind.table => (
    Icons.table_chart_rounded,
    ProgressStyle.areaColors['implementation']!,
  ),
  LabBlockKind.grid => (
    Icons.grid_on_rounded,
    ProgressStyle.areaColors['brute_force']!,
  ),
  LabBlockKind.variables => (Icons.exposure_rounded, TrailStyle.accent),
  LabBlockKind.note => (
    Icons.sticky_note_2_rounded,
    ProgressStyle.areaColors['techniques']!,
  ),
};

/// Conteúdo de um bloco, só para olhar ou para editar.
Widget conteudoDoBloco(
  LabBlock bloco,
  VoidCallback onChanged, {
  bool readOnly = false,
}) => switch (bloco) {
  VectorBlock() => LabVectorView(
    block: bloco,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  TableBlock() => LabTableView(
    block: bloco,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  GridBlock() => LabGridView(
    block: bloco,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  VariablesBlock() => LabVariablesView(
    block: bloco,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  NoteBlock() => LabNoteView(block: bloco, onChanged: onChanged),
};

/// Cartão de um bloco na área de trabalho: cabeçalho com nome editável,
/// recolher, remover e alça de arrastar. Entra crescendo e sai encolhendo.
class LabBlockCard extends StatefulWidget {
  final LabBlock block;
  final LabWorkspace workspace;
  final int index;

  /// Toca a animação de entrada (bloco recém-adicionado).
  final bool animateIn;

  const LabBlockCard({
    super.key,
    required this.block,
    required this.workspace,
    required this.index,
    this.animateIn = false,
  });

  @override
  State<LabBlockCard> createState() => _LabBlockCardState();
}

class _LabBlockCardState extends State<LabBlockCard>
    with SingleTickerProviderStateMixin {
  late final _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.animateIn ? 0 : 1,
  );
  late final _curvaTamanho = CurvedAnimation(
    parent: _entrada,
    curve: Curves.easeOut,
  );
  late final _curvaEscala = CurvedAnimation(
    parent: _entrada,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  late final _escala = Tween(begin: 0.92, end: 1.0).animate(_curvaEscala);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrada.value = 1;
    } else if (_entrada.value == 0) {
      _entrada.forward();
    }
  }

  @override
  void dispose() {
    _curvaTamanho.dispose();
    _curvaEscala.dispose();
    _entrada.dispose();
    super.dispose();
  }

  Future<void> _remover() async {
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _entrada.reverse().orCancel.catchError((_) {});
    }
    if (mounted) widget.workspace.remove(widget.block.id);
  }

  Future<void> _renomear() async {
    final novo = await pedirTexto(
      context,
      titulo: 'Nome do bloco',
      inicial: widget.block.title,
    );
    if (novo == null || novo.trim().isEmpty) return;
    widget.block.title = novo.trim();
    widget.workspace.changed();
  }

  @override
  Widget build(BuildContext context) {
    final bloco = widget.block;
    final (icone, cor) = visualDaFerramenta(bloco.kind);
    return SizeTransition(
      sizeFactor: _curvaTamanho,
      child: FadeTransition(
        opacity: _entrada,
        child: ScaleTransition(
          scale: _escala,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: LabCard(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ReorderableDragStartListener(
                        index: widget.index,
                        child: Tooltip(
                          message: 'Arrastar para mudar a ordem',
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: cor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icone, size: 18, color: cor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _renomear,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              bloco.title,
                              overflow: TextOverflow.ellipsis,
                              style: ProgressStyle.title(15),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: bloco.collapsed ? 'Expandir' : 'Recolher',
                        onPressed: () =>
                            widget.workspace.toggleCollapsed(bloco),
                        icon: AnimatedRotation(
                          turns: bloco.collapsed ? -0.25 : 0,
                          duration: labDuration(context, 200),
                          child: const Icon(Icons.expand_more_rounded),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Remover bloco',
                        onPressed: _remover,
                        color: ProgressStyle.muted,
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                      ReorderableDragStartListener(
                        index: widget.index,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            color: ProgressStyle.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  LabAnimatedSize(
                    child: bloco.collapsed
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 8, right: 4),
                            child: conteudoDoBloco(
                              bloco,
                              widget.workspace.changed,
                            ),
                          ),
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
