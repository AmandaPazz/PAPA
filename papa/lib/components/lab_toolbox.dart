import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import '../services/lab_service.dart';
import 'lab_block_card.dart';
import 'progress_style.dart';

/// Barra de baixo com as ferramentas: tocar adiciona um bloco do tipo.
class LabToolbox extends StatelessWidget {
  final ValueChanged<LabBlockKind> onAdd;

  const LabToolbox({super.key, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Row(
            children: [
              for (final kind in LabBlockKind.values)
                Expanded(
                  child: _Ferramenta(kind: kind, onTap: () => onAdd(kind)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ferramenta extends StatelessWidget {
  final LabBlockKind kind;
  final VoidCallback onTap;

  const _Ferramenta({required this.kind, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icone, cor) = visualDaFerramenta(kind);
    return Semantics(
      container: true,
      button: true,
      label: 'Adicionar ${kind.label}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icone, color: cor, size: 22),
              ),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(kind.label, style: ProgressStyle.strong(11.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Folha com o enunciado completo do problema.
Future<void> mostrarProblema(BuildContext context, LabProblem problema) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${problema.id}. ${problema.title}',
              style: ProgressStyle.title(19),
            ),
            const SizedBox(height: 12),
            Text(
              problema.summary.isEmpty
                  ? 'Enunciado indisponível no momento.'
                  : problema.summary,
              style: ProgressStyle.text(
                14.5,
                ProgressStyle.body,
              ).copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    ),
  );
}
