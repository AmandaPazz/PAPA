import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Conteúdo de um [VariablesBlock]: cada variável com nome e valor
/// editáveis, botões − e + e remover. O valor que muda pisca de leve.
class LabVariablesView extends StatelessWidget {
  final VariablesBlock block;
  final VoidCallback onChanged;
  final bool readOnly;

  const LabVariablesView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
  });

  Future<void> _renomear(BuildContext context, LabVariable v) async {
    final novo = await pedirTexto(context, titulo: 'Nome', inicial: v.name);
    if (novo == null || novo.trim().isEmpty) return;
    v.name = novo.trim();
    onChanged();
  }

  Future<void> _editarValor(BuildContext context, LabVariable v) async {
    final novo = await pedirTexto(
      context,
      titulo: 'Valor de ${v.name}',
      inicial: '${v.value}',
      numero: true,
    );
    final numero = int.tryParse(novo?.trim() ?? '');
    if (numero == null) return;
    v.value = numero;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final v in block.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: readOnly ? null : () => _renomear(context, v),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        v.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProgressStyle.strong(14),
                      ),
                    ),
                  ),
                ),
                if (!readOnly)
                  LabIconButton(
                    icon: Icons.remove_rounded,
                    tooltip: 'Diminuir ${v.name}',
                    color: TrailStyle.accent,
                    onPressed: () {
                      v.value--;
                      onChanged();
                    },
                  ),
                _Valor(
                  valor: v.value,
                  onTap: readOnly ? null : () => _editarValor(context, v),
                ),
                if (!readOnly) ...[
                  LabIconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Aumentar ${v.name}',
                    color: TrailStyle.accent,
                    onPressed: () {
                      v.value++;
                      onChanged();
                    },
                  ),
                  IconButton(
                    tooltip: 'Remover ${v.name}',
                    visualDensity: VisualDensity.compact,
                    color: ProgressStyle.muted,
                    onPressed: () {
                      block.entries.remove(v);
                      onChanged();
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ],
            ),
          ),
        if (!readOnly)
          LabPillButton(
            label: 'Variável',
            icon: Icons.add_rounded,
            onPressed: () {
              block.entries.add(LabVariable('x${block.entries.length + 1}', 0));
              onChanged();
            },
          ),
      ],
    );
  }
}

/// Valor da variável; quando muda, cresce e volta.
class _Valor extends StatelessWidget {
  final int valor;
  final VoidCallback? onTap;

  const _Valor({required this.valor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Valor $valor',
      button: onTap != null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 56),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(valor),
            tween: Tween(begin: 1.25, end: 1),
            duration: labDuration(context, 280),
            curve: Curves.easeOutBack,
            builder: (_, escala, filho) =>
                Transform.scale(scale: escala, child: filho),
            child: Text('$valor', style: ProgressStyle.title(17)),
          ),
        ),
      ),
    );
  }
}
