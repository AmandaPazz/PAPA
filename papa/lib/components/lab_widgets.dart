import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'trail_style.dart';

/// Returns [ms] milliseconds, or zero when animations are disabled.
Duration labDuration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Floating white card (matching the trail card style).
class LabCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  const LabCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        boxShadow: TrailStyle.floatingShadow,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1.5),
      ),
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
  }
}

/// Small rounded square icon button with a light tinted background.
class LabIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;

  const LabIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = ProgressStyle.blue,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onPressed == null
            ? ProgressStyle.neutral
            : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null ? ProgressStyle.muted : color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small pill text button (used for actions inside workspace blocks).
class LabPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool selected;
  final Color color;

  const LabPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
    this.color = ProgressStyle.blue,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : color;
    return Material(
      color: selected ? color : color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: foreground),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: ProgressStyle.strong(12.5, foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prompts the user for text in a modal dialog; returns null if canceled.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  bool numeric = false,
  String? hint,
  String? Function(String text)? validate,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPromptDialog(
    title: title,
    initial: initial,
    numeric: numeric,
    hint: hint,
    validate: validate,
  ),
);

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String initial;
  final bool numeric;
  final String? hint;

  /// Validation error shown below the input; null if valid to save.
  final String? Function(String text)? validate;

  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.numeric,
    required this.hint,
    this.validate,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  void _save() {
    final error = widget.validate?.call(_controller.text.trim());
    if (error != null) return setState(() => _error = error);
    Navigator.of(context).pop(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.title, style: ProgressStyle.title(17)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: widget.numeric
            ? const TextInputType.numberWithOptions(signed: true)
            : TextInputType.text,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: _error,
          errorMaxLines: 2,
          filled: true,
          fillColor: ProgressStyle.neutral,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ProgressStyle.blue),
          onPressed: _save,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Animates size changes of [child]; with reduced motion, snaps immediately
/// because `AnimatedSize` does not support zero duration.
class LabAnimatedSize extends StatelessWidget {
  final Widget child;

  const LabAnimatedSize({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
