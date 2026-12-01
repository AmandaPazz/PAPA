import 'package:flutter/material.dart';

import '../models/lab_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Cores das variáveis de laço, fora das cores dos blocos (laranja, roxo,
/// azul) para não se confundirem com eles.
const _coresDeLaco = [
  Color(0xFF0F8B8D), // verde-água
  Color(0xFFC2185B), // rosa
  Color(0xFFB45309), // âmbar
  Color(0xFF15803D), // verde
  Color(0xFF4338CA), // anil
  Color(0xFF0369A1), // azul-petróleo
];
const _corPorNome = {'i': 0, 'j': 1, 'k': 2, 'p': 3, 'x': 4, 'y': 5, 'z': 2};

/// Cor de uma variável de laço: a mesma no bloco, nos encaixes e na seta.
/// Os nomes padrão (i, j, k, p, x, y) têm cores diferentes entre si.
Color corDaVariavel(String nome) =>
    _coresDeLaco[_corPorNome[nome] ??
        // Outros nomes (ex.: palavra) ficam fora das cores de i, j e k
        3 + nome.codeUnits.fold(0, (a, b) => a + b) % 3];

/// Cor de cada ponteiro do vetor: setas soltas ("seta p") em cinza escuro,
/// as dos laços na cor da variável.
Color corDoPonteiro(String nome) =>
    nome.startsWith('seta ') ? ProgressStyle.dark : corDaVariavel(nome);

/// Conteúdo de um [VectorBlock]: células com índice, toque destaca, toque
/// longo edita; ponteiros como setas com nome que deslizam entre as células.
class LabVectorView extends StatelessWidget {
  final VectorBlock block;
  final VoidCallback onChanged;

  /// Sem botões de edição (visualização da solução).
  final bool readOnly;

  const LabVectorView({
    super.key,
    required this.block,
    required this.onChanged,
    this.readOnly = false,
  });

  static const celula = 44.0;
  static const passo = 49.0;
  static const _alturaSeta = 34.0;

  static double _largura(String nome) => nome.length > 2 ? celula + 30 : celula;

  /// Fonte única das células: 15, ou menor para o valor mais largo caber
  /// (célula menos o respiro e a borda grossa da destacada).
  static double fonteDasCelulas(List<String> valores, TextScaler escala) {
    const util = celula - 6 - 4;
    var maior = 0.0;
    for (final v in valores) {
      final tp = TextPainter(
        text: TextSpan(text: v, style: ProgressStyle.title(15)),
        textDirection: TextDirection.ltr,
        textScaler: escala,
        maxLines: 1,
      )..layout();
      if (tp.width > maior) maior = tp.width;
      tp.dispose();
    }
    return maior > util ? 15 * util / maior : 15;
  }

  Future<void> _editarCelula(BuildContext context, int i) async {
    final novo = await pedirTexto(
      context,
      titulo: 'Valor da posição $i',
      inicial: block.values[i],
    );
    if (novo == null) return;
    block.values[i] = novo.trim();
    onChanged();
  }

