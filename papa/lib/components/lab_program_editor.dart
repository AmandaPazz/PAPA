import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_program.dart';
import 'lab_program_pickers.dart';
import 'lab_vector_block.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Editor do programa em blocos: cada controle tem seu corpo, que dá para
/// reordenar arrastando; os encaixes de valor abrem a escolha de blocos.
class LabProgramEditor extends StatelessWidget {
  final LabProgramController controller;

  /// Bloco rodando agora (destacado em azul).
  final String? running;

  /// Bloco onde deu erro (destacado em vermelho).
  final String? error;

  const LabProgramEditor({
    super.key,
    required this.controller,
    this.running,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _Corpo(
        lista: controller.program,
        c: controller,
        running: running,
        error: error,
        vazio: 'Toque em "+ bloco" para começar seu algoritmo.',
      ),
    );
  }
}

class _Corpo extends StatelessWidget {
  final List<LabStmt> lista;
  final LabProgramController c;
  final String? running;
  final String? error;
  final String? vazio;

  const _Corpo({
    required this.lista,
    required this.c,
    required this.running,
    required this.error,
    this.vazio,
  });

  Future<void> _adicionar(BuildContext context) async {
    final tipo = await escolherBloco(context, c.challenge.palette);
    if (tipo != null) c.add(lista, c.create(tipo));
  }

  @override
  Widget build(BuildContext context) {
    final editavel = !c.readOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lista.isEmpty && vazio != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(vazio!, style: ProgressStyle.text(13)),
          ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: lista.length,
          onReorderItem: (de, para) => c.reorder(lista, de, para),
          proxyDecorator: (filho, _, _) =>
              Material(color: Colors.transparent, child: filho),
          itemBuilder: (context, i) => _Bloco(
            key: ValueKey(lista[i].id),
            s: lista[i],
            indice: i,
            c: c,
            running: running,
            error: error,
          ),
        ),
        if (editavel)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: LabPillButton(
                label: 'bloco',
                icon: Icons.add_rounded,
                onPressed: () => _adicionar(context),
              ),
            ),
          ),
      ],
    );
  }
}

/// Um comando: cabeçalho com os encaixes e, nos controles, os corpos.
class _Bloco extends StatelessWidget {
  final LabStmt s;
  final int indice;
  final LabProgramController c;
  final String? running;
  final String? error;

  const _Bloco({
    super.key,
    required this.s,
    required this.indice,
    required this.c,
    required this.running,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    final cor = corDoBloco(s);
    final rodando = s.id == running;
    final comErro = s.id == error;
    final borda = comErro
        ? ProgressStyle.red
        : rodando
        ? ProgressStyle.blue
        : cor.withValues(alpha: 0.35);
    Widget corpo(List<LabStmt> l) => Container(
      margin: const EdgeInsets.only(left: 6, top: 6),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: cor, width: 3)),
      ),
      child: _Corpo(lista: l, c: c, running: running, error: error),
    );
    return Semantics(
      container: true,
      label:
          'Bloco ${_Cabecalho.texto(s)}'
          '${rodando ? ', rodando' : ''}${comErro ? ', com erro' : ''}',
      child: AnimatedContainer(
        duration: labDuration(context, 200),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
        decoration: BoxDecoration(
          color: rodando
              ? ProgressStyle.softBlue
              : comErro
              ? TrailStyle.tint(ProgressStyle.red)
              : TrailStyle.tint(cor),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borda, width: rodando || comErro ? 2.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _Cabecalho(s: s, c: c, cor: cor),
                ),
                if (!c.readOnly) ...[
                  IconButton(
                    tooltip: 'Apagar bloco',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: ProgressStyle.muted,
                    onPressed: () => c.remove(s.id),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  ReorderableDragStartListener(
                    index: indice,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: ProgressStyle.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (s case IfStmt(:final then, :final otherwise)) ...[
              corpo(then),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('senão', style: ProgressStyle.title(13, cor)),
              ),
              corpo(otherwise),
            ] else
              for (final b in s.bodies) corpo(b),
          ],
        ),
      ),
    );
  }
}

/// Texto e encaixes do comando, numa linha que quebra se precisar.
class _Cabecalho extends StatelessWidget {
  final LabStmt s;
  final LabProgramController c;
  final Color cor;

  const _Cabecalho({required this.s, required this.c, required this.cor});

