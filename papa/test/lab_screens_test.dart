import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/lab_complexity_chart.dart';
import 'package:papa/components/lab_entry.dart';
import 'package:papa/components/lab_finish_card.dart';
import 'package:papa/components/lab_program_editor.dart';
import 'package:papa/components/lab_vector_block.dart';
import 'package:papa/components/lab_widgets.dart';
import 'package:papa/components/trail_style.dart';
import 'package:papa/models/lab_block.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenge_fireworks.dart';
import 'package:papa/screens/lab_home_screen.dart';
import 'package:papa/screens/lab_screen.dart';
import 'package:papa/models/lab_challenge_lifeguards.dart';
import 'package:papa/models/lab_challenge_words.dart';
import 'package:papa/models/lab_challenges.dart';
import 'package:papa/models/lab_program.dart';
import 'package:papa/screens/lab_steps_screen.dart';
import 'package:papa/services/lab_service.dart';
import 'package:papa/services/lab_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const problema = LabProblem(
  id: 2,
  title: 'Misturando Leite',
  summary: 'Três baldes. Exemplo: 10 3 ...',
  logic: '1. Leia os baldes.\n2. Despeje 100 vezes.\n3. Mostre o resultado.',
);

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> abrir(
    WidgetTester tester,
    Widget tela, {
    bool semAnimacao = false,
    Size tamanho = const Size(360, 800),
    double texto = 1,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: semAnimacao),
          child: child!,
        ),
        home: tela,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> responder(WidgetTester tester, String texto) async {
    await tester.enterText(find.byType(TextField).last, texto);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
  }

  /// Rola a lista vertical da página até [alvo] ficar inteiro na tela.
  Future<void> rolarAte(WidgetTester tester, Finder alvo) async {
    await tester.scrollUntilVisible(
      alvo,
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
  }

  Future<List<LabBlock>> salvos() async =>
      (await const LabStorage().loadWorkspace(problema.id)) ?? [];

  group('laboratório livre', () {
    Widget lab() => const LabScreen(problemId: 2, problem: problema);

    testWidgets('começa vazio e mostra o problema', (tester) async {
      await abrir(tester, lab());
      expect(find.text('2. Misturando Leite'), findsOneWidget);
      expect(find.text('Sua área está vazia'), findsOneWidget);
      await tester.tap(find.text('Ver problema'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Três baldes'), findsOneWidget);
    });

    testWidgets('vetor: destacar, editar e mover ponteiro', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Vetor'));
      await tester.pumpAndSettle();
      expect(find.text('Vetor 1'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is LabPointerArrow && w.nome == 'i',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Posição 1: 0'));
      await tester.pumpAndSettle();
      await tester.longPress(find.bySemanticsLabel('Posição 2: 0'));
      await tester.pumpAndSettle();
      await responder(tester, '7');
      await tester.tap(find.byTooltip('Mover i para a direita'));
      await tester.pumpAndSettle();

      final v = (await salvos()).single as VectorBlock;
      expect(v.values[2], '7');
      expect(v.highlighted, {1});
      expect(v.pointers['i'], 1);

      await tester.tap(find.byTooltip('Editar valores'));
      await tester.pumpAndSettle();
      await responder(tester, '3 1 4');
      expect(((await salvos()).single as VectorBlock).values, ['3', '1', '4']);
    });

    testWidgets('vetor: a mesma fonte em todas as células', (tester) async {
      double? fonte(String v) =>
          tester.widget<Text>(find.text(v)).style?.fontSize;
      await abrir(
        tester,
        Scaffold(
          body: LabVectorView(
            block: VectorBlock(
              id: 'v',
              title: 'v',
              values: ['7', 'paralelepípedo', 'casa'],
            ),
            onChanged: () {},
          ),
        ),
      );
      expect(fonte('paralelepípedo'), lessThan(15));
      expect(fonte('7'), fonte('paralelepípedo'));
      expect(fonte('casa'), fonte('paralelepípedo'));
    });

    testWidgets('tabela: editar cabeçalho e célula, mais linhas', (
      tester,
    ) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Tabela'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cabeçalho da coluna 1: A'));
      await tester.pumpAndSettle();
      await responder(tester, 'Linha');
      await tester.tap(find.bySemanticsLabel('Linha, linha 1: '));
      await tester.pumpAndSettle();
      await responder(tester, 'abc');
      await tester.tap(
        find.widgetWithIcon(LabPillButton, Icons.add_rounded).first,
      );
      await tester.pumpAndSettle();
      final t = (await salvos()).single as TableBlock;
      expect(t.headers.first, 'Linha');
      expect(t.rows.first.first, 'abc');
      expect(t.rows, hasLength(4));
    });

    testWidgets('grade: pintar e editar', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Grade'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Linha 2, coluna 3: '));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Linha 1, coluna 1: '));
      await tester.pumpAndSettle();
      await responder(tester, '5');
      await tester.tap(find.byTooltip('Adicionar coluna'));
      await tester.pumpAndSettle();
      final g = (await salvos()).single as GridBlock;
      expect(g.isPainted(1, 2), isTrue);
      expect(g.cells[0][0], '5');
      expect(g.columnCount, 5);
    });

    testWidgets('variáveis: + e −, editar e nova', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Variáveis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Aumentar contador'));
      await tester.tap(find.byTooltip('Aumentar contador'));
      await tester.tap(find.byTooltip('Diminuir contador'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Valor 1'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Valor 1'));
      await tester.pumpAndSettle();
      await responder(tester, '42');
      await tester.tap(find.text('Variável'));
      await tester.pumpAndSettle();
      final v = (await salvos()).single as VariablesBlock;
      expect(v.entries.first.value, 42);
      expect(v.entries.map((e) => e.name), ['contador', 'x2']);
    });

    testWidgets('anotação salva o texto', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Anotação'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'testar com 3 baldes');
      await tester.pump();
      expect(
        ((await salvos()).single as NoteBlock).text,
        'testar com 3 baldes',
      );
    });

    testWidgets('recolher, remover e limpar', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Vetor'));
      await tester.tap(find.bySemanticsLabel('Adicionar Anotação'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Recolher').first);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Ponteiro i'), findsNothing);
      expect((await salvos()).first.collapsed, isTrue);

      await tester.tap(find.byTooltip('Remover bloco').last);
      await tester.pumpAndSettle();
      expect(find.text('Anotação 1'), findsNothing);
      expect(await salvos(), hasLength(1));

      await tester.tap(find.byTooltip('Limpar a área'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Limpar'));
      await tester.pumpAndSettle();
      expect(find.text('Sua área está vazia'), findsOneWidget);
      expect(await salvos(), isEmpty);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('volta com os blocos salvos', (tester) async {
      await abrir(tester, lab());
      await tester.tap(find.bySemanticsLabel('Adicionar Grade'));
      await tester.pumpAndSettle();
      await abrir(tester, const SizedBox());
      await abrir(tester, lab());
      expect(find.text('Grade 1'), findsOneWidget);
    });

    testWidgets('sem estouro com texto grande e animações reduzidas', (
      tester,
    ) async {
      await abrir(tester, lab(), semAnimacao: true, texto: 2);
      for (final k in LabBlockKind.values) {
        await tester.tap(find.bySemanticsLabel('Adicionar ${k.label}'));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('monte os passos', () {
    Widget passos() =>
        LabStepsScreen(problem: problema, random: math.Random(1));

    List<String> naTela(WidgetTester tester) =>
        [
          for (final s in [
            'Leia os baldes.',
            'Despeje 100 vezes.',
            'Mostre o resultado.',
          ])
            s,
        ]..sort(
          (a, b) => tester
              .getTopLeft(find.text(a))
              .dy
              .compareTo(tester.getTopLeft(find.text(b)).dy),
        );

    testWidgets('começa embaralhado; trocar por toque e verificar', (
      tester,
    ) async {
      await abrir(tester, passos());
      final inicio = naTela(tester);
      expect(
        inicio,
        isNot(['Leia os baldes.', 'Despeje 100 vezes.', 'Mostre o resultado.']),
      );

      // Põe em ordem trocando por toques
      for (var i = 0; i < 3; i++) {
        final atual = naTela(tester);
        final certo = [
          'Leia os baldes.',
          'Despeje 100 vezes.',
          'Mostre o resultado.',
        ][i];
        if (atual[i] == certo) continue;
        await tester.tap(find.text(atual[i]));
        await tester.pump();
        await tester.tap(find.text(certo));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Verificar'));
      await tester.pumpAndSettle();
      expect(find.byType(LabFinishCard), findsOneWidget);
      expect(find.text('Passos em ordem!'), findsOneWidget);
      final melhor = await const LabStorage().loadStepsBest(2);
      expect((melhor!.checks, melhor.hints), (1, 0));
    });

    testWidgets('verificar errado balança; dica coloca um passo', (
      tester,
    ) async {
      await abrir(tester, passos());
      await tester.tap(find.text('Verificar'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpAndSettle();
      expect(find.text('Verificações: 1'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        if (find.byType(LabFinishCard).evaluate().isNotEmpty) break;
        await tester.tap(find.text('Dica'));
        await tester.pumpAndSettle();
      }
      expect(find.byType(LabFinishCard), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Posição 1: Leia os baldes\., certo')),
        findsOneWidget,
      );
    });
  });

  group('início do laboratório', () {
    Future<List<LabProblem>> todos() async => [
      for (var id = 1; id <= 18; id++)
        LabProblem(id: id, title: 'Problema $id'),
    ];

    testWidgets('desafios primeiro, com etiqueta e situação', (tester) async {
      await const LabStorage().saveChallenge(
        17,
        const LabChallengeStats(solved: true, attempts: 1),
      );
      await const LabStorage().saveChallenge(
        18,
        const LabChallengeStats(attempts: 2),
      );
      await abrir(tester, LabHomeScreen(loadProblems: todos));
      expect(find.text('Desafio na Oficina'), findsNWidgets(3));
      expect(find.text('Novo'), findsOneWidget);
      expect(find.text('Resolvido'), findsOneWidget);
      expect(find.text('Em andamento'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      expect(
        find.text(
          'Funcionalidade em teste: seu progresso aqui fica salvo só neste '
          'aparelho.',
        ),
        findsOneWidget,
      );
      final y15 = tester.getTopLeft(find.text('15. Problema 15')).dy;
      final y1 = tester.getTopLeft(find.text('1. Problema 1')).dy;
      expect(y15, lessThan(y1));
    });

    testWidgets('voltar de um desafio atualiza a situação sem erro', (
      tester,
    ) async {
      await abrir(tester, LabHomeScreen(loadProblems: todos));
      expect(find.text('Novo'), findsNWidgets(3));
      await tester.tap(find.text('17. Problema 17'));
      await tester.pumpAndSettle();
      await const LabStorage().saveChallenge(
        17,
        const LabChallengeStats(solved: true, attempts: 1),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      // Antes, o setState recebia um Future e dava erro aqui
      expect(tester.takeException(), isNull);
      expect(find.text('Resolvido'), findsOneWidget);
    });

    testWidgets('erro ao carregar: tentar de novo recarrega a lista', (
      tester,
    ) async {
      var falhar = true;
      await abrir(
        tester,
        LabHomeScreen(
          loadProblems: () async {
            if (falhar) throw Exception('sem internet');
            return todos();
          },
        ),
      );
      falhar = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1. Problema 1'), findsOneWidget);
    });
  });

  group('aba Problemas', () {
    testWidgets('frasco só nos problemas com desafio', (tester) async {
      await abrir(
        tester,
        Scaffold(
          body: Column(
            children: [
              for (final id in [14, 15])
                LabProblemBadge(
                  problem: {'id': id},
                  child: SizedBox(height: 80, child: Text('cartão $id')),
                ),
            ],
          ),
        ),
      );
      expect(find.byTooltip('Abrir na Oficina'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byTooltip('Abrir na Oficina'),
          matching: find.byType(LabProblemBadge),
        ),
        findsOneWidget,
      );
    });

    testWidgets('cartão da Oficina abre o início', (tester) async {
      await abrir(tester, const Scaffold(body: LabEntryCard()));
      expect(find.text('3 desafios'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });
  });

  group('desafios: montador de algoritmos', () {
    LabProblem problemaDo(int id) => LabProblem(
      id: id,
      title: switch (id) {
        15 => 'Processador de Palavras',
        17 => 'Salva-Vidas',
        _ => 'Fogos de São João',
      },
      summary: 'Enunciado $id. Exemplo: ...',
      logic: '1. Primeiro passo.\n2. Segundo passo.\n3. Terceiro passo.',
    );

    Future<LabVerdict> juiz(LabChallenge d, List<LabStmt> p) async =>
        julgar(d, p);

    Widget desafio(int id) =>
        LabScreen(problemId: id, problem: problemaDo(id), judge: juiz);

    Future<void> comPrograma(int id, List<LabStmt> p) =>
        const LabStorage().saveProgram(id, p);

    Future<void> analisar(WidgetTester tester) async {
      await rolarAte(tester, find.text('Analisar meu algoritmo'));
      await tester.tap(find.text('Analisar meu algoritmo'));
      await tester.pumpAndSettle();
    }

    for (final (id, estruturas) in [
      (15, ['palavras', 'linhas']),
      (17, ['inicio', 'horas (linha do tempo)']),
      (18, ['pos']),
    ]) {
      testWidgets('$id abre com objetivo, estruturas e algoritmo vazio', (
        tester,
      ) async {
        await abrir(tester, desafio(id));
        expect(find.text('Desafio na Oficina'), findsOneWidget);
        expect(find.textContaining('Monte um algoritmo'), findsOneWidget);
        for (final e in estruturas) {
          await rolarAte(tester, find.text(e));
        }
        await rolarAte(tester, find.text('Seu algoritmo'));
        expect(
          find.textContaining('para começar seu algoritmo'),
          findsOneWidget,
        );
        expect(find.textContaining('USACO'), findsNothing);
      });
    }

    testWidgets('+ variável: valida, começa em 0, renomeia e apaga', (
      tester,
    ) async {
      await abrir(tester, desafio(17));
      final botao = find.text('variável');
      await rolarAte(tester, botao);
      await tester.tap(botao);
      await tester.pumpAndSettle();
      await responder(tester, '1x');
      expect(find.textContaining('sem começar com número'), findsOneWidget);
      await responder(tester, 'total');
      expect(find.text('Já existe algo com esse nome.'), findsOneWidget);
      await responder(tester, 'contador');
      expect(find.bySemanticsLabel('contador vale 0'), findsOneWidget);
      expect(await const LabStorage().loadVariables(17), ['contador']);

      final chip = find.bySemanticsLabel('contador vale 0');
      await rolarAte(tester, chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Renomear'));
      await tester.pumpAndSettle();
      await responder(tester, 'soma');
      expect(find.bySemanticsLabel('soma vale 0'), findsOneWidget);
      expect(await const LabStorage().loadVariables(17), ['soma']);

      await tester.tap(find.bySemanticsLabel('soma vale 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('soma vale 0'), findsNothing);
      expect(await const LabStorage().loadVariables(17), isEmpty);
    });

    testWidgets('montar um programa pequeno, rodar e analisar', (tester) async {
      await abrir(tester, desafio(17));
      await rolarAte(tester, find.text('bloco'));
      await tester.tap(find.text('bloco'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('guardar em variável'));
      await tester.pumpAndSettle();

      // Variável: melhor; valor: 9
      final nome = find.bySemanticsLabel(RegExp(r'^Trocar '));
      await rolarAte(tester, nome.first);
      await tester.tap(nome.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('melhor').last);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Encaixe vazio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Digitar número'));
      await tester.pumpAndSettle();
      await responder(tester, '9');
      expect(
        find.bySemanticsLabel(RegExp('Bloco guardar em melhor: 9')),
        findsOneWidget,
      );

      // Roda no exemplo: um passo e termina com 9 horas
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado: 9 horas'), findsOneWidget);

      // O juiz acha o menor caso em que "sempre 9" falha
      await analisar(tester);
      expect(find.text('Resposta errada'), findsOneWidget);
      expect(find.text('Menor caso que falhou (n = 1)'), findsOneWidget);
      expect(find.text('0 horas'), findsOneWidget);

      final salvo = await const LabStorage().loadProgram(17);
      expect(salvo, hasLength(1));
      final s = await const LabStorage().loadChallenge(17);
      expect((s.attempts, s.bestVerdict), (1, LabVerdictKind.wrongAnswer));
    });

    testWidgets('programa ótimo: aceito e igual à solução ótima', (
      tester,
    ) async {
      await comPrograma(15, const WordsChallenge().optimalProgram());
      await abrir(tester, desafio(15));
      await analisar(tester);
      expect(find.text('Aceito'), findsOneWidget);
      expect(find.text('Seu algoritmo: O(n)'), findsOneWidget);
      expect(find.text('Igual à solução ótima!'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Gráfico de operações')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      final s = await const LabStorage().loadChallenge(15);
      expect((s.solved, s.exponent), (true, 1));
    });

    testWidgets('17 dispensando cada um: aceito, dá para fazer melhor', (
      tester,
    ) async {
      await comPrograma(17, LifeguardsChallenge.programaDispensandoCadaUm());
      await abrir(tester, desafio(17));
      await analisar(tester);
      expect(find.text('Aceito'), findsOneWidget);
      expect(find.text('Seu algoritmo: O(n²)'), findsOneWidget);
      expect(find.text('Solução ótima: O(n)'), findsOneWidget);
      expect(find.text('Dá para fazer melhor'), findsOneWidget);
      expect(find.textContaining('n × n turnos'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('erro de execução marca o bloco em vermelho', (tester) async {
      await comPrograma(18, [MarkStmt('x', 'pos', const VecLenExpr('pos'))]);
      await abrir(tester, desafio(18));
      await analisar(tester);
      expect(find.text('Erro de execução'), findsOneWidget);
      expect(find.textContaining('fora de pos'), findsOneWidget);
      // O bloco fica acima do veredito, já montado na lista
      expect(
        find.bySemanticsLabel(RegExp(r', com erro$'), skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('rodar passo a passo destaca o bloco; tocar vai até o fim', (
      tester,
    ) async {
      await comPrograma(15, const WordsChallenge().optimalProgram());
      await abrir(tester, desafio(15));
      expect(find.textContaining('botão laranja'), findsOneWidget);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      // Rodou "começar nova linha"; agora destaca o próximo bloco
      expect(
        find.textContaining('Passo 1 · Para cada posição i em palavras'),
        findsOneWidget,
      );
      await rolarAte(tester, find.text('Seu algoritmo'));
      expect(
        find.bySemanticsLabel(RegExp(r'^Bloco Para cada posição i.*rodando')),
        findsOneWidget,
      );

      await tester.tap(find.text('2x'));
      await tester.tap(find.bySemanticsLabel('Tocar'));
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado: 3 linhas'), findsOneWidget);
      await rolarAte(tester, find.text('acarajé na'));

      await tester.tap(find.byTooltip('Reiniciar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('botão laranja'), findsOneWidget);
    });

    testWidgets(
      'ferramentas de desenvolvedor (debug): carregar exemplo lento',
      (tester) async {
        await abrir(tester, desafio(17));
        await rolarAte(tester, find.text('Ferramentas de desenvolvedor'));
        await tester.tap(find.text('Ferramentas de desenvolvedor'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Carregar exemplo lento'));
        await tester.pumpAndSettle();
        expect(find.text('Carregar exemplo lento'), findsNothing);
        final salvo = await const LabStorage().loadProgram(17);
        expect(
          LabStmt.listToJson(salvo!),
          LabStmt.listToJson(LifeguardsChallenge.programaDispensandoCadaUm()),
        );
        await analisar(tester);
        expect(find.text('Seu algoritmo: O(n²)'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets('15: reta exata, sem nota de desvio no gráfico', (
      tester,
    ) async {
      await abrir(tester, desafio(15));
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(find.byType(LabComplexityChart), findsOneWidget);
      expect(
        find.text(LabChartModel.deviationNote, skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('ver solução ótima: blocos só para ver, com O(...)', (
      tester,
    ) async {
      await abrir(tester, desafio(18));
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(find.text('Solução ótima'), findsWidgets);
      expect(find.text('O(n²)'), findsOneWidget);
      expect(find.textContaining('umas 4'), findsOneWidget);
      // A ótima do 18 tem termos menores visíveis: a nota aparece
      expect(
        find.text(LabChartModel.deviationNote, skipOffstage: false),
        findsOneWidget,
      );
      await rolarAte(tester, find.text('Algoritmo ótimo'));
      expect(find.byTooltip('Apagar bloco'), findsNothing);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passo 1 ·'), findsOneWidget);
      expect(
        (await const LabStorage().loadChallenge(18)).solutionViewed,
        isTrue,
      );
    });

    testWidgets('dica revela o próximo passo da lógica e conta', (
      tester,
    ) async {
      await abrir(tester, desafio(18));
      await tester.tap(find.text('Dica (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Dica 1: Primeiro passo.'), findsOneWidget);
      expect((await const LabStorage().loadChallenge(18)).hints, 1);
    });

    testWidgets('editar o programa reinicia a execução', (tester) async {
      await comPrograma(15, const WordsChallenge().optimalProgram());
      await abrir(tester, desafio(15));
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      await rolarAte(tester, find.text('Seu algoritmo'));
      await tester.tap(find.byTooltip('Apagar bloco').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('botão laranja'), findsOneWidget);
      expect(await const LabStorage().loadProgram(15), hasLength(1));
    });

    for (final id in [15, 17, 18]) {
      testWidgets('$id: rascunho abre a área livre e não mexe no algoritmo', (
        tester,
      ) async {
        final programa = labChallenges[id]!.optimalProgram();
        await comPrograma(id, programa);
        await abrir(tester, desafio(id));
        await tester.tap(find.byTooltip('Rascunho'));
        await tester.pumpAndSettle();
        expect(find.text('Rascunho do desafio'), findsOneWidget);
        expect(find.text('Sua área está vazia'), findsOneWidget);
        for (final f in ['Vetor', 'Tabela', 'Grade', 'Variáveis', 'Anotação']) {
          expect(find.bySemanticsLabel('Adicionar $f'), findsOneWidget);
        }
        await tester.tap(find.bySemanticsLabel('Adicionar Vetor'));
        await tester.pumpAndSettle();
        expect(find.text('Vetor 1'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Desafio na Oficina'), findsOneWidget);
        expect(find.textContaining('botão laranja'), findsOneWidget);
        final salvo = await const LabStorage().loadProgram(id);
        expect(LabStmt.listToJson(salvo!), LabStmt.listToJson(programa));
        expect(await const LabStorage().loadWorkspace(id), hasLength(1));

        // Volta ao rascunho com o vetor salvo
        await tester.tap(find.byTooltip('Rascunho'));
        await tester.pumpAndSettle();
        expect(find.text('Vetor 1'), findsOneWidget);
      });
    }

    testWidgets('gráfico: o mesmo nos dois lugares, com totais reais', (
      tester,
    ) async {
      final otima = medir(
        const LifeguardsChallenge(),
        const LifeguardsChallenge().optimalProgram(),
      )!;
      final lento = medir(
        const LifeguardsChallenge(),
        LifeguardsChallenge.programaDispensandoCadaUm(),
      )!;
      String total(String nome, List<LabComplexityPoint> p) =>
          '$nome: ${milhares(p.last.operations)} operações';
      await comPrograma(17, LifeguardsChallenge.programaDispensandoCadaUm());
      await abrir(tester, desafio(17));
      await analisar(tester);
      expect(
        find.text(
          'Em n = 100: ${total('Seu algoritmo', lento)} · '
          '${total('Solução ótima', otima)} · ≈ '
          '${(lento.last.operations / otima.last.operations).round()}x mais',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(
        find.text(LabChartModel.slowNote, skipOffstage: false),
        findsOneWidget,
      );
      expect(find.textContaining('ampliad', skipOffstage: false), findsNothing);
      expect(find.textContaining('%', skipOffstage: false), findsNothing);
      LabChartModel grafico() => tester
          .widget<LabComplexityChart>(
            find.byType(LabComplexityChart, skipOffstage: false),
          )
          .model;
      final naAnalise = grafico();
      await tester.pump(const Duration(seconds: 3));

      await tester.scrollUntilVisible(
        find.text('Ver solução ótima'),
        -300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(
        find.text('Em n = 100: ${total('Solução ótima', otima)}'),
        findsOneWidget,
      );
      // Os mesmos números reais nos dois: curva ótima e referências
      final naSolucao = grafico();
      expect(naSolucao.curves.single.name, 'Solução ótima');
      expect(naSolucao.curves.single.drawn, naAnalise.curves.last.drawn);
      expect(naSolucao.references, naAnalise.references);
      expect(
        (naSolucao.startN, naSolucao.startOps),
        (naAnalise.startN, naAnalise.startOps),
      );
      expect(find.text(LabChartModel.slowNote), findsNothing);
    });

    testWidgets('variável do laço: mesma cor nos encaixes e seta no vetor', (
      tester,
    ) async {
      await comPrograma(15, const WordsChallenge().optimalProgram());
      await abrir(tester, desafio(15));
      // Dois passos: começa a linha e entra no laço (i = 0)
      for (var k = 0; k < 2; k++) {
        await tester.tap(find.byTooltip('Próximo passo'));
        await tester.pumpAndSettle();
      }
      expect(
        find.byWidgetPredicate(
          (w) => w is LabPointerArrow && w.nome == 'i',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await rolarAte(tester, find.text('Seu algoritmo'));
      final tinta = TrailStyle.ink(corDaVariavel('i'));
      final chips = find
          .descendant(
            of: find.byType(LabProgramEditor),
            matching: find.text('i', skipOffstage: false),
            skipOffstage: false,
          )
          .evaluate()
          .toList();
      // No cabeçalho do laço e nos 3 palavras[i]
      expect(chips, hasLength(4));
      for (final e in chips) {
        expect((e.widget as Text).style?.color, tinta);
      }
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Bloco Para cada posição i em palavras'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('com animações reduzidas nada fica animando', (tester) async {
      await comPrograma(18, const FireworksChallenge().optimalProgram());
      await abrir(tester, desafio(18), semAnimacao: true);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pump();
      await analisar(tester);
      expect(find.text('Aceito'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  test('todos os desafios estão registrados', () {
    expect(labChallengeIds, [15, 17, 18]);
  });
}