  Future<void> _editarTudo(BuildContext context) async {
    final novo = await pedirTexto(
      context,
      titulo: 'Valores do vetor',
      inicial: block.values.join(' '),
      dica: 'Separe com espaços: 3 1 4 1 5',
    );
    if (novo == null) return;
    final valores = novo.trim().split(RegExp(r'[\s,;]+'))
      ..removeWhere((v) => v.isEmpty);
    block.values
      ..clear()
      ..addAll(valores);
    block.highlighted.removeWhere((i) => i >= valores.length);
    for (final nome in block.pointers.keys.toList()) {
      if (valores.isEmpty) {
        block.pointers.remove(nome);
      } else {
        block.pointers[nome] = block.pointers[nome]!.clamp(
          0,
          valores.length - 1,
        );
      }
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final n = block.values.length;
    final duracao = labDuration(context, 260);
    final fonte = fonteDasCelulas(
      block.values,
      MediaQuery.textScalerOf(context),
    );
    // Ponteiros na mesma célula ficam lado a lado, centralizados
    final grupos = <int, List<String>>{};
    for (final MapEntry(:key, :value) in block.pointers.entries) {
      grupos.putIfAbsent(value, () => []).add(key);
    }
    final desvio = {
      for (final g in grupos.values)
        for (final (k, nome) in g.indexed) nome: (k - (g.length - 1) / 2) * 18,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: n == 0 ? 0 : n * passo - (passo - celula),
            height: _alturaSeta + celula + 20,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < n; i++)
                  Positioned(
                    left: i * passo,
                    top: _alturaSeta,
                    child: _Celula(
                      valor: block.values[i],
                      fonte: fonte,
                      indice: i,
                      destacada: block.highlighted.contains(i),
                      duracao: duracao,
                      onTap: readOnly
                          ? null
                          : () {
                              block.toggleHighlight(i);
                              onChanged();
                            },
                      onLongPress: readOnly
                          ? null
                          : () => _editarCelula(context, i),
                    ),
                  ),
                for (final MapEntry(key: nome, value: i)
                    in block.pointers.entries)
                  AnimatedPositioned(
                    key: ValueKey('ponteiro_$nome'),
                    duration: duracao,
                    curve: Curves.easeOutBack,
                    // Nomes longos ("seta esq") ganham uma seta mais larga
                    left:
                        i * passo +
                        desvio[nome]! -
                        (_largura(nome) - celula) / 2,
                    top: 0,
                    width: _largura(nome),
                    child: LabPointerArrow(nome: nome),
                  ),
              ],
            ),
          ),
        ),
        if (!readOnly) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LabIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Adicionar célula',
                onPressed: () {
                  block.addCell();
                  onChanged();
                },
              ),
              LabIconButton(
                icon: Icons.remove_rounded,
                tooltip: 'Remover última célula',
                onPressed: n == 0
                    ? null
                    : () {
                        block.removeLast();
                        onChanged();
                      },
              ),
              LabIconButton(
                icon: Icons.edit_rounded,
                tooltip: 'Editar valores',
                onPressed: () => _editarTudo(context),
              ),
              for (final nome in const ['i', 'j'])
                _ControlePonteiro(
                  nome: nome,
                  ativo: block.pointers.containsKey(nome),
                  onToggle: n == 0
                      ? null
                      : () {
                          block.togglePointer(nome);
                          onChanged();
                        },
                  onMove: (d) {
                    block.movePointer(nome, d);
                    onChanged();
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Toque para destacar; segure para editar.',
            style: ProgressStyle.text(11.5),
          ),
        ],
      ],
    );
  }
}

/// Seta com o nome do ponteiro, apontando para baixo.
class LabPointerArrow extends StatelessWidget {
  final String nome;

  const LabPointerArrow({super.key, required this.nome});

  @override
  Widget build(BuildContext context) {
    final cor = corDoPonteiro(nome);
    return Semantics(
      container: true,
      label: 'Ponteiro $nome',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(nome, style: ProgressStyle.title(12, Colors.white)),
            ),
          ),
          Icon(Icons.arrow_drop_down_rounded, color: cor, size: 16),
        ],
      ),
    );
  }
}

class _Celula extends StatelessWidget {
  final String valor;

  /// Igual em todas as células do vetor.
  final double fonte;
  final int indice;
  final bool destacada;
  final Duration duracao;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _Celula({
    required this.valor,
    required this.fonte,
    required this.indice,
    required this.destacada,
    required this.duracao,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    const lado = LabVectorView.celula;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: destacada,
      label: 'Posição $indice: $valor',
      excludeSemantics: true,
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            onLongPress: onLongPress,
            child: AnimatedContainer(
              duration: duracao,
              curve: Curves.easeOut,
              width: lado,
              height: lado,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: destacada
                    ? TrailStyle.tint(TrailStyle.accent)
                    : ProgressStyle.softBlue,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: destacada ? TrailStyle.accent : ProgressStyle.border,
                  width: destacada ? 2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(valor, style: ProgressStyle.title(fonte)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text('$indice', style: ProgressStyle.text(11)),
        ],
      ),
    );
  }
}

class _ControlePonteiro extends StatelessWidget {
  final String nome;
  final bool ativo;
  final VoidCallback? onToggle;
  final ValueChanged<int> onMove;

  const _ControlePonteiro({
    required this.nome,
    required this.ativo,
    required this.onToggle,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final cor = corDoPonteiro(nome);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LabPillButton(
          label: nome,
          icon: Icons.south_rounded,
          color: cor,
          selected: ativo,
          onPressed: onToggle,
        ),
        if (ativo) ...[
          IconButton(
            tooltip: 'Mover $nome para a esquerda',
            visualDensity: VisualDensity.compact,
            color: cor,
            onPressed: () => onMove(-1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Mover $nome para a direita',
            visualDensity: VisualDensity.compact,
            color: cor,
            onPressed: () => onMove(1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ],
    );
  }
}