  /// O comando em texto corrido (leitor de tela e legenda do passo).
  static String texto(LabStmt s) => switch (s) {
    ForEachStmt(:final varName, :final vector) =>
      'Para cada elemento $varName em $vector',
    ForIndexStmt(:final varName, :final vector) =>
      'Para cada posição $varName em $vector',
    ForRangeStmt(:final varName, :final from, :final to) =>
      'Para $varName de ${from?.label ?? '?'} até ${to?.label ?? '?'}',
    WhileStmt(:final cond) => 'Repetir enquanto ${cond?.label ?? '?'}',
    IfStmt(:final cond) => 'Se ${cond?.label ?? '?'}',
    AssignStmt(:final kind, :final varName, :final expr) =>
      '${kind.label} $varName: ${expr?.label ?? '?'}',
    VecAddStmt(:final vector, :final index, :final expr) =>
      'somar ${expr?.label ?? '?'} em $vector[${index?.label ?? '?'}]',
    MarkStmt(:final target, :final index) =>
      'marcar $target[${index?.label ?? '?'}]',
    ClearMarksStmt(:final target) => 'desmarcar tudo em $target',
    AppendWordStmt(:final expr) =>
      'adicionar ${expr?.label ?? '?'} na linha atual',
    NewLineStmt() => 'começar nova linha',
    PointerStmt(:final pointer, :final vector, :final index) =>
      'mover seta $pointer em $vector para ${index?.label ?? '?'}',
  };

  @override
  Widget build(BuildContext context) {
    // O texto solto já está no rótulo do bloco: não é lido duas vezes
    Widget t(String texto) => ExcludeSemantics(
      child: Text(texto, style: ProgressStyle.strong(13.5, ProgressStyle.dark)),
    );
    Widget forte(String texto) => ExcludeSemantics(
      child: Text(texto, style: ProgressStyle.title(13.5, cor)),
    );
    Widget nome(
      String valor,
      List<String> opcoes,
      void Function(String) mudar, {
      bool variavel = false,
    }) => _NomeSlot(
      valor: valor,
      c: c,
      opcoes: opcoes,
      variavel: variavel,
      onChanged: (v) {
        mudar(v);
        c.changed();
      },
    );
    Widget valor(LabExpr? e, void Function(LabExpr) mudar) => LabExprSlot(
      expr: e,
      c: c,
      onChanged: (v) {
        mudar(v);
        c.changed();
      },
    );
    final partes = switch (s) {
      ForEachStmt b => [
        forte('Para cada elemento'),
        nome(b.varName, c.variables, (v) => b.varName = v, variavel: true),
        t('em'),
        nome(b.vector, c.vectors, (v) => b.vector = v),
      ],
      ForIndexStmt b => [
        forte('Para cada posição'),
        nome(b.varName, c.variables, (v) => b.varName = v, variavel: true),
        t('em'),
        nome(b.vector, c.vectors, (v) => b.vector = v),
      ],
      ForRangeStmt b => [
        forte('Para'),
        nome(b.varName, c.variables, (v) => b.varName = v, variavel: true),
        t('de'),
        valor(b.from, (v) => b.from = v),
        t('até'),
        valor(b.to, (v) => b.to = v),
      ],
      WhileStmt b => [
        forte('Repetir enquanto'),
        valor(b.cond, (v) => b.cond = v),
      ],
      IfStmt b => [forte('Se'), valor(b.cond, (v) => b.cond = v)],
      AssignStmt b => [
        forte(b.kind.label),
        nome(b.varName, c.variables, (v) => b.varName = v, variavel: true),
        t(':'),
        valor(b.expr, (v) => b.expr = v),
      ],
      VecAddStmt b => [
        forte('somar'),
        valor(b.expr, (v) => b.expr = v),
        t('em'),
        nome(b.vector, c.vectors, (v) => b.vector = v),
        t('['),
        valor(b.index, (v) => b.index = v),
        t(']'),
      ],
      MarkStmt b => [
        forte('marcar'),
        nome(b.target, c.markTargets, (v) => b.target = v),
        t('['),
        valor(b.index, (v) => b.index = v),
        t(']'),
      ],
      ClearMarksStmt b => [
        forte('desmarcar tudo em'),
        nome(b.target, c.markTargets, (v) => b.target = v),
      ],
      AppendWordStmt b => [
        forte('adicionar'),
        valor(b.expr, (v) => b.expr = v),
        t('na linha atual'),
      ],
      NewLineStmt() => [forte('começar nova linha')],
      PointerStmt b => [
        forte('mover seta'),
        nome(b.pointer, const ['p', 'q', 'esq', 'dir'], (v) => b.pointer = v),
        t('em'),
        nome(b.vector, c.vectors, (v) => b.vector = v),
        t('para'),
        valor(b.index, (v) => b.index = v),
      ],
    };
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: partes,
    );
  }
}

/// Encaixe de nome (variável, vetor ou alvo).
class _NomeSlot extends StatelessWidget {
  final String valor;
  final LabProgramController c;
  final List<String> opcoes;
  final bool variavel;
  final ValueChanged<String> onChanged;

