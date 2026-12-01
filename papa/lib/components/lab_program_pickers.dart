import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_challenge.dart';
import '../models/lab_program.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Cor de cada família de bloco: controle, variável e estrutura.
Color corDoBloco(LabStmt s) => switch (s) {
  ForEachStmt() ||
  ForIndexStmt() ||
  ForRangeStmt() ||
  WhileStmt() ||
  IfStmt() => TrailStyle.accent,
  AssignStmt() => ProgressStyle.areaColors['implementation']!,
  _ => ProgressStyle.blue,
};

Future<T?> _folha<T>(
  BuildContext context,
  String titulo,
  Widget Function(BuildContext) corpo,
) => showModalBottomSheet<T>(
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
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: ProgressStyle.title(18)),
          const SizedBox(height: 12),
          corpo(context),
        ],
      ),
    ),
  ),
);

class _Secao extends StatelessWidget {
  final String titulo;
  final List<Widget> itens;

  const _Secao(this.titulo, this.itens);

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: ProgressStyle.strong(12.5, ProgressStyle.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: itens),
        ],
      ),
    );
  }
}

/// Paleta de comandos: devolve o tipo escolhido.
Future<LabBlockType?> escolherBloco(BuildContext context, LabPalette paleta) =>
    _folha(context, 'Adicionar bloco', (context) {
      Widget opcao(LabBlockType t) => LabPillButton(
        label: t.label,
        color: t.isControl
            ? TrailStyle.accent
            : t.index <= LabBlockType.assignMin.index
            ? ProgressStyle.areaColors['implementation']!
            : ProgressStyle.blue,
        onPressed: () => Navigator.pop(context, t),
      );
      final tipos = paleta.blocks;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Secao('Controle', [
            for (final t in tipos)
              if (t.isControl) opcao(t),
          ]),
          _Secao('Variáveis', [
            for (final t in tipos)
              if (!t.isControl && t.index <= LabBlockType.assignMin.index)
                opcao(t),
          ]),
          _Secao('Estruturas', [
            for (final t in tipos)
              if (t.index > LabBlockType.assignMin.index) opcao(t),
          ]),
        ],
      );
    });

/// Escolhe um nome em [opcoes]; com [novaVariavel], dá para criar outro.
Future<String?> escolherNome(
  BuildContext context, {
  required String titulo,
  required List<String> opcoes,
  LabProgramController? novaVariavel,
}) => _folha(
  context,
  titulo,
  (context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in opcoes)
        LabPillButton(label: o, onPressed: () => Navigator.pop(context, o)),
      if (novaVariavel != null)
        LabPillButton(
          label: 'Nova variável',
          icon: Icons.add_rounded,
          color: TrailStyle.accent,
          onPressed: () async {
            final nome = await pedirNovaVariavel(context, novaVariavel);
            if (nome == null || !context.mounted) return;
            Navigator.pop(context, nome);
          },
        ),
    ],
  ),
);

/// Pede o nome de uma variável nova (validado), cria com valor 0 e devolve
/// o nome; nulo se cancelou.
Future<String?> pedirNovaVariavel(
  BuildContext context,
  LabProgramController c,
) async {
  final nome = (await pedirTexto(
    context,
    titulo: 'Nova variável',
    dica: 'Ex.: contador',
    validar: c.invalidName,
  ))?.trim();
  if (nome == null || nome.isEmpty) return null;
  c.addVariable(nome);
  return nome;
}

/// Escolhe um bloco de valor. Trocar uma conta por outra do mesmo tipo
/// mantém o que já estava nos encaixes.
Future<LabExpr?> escolherValor(
  BuildContext context,
  LabProgramController c, {
  LabExpr? atual,
}) => _folha(context, 'Escolher valor', (context) {
  final v = c.challenge.palette.values;
  void usar(LabExpr e) => Navigator.pop(context, _manter(atual, e));
  Widget opcao(String rotulo, LabExpr e) =>
      LabPillButton(label: rotulo, onPressed: () => usar(e));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (v.contains(LabValueType.number))
        _Secao('Número', [
          LabPillButton(
            label: 'Digitar número',
            icon: Icons.dialpad_rounded,
            onPressed: () async {
              final texto = await pedirTexto(
                context,
                titulo: 'Número',
                numero: true,
                inicial: atual is NumExpr ? '${atual.value}' : '',
              );
              final n = int.tryParse(texto?.trim() ?? '');
              if (n != null) usar(NumExpr(n));
            },
          ),
          for (final n in const [0, 1]) opcao('$n', NumExpr(n)),
        ]),
      if (v.contains(LabValueType.variable))
        _Secao('Variáveis', [
          for (final nome in c.variables) opcao(nome, VarExpr(nome)),
        ]),
      _Secao('Estruturas', [
        for (final vec in c.vectors) ...[
          if (v.contains(LabValueType.item))
            opcao('$vec[?]', ItemExpr(vec, null)),
          if (v.contains(LabValueType.vecLen))
            opcao('tamanho de $vec', VecLenExpr(vec)),
        ],
        for (final alvo in c.markTargets) ...[
          if (v.contains(LabValueType.markedCount))
            opcao('marcados em $alvo', MarkedCountExpr(alvo)),
          if (v.contains(LabValueType.isMarked))
            opcao('$alvo[?] marcado', IsMarkedExpr(alvo, null)),
        ],
        if (v.contains(LabValueType.linesCount))
          opcao('linhas', const LinesCountExpr()),
      ]),
      _Secao('Contas', [
        if (v.contains(LabValueType.textLen))
          opcao('tamanho(?)', const TextLenExpr(null)),
        if (v.contains(LabValueType.plus))
          opcao('? + ?', const BinExpr('+', null, null)),
        if (v.contains(LabValueType.minus))
          opcao('? − ?', const BinExpr('−', null, null)),
        if (v.contains(LabValueType.dist))
          opcao('distância(?, ?)', const DistExpr(null, null)),
      ]),
      if (v.contains(LabValueType.compare))
        _Secao('Comparações', [
          for (final op in const ['<', '≤', '>', '≥', '=', '≠'])
            opcao('? $op ?', CmpExpr(op, null, null)),
        ]),
      if (v.contains(LabValueType.logic))
        _Secao('Lógica', [
          for (final op in const ['e', 'ou'])
            opcao('? $op ?', LogicExpr(op, null, null)),
        ]),
    ],
  );
});

/// Mesmo tipo de conta: mantém os dois lados já preenchidos.
LabExpr _manter(LabExpr? antes, LabExpr novo) => switch ((antes, novo)) {
  (BinExpr(:final a, :final b), BinExpr(:final op)) => BinExpr(op, a, b),
  (CmpExpr(:final a, :final b), CmpExpr(:final op)) => CmpExpr(op, a, b),
  (LogicExpr(:final a, :final b), LogicExpr(:final op)) => LogicExpr(op, a, b),
  (ItemExpr(:final index), ItemExpr(:final vector)) => ItemExpr(vector, index),
  _ => novo,
};
