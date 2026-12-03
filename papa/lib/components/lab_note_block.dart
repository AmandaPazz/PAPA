import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Contents of a [NoteBlock]: free-form text field saved on every change.
class LabNoteView extends StatefulWidget {
  final NoteBlock block;
  final VoidCallback onChanged;

  const LabNoteView({super.key, required this.block, required this.onChanged});

  @override
  State<LabNoteView> createState() => _LabNoteViewState();
}

class _LabNoteViewState extends State<LabNoteView> {
  late final _controller = TextEditingController(text: widget.block.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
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
      onChanged: (text) {
        widget.block.text = text;
        widget.onChanged();
      },
    );
  }
}