  const _NomeSlot({
    required this.valor,
    required this.c,
    required this.opcoes,
    required this.variavel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _Pilula(
      texto: valor,
      semantica: 'Trocar $valor',
      cor: variavel && c.loopVariables.contains(valor)
          ? corDaVariavel(valor)
          : null,
      onTap: c.readOnly
          ? null
          : () async {
              final novo = await escolherNome(
                context,
                titulo: variavel ? 'Escolher variável' : 'Escolher',
                opcoes: opcoes,
                novaVariavel: variavel ? c : null,
              );
              if (novo != null) onChanged(novo);
            },
    );
  }
}

/// Encaixe de valor: vazio ("?"), um bloco simples ou uma conta com os
/// próprios encaixes.
class LabExprSlot extends StatelessWidget {
  final LabExpr? expr;
  final LabProgramController c;
  final ValueChanged<LabExpr> onChanged;

  const LabExprSlot({
    super.key,
    required this.expr,
    required this.c,
    required this.onChanged,
  });

  Future<void> _trocar(BuildContext context) async {
    final novo = await escolherValor(context, c, atual: expr);
    if (novo != null) onChanged(novo);
  }

  Widget _filho(LabExpr? e, LabExpr Function(LabExpr) montar) =>
      LabExprSlot(expr: e, c: c, onChanged: (v) => onChanged(montar(v)));

  @override
  Widget build(BuildContext context) {
    final trocar = c.readOnly ? null : () => _trocar(context);
    final e = expr;
    Widget operador(String texto) =>
        _Pilula(texto: texto, onTap: trocar, operador: true);
    final partes = switch (e) {
      null => null,
      BinExpr(:final op, :final a, :final b) => [
        _filho(a, (v) => BinExpr(op, v, b)),
        operador(op),
        _filho(b, (v) => BinExpr(op, a, v)),
      ],
      CmpExpr(:final op, :final a, :final b) => [
        _filho(a, (v) => CmpExpr(op, v, b)),
        operador(op),
        _filho(b, (v) => CmpExpr(op, a, v)),
      ],
      LogicExpr(:final op, :final a, :final b) => [
        _filho(a, (v) => LogicExpr(op, v, b)),
        operador(op),
        _filho(b, (v) => LogicExpr(op, a, v)),
      ],
      DistExpr(:final a, :final b) => [
        operador('distância('),
        _filho(a, (v) => DistExpr(v, b)),
        _filho(b, (v) => DistExpr(a, v)),
        operador(')'),
      ],
      TextLenExpr(:final of) => [
        operador('tamanho('),
        _filho(of, TextLenExpr.new),
        operador(')'),
      ],
      ItemExpr(:final vector, :final index) => [
        operador('$vector['),
        _filho(index, (v) => ItemExpr(vector, v)),
        operador(']'),
      ],
      IsMarkedExpr(:final target, :final index) => [
        operador('$target['),
        _filho(index, (v) => IsMarkedExpr(target, v)),
        operador('] marcado'),
      ],
      NumExpr() ||
      VarExpr() ||
      VecLenExpr() ||
      MarkedCountExpr() ||
      LinesCountExpr() => null,
    };
    if (partes == null) {
      return _Pilula(
        texto: e?.label ?? '?',
        vazio: e == null,
        cor: e is VarExpr && c.loopVariables.contains(e.name)
            ? corDaVariavel(e.name)
            : null,
        semantica: e == null ? 'Encaixe vazio' : 'Trocar ${e.label}',
        onTap: trocar,
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ProgressStyle.border),
      ),
      child: Wrap(
        spacing: 3,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: partes,
      ),
    );
  }
}

/// Pílula branca tocável dos encaixes.
class _Pilula extends StatelessWidget {
  final String texto;
  final VoidCallback? onTap;
  final bool vazio;
  final bool operador;
  final String? semantica;

  /// Cor da variável de laço que a pílula mostra (nula nas outras).
  final Color? cor;

  const _Pilula({
    required this.texto,
    required this.onTap,
    this.vazio = false,
    this.operador = false,
    this.semantica,
    this.cor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: semantica ?? texto,
      excludeSemantics: true,
      child: Material(
        color: operador
            ? Colors.transparent
            : vazio
            ? TrailStyle.tint(TrailStyle.accent)
            : cor != null
            ? TrailStyle.tint(cor!)
            : Colors.white,
        shape: StadiumBorder(
          side: operador
              ? BorderSide.none
              : BorderSide(
                  color: vazio
                      ? TrailStyle.accent
                      : cor ?? ProgressStyle.border,
                  width: cor != null ? 1.5 : 1,
                ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: operador ? 2 : 9,
              vertical: 5,
            ),
            child: Text(
              texto,
              style: ProgressStyle.strong(
                13,
                vazio
                    ? TrailStyle.ink(TrailStyle.accent)
                    : cor != null
                    ? TrailStyle.ink(cor!)
                    : ProgressStyle.dark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O comando em texto corrido.
String textoDoBloco(LabStmt s) => _Cabecalho.texto(s);
