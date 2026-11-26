import 'package:flutter/material.dart';

import 'progress_style.dart';

/// Filtro em pílula: sem valor mostra o [name] e uma seta; com valor fica azul,
/// mostra "nome: valor" e um "x" para limpar. Tocar abre as opções numa folha
/// que sobe de baixo.
class TrailFilterChip extends StatelessWidget {
  final String name;

  /// Chave escolhida em [options]; nula = todos.
  final String? value;

  /// Chave → texto mostrado.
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
    final escolhido = value != null;
    final texto = escolhido ? Colors.white : ProgressStyle.dark;
    final raio = BorderRadius.circular(20);
    return Semantics(
      button: true,
      selected: escolhido,
      child: Material(
        color: escolhido ? ProgressStyle.blue : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: raio,
          side: BorderSide(
            color: escolhido ? ProgressStyle.blue : ProgressStyle.border,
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
              padding: EdgeInsets.only(left: 14, right: escolhido ? 4 : 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      escolhido ? '$name: ${options[value]}' : name,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.strong(13, texto),
                    ),
                  ),
                  if (escolhido)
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

/// Folha com as opções do filtro [title], mais "Todos" para limpar. Escolher
/// chama [onChanged] e fecha a folha.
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      void escolher(String? chave) {
        Navigator.of(context).pop();
        onChanged(chave);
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
              _Opcao(
                text: 'Todos',
                selected: value == null,
                onTap: () => escolher(null),
              ),
              for (final MapEntry(:key, value: rotulo) in options.entries)
                _Opcao(
                  text: rotulo,
                  selected: key == value,
                  onTap: () => escolher(key),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Linha da folha de filtros; a escolhida fica azul clara com um visto.
class _Opcao extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _Opcao({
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
