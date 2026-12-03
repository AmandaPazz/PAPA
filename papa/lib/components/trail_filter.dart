import 'package:flutter/material.dart';

import 'progress_style.dart';

/// Pill-shaped filter chip: shows [name] and a chevron when unset, or turns
/// blue with `"name: value"` and a clear button when active.
class TrailFilterChip extends StatelessWidget {
  final String name;

  /// Selected key in [options]; null means "all".
  final String? value;

  /// Option key -> display label.
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  const TrailFilterChip({
    super.key,
    required this.name,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = value != null;
    final textColor = isSelected ? Colors.white : ProgressStyle.dark;
    final borderRadius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? ProgressStyle.blue : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(
            color: isSelected ? ProgressStyle.blue : ProgressStyle.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showTrailFilterSheet(
            context,
            title: name,
            value: value,
            options: options,
            onChanged: onChanged,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.only(left: 14, right: isSelected ? 4 : 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      isSelected ? '$name: ${options[value]}' : name,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.strong(13, textColor),
                    ),
                  ),
                  if (isSelected)
                    IconButton(
                      tooltip: 'Remover filtro',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: Colors.white,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => onChanged(null),
                    )
                  else ...[
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: ProgressStyle.muted,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet listing filter [options] plus "Todos" to clear the filter.
Future<void> showTrailFilterSheet(
  BuildContext context, {
  required String title,
  required String? value,
  required Map<String, String> options,
  required ValueChanged<String?> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      void selectOption(String? key) {
        Navigator.of(context).pop();
        onChanged(key);
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: ProgressStyle.title(18)),
              const SizedBox(height: 12),
              _FilterOptionRow(
                text: 'Todos',
                selected: value == null,
                onTap: () => selectOption(null),
              ),
              for (final MapEntry(:key, value: label) in options.entries)
                _FilterOptionRow(
                  text: label,
                  selected: key == value,
                  onTap: () => selectOption(key),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Option row inside the filter sheet; active choice is highlighted in soft blue.
class _FilterOptionRow extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _FilterOptionRow({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? ProgressStyle.softBlue : ProgressStyle.neutral,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: ProgressStyle.strong(
                        14,
                        selected ? ProgressStyle.blue : ProgressStyle.dark,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 22,
                    color: selected ? ProgressStyle.blue : ProgressStyle.border,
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
