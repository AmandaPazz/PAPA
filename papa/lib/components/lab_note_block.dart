import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Conteúdo de um [NoteBlock]: campo de texto livre, salvo a cada mudança.
class LabNoteView extends StatefulWidget {
  final NoteBlock block;
  final VoidCallback onChanged;

  const LabNoteView({super.key, required this.block, required this.onChanged});

  @override
  State<LabNoteView> createState() => _LabNoteViewState();
}

class _LabNoteViewState extends State<LabNoteView> {
  late final _campo = TextEditingController(text: widget.block.text);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _campo,
      minLines: 2,
      maxLines: 8,
      style: ProgressStyle.text(14, ProgressStyle.dark),
      decoration: InputDecoration(
        hintText: 'Escreva suas ideias aqui',
        filled: true,
        fillColor: TrailStyle.tint(ProgressStyle.yellow),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      onChanged: (texto) {
        widget.block.text = texto;
        widget.onChanged();
      },
    );
  }
}
