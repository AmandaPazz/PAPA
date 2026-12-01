import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_block.dart';
import '../models/lab_machine.dart';
import 'lab_block_card.dart';
import 'lab_program_pickers.dart';
import 'lab_vector_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Estado da máquina como blocos só para ver: vetores (marcas destacadas e
/// ponteiros), linha do tempo, linhas do texto e as variáveis.
class LabMachineView extends StatelessWidget {
  final LabMachine machine;

  /// Com o programa, o cartão "variáveis" ganha "+ variável" e as variáveis
  /// criadas pelo aluno podem ser renomeadas ou apagadas.
  final LabProgramController? variables;

  const LabMachineView({super.key, required this.machine, this.variables});

  /// Renomear ou apagar a variável criada [nome].
  static Future<void> _editar(
    BuildContext context,
    LabProgramController c,
    String nome,
  ) async {
    final emUso = c.inUse(nome);
    final acao = await escolherNome(
      context,
      titulo: emUso ? '$nome (em uso nos blocos)' : nome,
      opcoes: ['Renomear', if (!emUso) 'Apagar'],
    );
    if (!context.mounted) return;
    if (acao == 'Apagar') return c.removeVariable(nome);
    if (acao != 'Renomear') return;
    final novo = (await pedirTexto(
      context,
      titulo: 'Renomear variável',
      inicial: nome,
      validar: (t) => c.invalidName(t, renaming: nome),
    ))?.trim();
    if (novo != null && novo.isNotEmpty) c.renameVariable(nome, novo);
  }

  /// Blocos que mostram o estado atual (ids fixos: as mudanças animam).
  static List<LabBlock> blocosDe(LabMachine m) => [
    for (final MapEntry(key: nome, value: valores) in m.vectors.entries)
      VectorBlock(
        id: 'vetor_$nome',
        title: nome,
        values: [for (final v in valores) '$v'],
        highlighted: {...?m.marks[nome]},
        pointers: {
          for (final MapEntry(key: p, value: (vetor, i)) in m.pointers.entries)
            if (vetor == nome) p: i,
        },
      ),
    for (final MapEntry(key: alvo, value: tamanho) in m.markSizes.entries)
      if (!m.vectors.containsKey(alvo))
        GridBlock(
          id: 'marcas_$alvo',
          title: alvo == 'horas' ? 'horas (linha do tempo)' : alvo,
          cells: [
            [
              for (var c = 0; c < tamanho; c++)
                alvo == 'horas' ? '${c}h' : '$c',
            ],
            List.filled(tamanho, ''),
          ],
          painted: {
            for (final c in m.marks[alvo] ?? const <int>{}) tamanho + c,
          },
        ),
    if (m.hasLines)
      TableBlock(
        id: 'linhas',
        title: 'linhas',
        headers: ['Linha', 'Texto', 'Letras'],
        rows: [
          for (final (i, l) in m.lines.indexed)
            ['${i + 1}', l.join(' '), '${l.fold(0, (s, p) => s + p.length)}'],
        ],
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final variaveis = machine.visibleVars;
    final c = variables;
    final criadas = c?.created.toSet() ?? const <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in blocosDe(machine))
          Padding(
            key: ValueKey(b.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: LabCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.title, style: ProgressStyle.title(14)),
                  const SizedBox(height: 6),
                  conteudoDoBloco(b, () {}, readOnly: true),
                ],
              ),
            ),
          ),
        if (variaveis.isNotEmpty || c != null)
          LabCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('variáveis', style: ProgressStyle.title(14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final MapEntry(:key, :value) in variaveis.entries)
                      _Variavel(
                        nome: key,
                        valor: '$value',
                        cor: machine.loopVars.contains(key)
                            ? corDaVariavel(key)
                            : null,
                        onTap: c != null && criadas.contains(key)
                            ? () => _editar(context, c, key)
                            : null,
                      ),
                    if (c != null && !c.readOnly)
                      LabPillButton(
                        label: 'variável',
                        icon: Icons.add_rounded,
                        color: TrailStyle.accent,
                        onPressed: () => pedirNovaVariavel(context, c),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "nome = valor"; o valor salta quando muda. Variáveis de laço vêm na
/// cor delas ([cor]).
class _Variavel extends StatelessWidget {
  final String nome;
  final String valor;
  final Color? cor;

  /// Variável criada pelo aluno: toque para renomear ou apagar.
  final VoidCallback? onTap;

  const _Variavel({
    required this.nome,
    required this.valor,
    this.cor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cor = this.cor ?? ProgressStyle.areaColors['implementation']!;
    return Semantics(
      container: true,
      button: onTap != null,
      onTap: onTap,
      label: '$nome vale $valor',
      hint: onTap == null ? null : 'Renomear ou apagar',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          decoration: BoxDecoration(
            color: TrailStyle.tint(cor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$nome =',
                style: ProgressStyle.strong(13, TrailStyle.ink(cor)),
              ),
              const SizedBox(width: 4),
              TweenAnimationBuilder<double>(
                key: ValueKey(valor),
                tween: Tween(begin: 1.3, end: 1),
                duration: labDuration(context, 260),
                curve: Curves.easeOutBack,
                builder: (_, escala, filho) =>
                    Transform.scale(scale: escala, child: filho),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(valor, style: ProgressStyle.title(14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
