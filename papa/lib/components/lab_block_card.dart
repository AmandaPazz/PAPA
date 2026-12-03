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

/// Icon and accent color for each workspace tool kind.
(IconData, Color) toolAppearance(LabBlockKind kind) => switch (kind) {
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

/// Renders the body of [block], either editable or read-only.
Widget buildBlockContent(
  LabBlock block,
  VoidCallback onChanged, {
  bool readOnly = false,
}) => switch (block) {
  VectorBlock() => LabVectorView(
    block: block,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  TableBlock() => LabTableView(
    block: block,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  GridBlock() => LabGridView(
    block: block,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  VariablesBlock() => LabVariablesView(
    block: block,
    onChanged: onChanged,
    readOnly: readOnly,
  ),
  NoteBlock() => LabNoteView(block: block, onChanged: onChanged),
};

/// Card for a workspace block: editable title header, collapse/expand, delete,
/// and drag handle. Animates in when added and shrinks out on removal.
class LabBlockCard extends StatefulWidget {
  final LabBlock block;
  final LabWorkspace workspace;
  final int index;

  /// Plays the entrance animation (newly added block).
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
  late final _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.animateIn ? 0 : 1,
  );
  late final _sizeAnimation = CurvedAnimation(
    parent: _entranceController,
    curve: Curves.easeOut,
  );
  late final _scaleAnimation = CurvedAnimation(
    parent: _entranceController,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  late final _scaleTween = Tween(begin: 0.92, end: 1.0).animate(_scaleAnimation);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entranceController.value = 1;
    } else if (_entranceController.value == 0) {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _sizeAnimation.dispose();
    _scaleAnimation.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _remove() async {
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _entranceController.reverse().orCancel.catchError((_) {});
    }
    if (mounted) widget.workspace.remove(widget.block.id);
  }

  Future<void> _rename() async {
    final nextTitle = await promptText(
      context,
      title: 'Nome do bloco',
      initial: widget.block.title,
    );
    if (nextTitle == null || nextTitle.trim().isEmpty) return;
    widget.block.title = nextTitle.trim();
    widget.workspace.changed();
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final (icon, color) = toolAppearance(block.kind);
    return SizeTransition(
      sizeFactor: _sizeAnimation,
      child: FadeTransition(
        opacity: _entranceController,
        child: ScaleTransition(
          scale: _scaleTween,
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
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, size: 18, color: color),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _rename,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              block.title,
                              overflow: TextOverflow.ellipsis,
                              style: ProgressStyle.title(15),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: block.collapsed ? 'Expandir' : 'Recolher',
                        onPressed: () =>
                            widget.workspace.toggleCollapsed(block),
                        icon: AnimatedRotation(
                          turns: block.collapsed ? -0.25 : 0,
                          duration: labDuration(context, 200),
                          child: const Icon(Icons.expand_more_rounded),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Remover bloco',
                        onPressed: _remove,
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
                    child: block.collapsed
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 8, right: 4),
                            child: buildBlockContent(
                              block,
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
