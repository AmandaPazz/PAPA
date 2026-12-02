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
import 'package:papa/models/lab_challenge_lifeguards.dart';
import 'package:papa/models/lab_challenge_words.dart';
import 'package:papa/models/lab_challenges.dart';
import 'package:papa/models/lab_program.dart';
import 'package:papa/screens/lab_home_screen.dart';
import 'package:papa/screens/lab_screen.dart';
import 'package:papa/screens/lab_steps_screen.dart';
import 'package:papa/services/lab_service.dart';
import 'package:papa/services/lab_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sampleProblem = LabProblem(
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

  Future<void> openScreen(
    WidgetTester tester,
    Widget screen, {
    bool disableAnimations = false,
    Size size = const Size(360, 800),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: disableAnimations,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submitText(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
  }

  /// Scrolls the main vertical list until [target] is fully visible.
  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<List<LabBlock>> savedWorkspace() async =>
      (await const LabStorage().loadWorkspace(sampleProblem.id)) ?? [];

  group('freeform lab', () {
    Widget buildLab() => const LabScreen(problemId: 2, problem: sampleProblem);

    testWidgets('starts empty and opens problem statement', (tester) async {
      await openScreen(tester, buildLab());
      expect(find.text('2. Misturando Leite'), findsOneWidget);
      expect(find.text('Sua área está vazia'), findsOneWidget);
      await tester.tap(find.text('Ver problema'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Três baldes'), findsOneWidget);
    });

    testWidgets('vector: highlight, edit, and move pointer', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Vetor'));
      await tester.pumpAndSettle();
      expect(find.text('Vetor 1'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is LabPointerArrow && w.name == 'i',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Posição 1: 0'));
      await tester.pumpAndSettle();
      await tester.longPress(find.bySemanticsLabel('Posição 2: 0'));
      await tester.pumpAndSettle();
      await submitText(tester, '7');
      await tester.tap(find.byTooltip('Mover i para a direita'));
      await tester.pumpAndSettle();

      final v = (await savedWorkspace()).single as VectorBlock;
      expect(v.values[2], '7');
      expect(v.highlighted, {1});
      expect(v.pointers['i'], 1);

      await tester.tap(find.byTooltip('Editar valores'));
      await tester.pumpAndSettle();
      await submitText(tester, '3 1 4');
      expect(
        ((await savedWorkspace()).single as VectorBlock).values,
        ['3', '1', '4'],
      );
    });

    testWidgets('vector: shared font size across all cells', (tester) async {
      double? fontSizeOf(String v) =>
          tester.widget<Text>(find.text(v)).style?.fontSize;
      await openScreen(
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
      expect(fontSizeOf('paralelepípedo'), lessThan(15));
      expect(fontSizeOf('7'), fontSizeOf('paralelepípedo'));
      expect(fontSizeOf('casa'), fontSizeOf('paralelepípedo'));
    });

    testWidgets('table: edit header and cell, add row', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Tabela'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cabeçalho da coluna 1: A'));
      await tester.pumpAndSettle();
      await submitText(tester, 'Linha');
      await tester.tap(find.bySemanticsLabel('Linha, linha 1: '));
      await tester.pumpAndSettle();
      await submitText(tester, 'abc');
      await tester.tap(
        find.widgetWithIcon(LabPillButton, Icons.add_rounded).first,
      );
      await tester.pumpAndSettle();
      final t = (await savedWorkspace()).single as TableBlock;
      expect(t.headers.first, 'Linha');
      expect(t.rows.first.first, 'abc');
      expect(t.rows, hasLength(4));
    });

    testWidgets('grid: paint and edit', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Grade'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Linha 2, coluna 3: '));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Linha 1, coluna 1: '));
      await tester.pumpAndSettle();
      await submitText(tester, '5');
      await tester.tap(find.byTooltip('Adicionar coluna'));
      await tester.pumpAndSettle();
      final g = (await savedWorkspace()).single as GridBlock;
      expect(g.isPainted(1, 2), isTrue);
      expect(g.cells[0][0], '5');
      expect(g.columnCount, 5);
    });

    testWidgets('variables: + and -, edit value, and add variable', (
      tester,
    ) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Variáveis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Aumentar contador'));
      await tester.tap(find.byTooltip('Aumentar contador'));
      await tester.tap(find.byTooltip('Diminuir contador'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Valor 1'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Valor 1'));
      await tester.pumpAndSettle();
      await submitText(tester, '42');
      await tester.tap(find.text('Variável'));
      await tester.pumpAndSettle();
      final v = (await savedWorkspace()).single as VariablesBlock;
      expect(v.entries.first.value, 42);
      expect(v.entries.map((e) => e.name), ['contador', 'x2']);
    });

    testWidgets('note persists text', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Anotação'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'testar com 3 baldes');
      await tester.pump();
      expect(
        ((await savedWorkspace()).single as NoteBlock).text,
        'testar com 3 baldes',
      );
    });

    testWidgets('collapse, remove, and clear workspace', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Vetor'));
      await tester.tap(find.bySemanticsLabel('Adicionar Anotação'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Recolher').first);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Ponteiro i'), findsNothing);
      expect((await savedWorkspace()).first.collapsed, isTrue);

      await tester.tap(find.byTooltip('Remover bloco').last);
      await tester.pumpAndSettle();
      expect(find.text('Anotação 1'), findsNothing);
      expect(await savedWorkspace(), hasLength(1));

      await tester.tap(find.byTooltip('Limpar a área'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Limpar'));
      await tester.pumpAndSettle();
      expect(find.text('Sua área está vazia'), findsOneWidget);
      expect(await savedWorkspace(), isEmpty);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('reopens with saved blocks', (tester) async {
      await openScreen(tester, buildLab());
      await tester.tap(find.bySemanticsLabel('Adicionar Grade'));
      await tester.pumpAndSettle();
      await openScreen(tester, const SizedBox());
      await openScreen(tester, buildLab());
      expect(find.text('Grade 1'), findsOneWidget);
    });

    testWidgets('no overflow with large text and reduced motion', (
      tester,
    ) async {
      await openScreen(
        tester,
        buildLab(),
        disableAnimations: true,
        textScale: 2,
      );
      for (final k in LabBlockKind.values) {
        await tester.tap(find.bySemanticsLabel('Adicionar ${k.label}'));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('assemble steps', () {
    Widget buildStepsScreen() =>
        LabStepsScreen(problem: sampleProblem, random: math.Random(1));

    List<String> visibleOrder(WidgetTester tester) =>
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

    testWidgets('starts shuffled; tap-to-swap and verify', (tester) async {
      await openScreen(tester, buildStepsScreen());
      final initial = visibleOrder(tester);
      expect(
        initial,
        isNot(['Leia os baldes.', 'Despeje 100 vezes.', 'Mostre o resultado.']),
      );

      // Sort by tapping pairs.
      for (var i = 0; i < 3; i++) {
        final current = visibleOrder(tester);
        final expected = [
          'Leia os baldes.',
          'Despeje 100 vezes.',
          'Mostre o resultado.',
        ][i];
        if (current[i] == expected) continue;
        await tester.tap(find.text(current[i]));
        await tester.pump();
        await tester.tap(find.text(expected));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Verificar'));
      await tester.pumpAndSettle();
      expect(find.byType(LabFinishCard), findsOneWidget);
      expect(find.text('Passos em ordem!'), findsOneWidget);
      final best = await const LabStorage().loadStepsBest(2);
      expect((best!.checks, best.hints), (1, 0));
    });

    testWidgets('wrong verify shakes; hint places one step', (tester) async {
      await openScreen(tester, buildStepsScreen());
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

  group('lab home', () {
    Future<List<LabProblem>> allProblems() async => [
      for (var id = 1; id <= 18; id++)
        LabProblem(id: id, title: 'Problema $id'),
    ];

    testWidgets('challenges first, with badge and status', (tester) async {
      await const LabStorage().saveChallenge(
        17,
        const LabChallengeStats(solved: true, attempts: 1),
      );
      await const LabStorage().saveChallenge(
        18,
        const LabChallengeStats(attempts: 2),
      );
      await openScreen(tester, LabHomeScreen(loadProblems: allProblems));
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

    testWidgets('returning from a challenge refreshes status cleanly', (
      tester,
    ) async {
      await openScreen(tester, LabHomeScreen(loadProblems: allProblems));
      expect(find.text('Novo'), findsNWidgets(3));
      await tester.tap(find.text('17. Problema 17'));
      await tester.pumpAndSettle();
      await const LabStorage().saveChallenge(
        17,
        const LabChallengeStats(solved: true, attempts: 1),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Resolvido'), findsOneWidget);
    });

    testWidgets('load error: retry reloads list', (tester) async {
      var shouldFail = true;
      await openScreen(
        tester,
        LabHomeScreen(
          loadProblems: () async {
            if (shouldFail) throw Exception('sem internet');
            return allProblems();
          },
        ),
      );
      shouldFail = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1. Problema 1'), findsOneWidget);
    });
  });

  group('Problems tab', () {
    testWidgets('lab badge only shown on problems with a challenge', (
      tester,
    ) async {
      await openScreen(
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

    testWidgets('LabEntryCard opens lab home', (tester) async {
      await openScreen(tester, const Scaffold(body: LabEntryCard()));
      expect(find.text('3 desafios'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });
  });

  group('challenges: block algorithm editor', () {
    LabProblem problemFor(int id) => LabProblem(
      id: id,
      title: switch (id) {
        15 => 'Processador de Palavras',
        17 => 'Salva-Vidas',
        _ => 'Fogos de São João',
      },
      summary: 'Enunciado $id. Exemplo: ...',
      logic: '1. Primeiro passo.\n2. Segundo passo.\n3. Terceiro passo.',
    );

    Future<LabVerdict> judgeSync(LabChallenge c, List<LabStmt> p) async =>
        judgeProgram(c, p);

    Widget buildChallengeScreen(int id) =>
        LabScreen(problemId: id, problem: problemFor(id), judge: judgeSync);

    Future<void> saveProgramFor(int id, List<LabStmt> p) =>
        const LabStorage().saveProgram(id, p);

    Future<void> runAnalysis(WidgetTester tester) async {
      await scrollTo(tester, find.text('Analisar meu algoritmo'));
      await tester.tap(find.text('Analisar meu algoritmo'));
      await tester.pumpAndSettle();
    }

    for (final (id, structures) in [
      (15, ['palavras', 'linhas']),
      (17, ['inicio', 'horas (linha do tempo)']),
      (18, ['pos']),
    ]) {
      testWidgets('$id opens with goal, structures, and empty algorithm', (
        tester,
      ) async {
        await openScreen(tester, buildChallengeScreen(id));
        expect(find.text('Desafio na Oficina'), findsOneWidget);
        expect(find.textContaining('Monte um algoritmo'), findsOneWidget);
        for (final s in structures) {
          await scrollTo(tester, find.text(s));
        }
        await scrollTo(tester, find.text('Seu algoritmo'));
        expect(
          find.textContaining('para começar seu algoritmo'),
          findsOneWidget,
        );
        expect(find.textContaining('USACO'), findsNothing);
      });
    }

    testWidgets('+ variável: validates, starts at 0, renames, and deletes', (
      tester,
    ) async {
      await openScreen(tester, buildChallengeScreen(17));
      final button = find.text('variável');
      await scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await submitText(tester, '1x');
      expect(find.textContaining('sem começar com número'), findsOneWidget);
      await submitText(tester, 'total');
      expect(find.text('Já existe algo com esse nome.'), findsOneWidget);
      await submitText(tester, 'contador');
      expect(find.bySemanticsLabel('contador vale 0'), findsOneWidget);
      expect(await const LabStorage().loadVariables(17), ['contador']);

      final chip = find.bySemanticsLabel('contador vale 0');
      await scrollTo(tester, chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Renomear'));
      await tester.pumpAndSettle();
      await submitText(tester, 'soma');
      expect(find.bySemanticsLabel('soma vale 0'), findsOneWidget);
      expect(await const LabStorage().loadVariables(17), ['soma']);

      await tester.tap(find.bySemanticsLabel('soma vale 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('soma vale 0'), findsNothing);
      expect(await const LabStorage().loadVariables(17), isEmpty);
    });

    testWidgets('assemble small program, step through, and analyze', (
      tester,
    ) async {
      await openScreen(tester, buildChallengeScreen(17));
      await scrollTo(tester, find.text('bloco'));
      await tester.tap(find.text('bloco'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('guardar em variável'));
      await tester.pumpAndSettle();

      // Variable: melhor; value: 9.
      final nameSlot = find.bySemanticsLabel(RegExp(r'^Trocar '));
      await scrollTo(tester, nameSlot.first);
      await tester.tap(nameSlot.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('melhor').last);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Encaixe vazio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Digitar número'));
      await tester.pumpAndSettle();
      await submitText(tester, '9');
      expect(
        find.bySemanticsLabel(RegExp('Bloco guardar em melhor: 9')),
        findsOneWidget,
      );

      // Step on sample: one step finishes with 9 horas.
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado: 9 horas'), findsOneWidget);

      // Judge finds the smallest case where "always 9" fails.
      await runAnalysis(tester);
      expect(find.text('Resposta errada'), findsOneWidget);
      expect(find.text('Menor caso que falhou (n = 1)'), findsOneWidget);
      expect(find.text('0 horas'), findsOneWidget);

      final saved = await const LabStorage().loadProgram(17);
      expect(saved, hasLength(1));
      final stats = await const LabStorage().loadChallenge(17);
      expect((stats.attempts, stats.bestVerdict), (
        1,
        LabVerdictKind.wrongAnswer,
      ));
    });

    testWidgets('optimal program: accepted and matches optimal complexity', (
      tester,
    ) async {
      await saveProgramFor(15, const WordsChallenge().optimalProgram());
      await openScreen(tester, buildChallengeScreen(15));
      await runAnalysis(tester);
      expect(find.text('Aceito'), findsOneWidget);
      expect(find.text('Seu algoritmo: O(n)'), findsOneWidget);
      expect(find.text('Igual à solução ótima!'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Gráfico de operações')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      final stats = await const LabStorage().loadChallenge(15);
      expect((stats.solved, stats.exponent), (true, 1));
    });

    testWidgets('17 skipping each: accepted, can be improved', (tester) async {
      await saveProgramFor(17, LifeguardsChallenge.buildSkipEachProgram());
      await openScreen(tester, buildChallengeScreen(17));
      await runAnalysis(tester);
      expect(find.text('Aceito'), findsOneWidget);
      expect(find.text('Seu algoritmo: O(n²)'), findsOneWidget);
      expect(find.text('Solução ótima: O(n)'), findsOneWidget);
      expect(find.text('Dá para fazer melhor'), findsOneWidget);
      expect(find.textContaining('n × n turnos'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('runtime error highlights failing block in red', (
      tester,
    ) async {
      await saveProgramFor(18, [MarkStmt('x', 'pos', const VecLenExpr('pos'))]);
      await openScreen(tester, buildChallengeScreen(18));
      await runAnalysis(tester);
      expect(find.text('Erro de execução'), findsOneWidget);
      expect(find.textContaining('fora de pos'), findsOneWidget);
      // Block stays above the verdict card in the list.
      expect(
        find.bySemanticsLabel(RegExp(r', com erro$'), skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('step-by-step highlights block; play runs to completion', (
      tester,
    ) async {
      await saveProgramFor(15, const WordsChallenge().optimalProgram());
      await openScreen(tester, buildChallengeScreen(15));
      expect(find.textContaining('botão laranja'), findsOneWidget);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      // Ran "começar nova linha"; now highlights the next block.
      expect(
        find.textContaining('Passo 1 · Para cada posição i em palavras'),
        findsOneWidget,
      );
      await scrollTo(tester, find.text('Seu algoritmo'));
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
      await scrollTo(tester, find.text('acarajé na'));

      await tester.tap(find.byTooltip('Reiniciar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('botão laranja'), findsOneWidget);
    });

    testWidgets('developer tools (debug): load slow preset', (tester) async {
      await openScreen(tester, buildChallengeScreen(17));
      await scrollTo(tester, find.text('Ferramentas de desenvolvedor'));
      await tester.tap(find.text('Ferramentas de desenvolvedor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Carregar exemplo lento'));
      await tester.pumpAndSettle();
      expect(find.text('Carregar exemplo lento'), findsNothing);
      final saved = await const LabStorage().loadProgram(17);
      expect(
        LabStmt.listToJson(saved!),
        LabStmt.listToJson(LifeguardsChallenge.buildSkipEachProgram()),
      );
      await runAnalysis(tester);
      expect(find.text('Seu algoritmo: O(n²)'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('15: exact straight line, no deviation note on chart', (
      tester,
    ) async {
      await openScreen(tester, buildChallengeScreen(15));
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(find.byType(LabComplexityChart), findsOneWidget);
      expect(
        find.text(LabChartModel.deviationNote, skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('view optimal solution: read-only blocks with Big O', (
      tester,
    ) async {
      await openScreen(tester, buildChallengeScreen(18));
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(find.text('Solução ótima'), findsWidgets);
      expect(find.text('O(n²)'), findsOneWidget);
      expect(find.textContaining('umas 4'), findsOneWidget);
      // 18's optimal solution has visible lower-order terms: note appears.
      expect(
        find.text(LabChartModel.deviationNote, skipOffstage: false),
        findsOneWidget,
      );
      await scrollTo(tester, find.text('Algoritmo ótimo'));
      expect(find.byTooltip('Apagar bloco'), findsNothing);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passo 1 ·'), findsOneWidget);
      expect(
        (await const LabStorage().loadChallenge(18)).solutionViewed,
        isTrue,
      );
    });

    testWidgets('hint reveals next logic step and increments counter', (
      tester,
    ) async {
      await openScreen(tester, buildChallengeScreen(18));
      await tester.tap(find.text('Dica (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Dica 1: Primeiro passo.'), findsOneWidget);
      expect((await const LabStorage().loadChallenge(18)).hints, 1);
    });

    testWidgets('editing program resets execution state', (tester) async {
      await saveProgramFor(15, const WordsChallenge().optimalProgram());
      await openScreen(tester, buildChallengeScreen(15));
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Seu algoritmo'));
      await tester.tap(find.byTooltip('Apagar bloco').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('botão laranja'), findsOneWidget);
      expect(await const LabStorage().loadProgram(15), hasLength(1));
    });

    for (final id in [15, 17, 18]) {
      testWidgets('$id: scratchpad opens freeform lab without touching code', (
        tester,
      ) async {
        final program = labChallenges[id]!.optimalProgram();
        await saveProgramFor(id, program);
        await openScreen(tester, buildChallengeScreen(id));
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
        final saved = await const LabStorage().loadProgram(id);
        expect(LabStmt.listToJson(saved!), LabStmt.listToJson(program));
        expect(await const LabStorage().loadWorkspace(id), hasLength(1));

        // Returning to scratchpad keeps the saved vector.
        await tester.tap(find.byTooltip('Rascunho'));
        await tester.pumpAndSettle();
        expect(find.text('Vetor 1'), findsOneWidget);
      });
    }

    testWidgets('chart: identical in both views with real operation counts', (
      tester,
    ) async {
      final optimal = measureComplexity(
        const LifeguardsChallenge(),
        const LifeguardsChallenge().optimalProgram(),
      )!;
      final slow = measureComplexity(
        const LifeguardsChallenge(),
        LifeguardsChallenge.buildSkipEachProgram(),
      )!;
      String totalLabel(String name, List<LabComplexityPoint> p) =>
          '$name: ${formatThousands(p.last.operations)} operações';
      await saveProgramFor(17, LifeguardsChallenge.buildSkipEachProgram());
      await openScreen(tester, buildChallengeScreen(17));
      await runAnalysis(tester);
      expect(
        find.text(
          'Em n = 100: ${totalLabel('Seu algoritmo', slow)} · '
          '${totalLabel('Solução ótima', optimal)} · ≈ '
          '${(slow.last.operations / optimal.last.operations).round()}x mais',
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
      LabChartModel chartModel() => tester
          .widget<LabComplexityChart>(
            find.byType(LabComplexityChart, skipOffstage: false),
          )
          .model;
      final inAnalysis = chartModel();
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
        find.text('Em n = 100: ${totalLabel('Solução ótima', optimal)}'),
        findsOneWidget,
      );
      // Same real numbers in both: optimal curve and reference curves.
      final inOptimal = chartModel();
      expect(inOptimal.curves.single.name, 'Solução ótima');
      expect(inOptimal.curves.single.drawn, inAnalysis.curves.last.drawn);
      expect(inOptimal.references, inAnalysis.references);
      expect(
        (inOptimal.startN, inOptimal.startOps),
        (inAnalysis.startN, inAnalysis.startOps),
      );
      expect(find.text(LabChartModel.slowNote), findsNothing);
    });

    testWidgets('loop variable: matching color in slots and vector pointer', (
      tester,
    ) async {
      await saveProgramFor(15, const WordsChallenge().optimalProgram());
      await openScreen(tester, buildChallengeScreen(15));
      // Two steps: start new line and enter loop (i = 0).
      for (var k = 0; k < 2; k++) {
        await tester.tap(find.byTooltip('Próximo passo'));
        await tester.pumpAndSettle();
      }
      expect(
        find.byWidgetPredicate(
          (w) => w is LabPointerArrow && w.name == 'i',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await scrollTo(tester, find.text('Seu algoritmo'));
      final ink = TrailStyle.ink(variableColor('i'));
      final chips = find
          .descendant(
            of: find.byType(LabProgramEditor),
            matching: find.text('i', skipOffstage: false),
            skipOffstage: false,
          )
          .evaluate()
          .toList();
      // In loop header and in the 3 `palavras[i]` references.
      expect(chips, hasLength(4));
      for (final e in chips) {
        expect((e.widget as Text).style?.color, ink);
      }
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Bloco Para cada posição i em palavras'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('reduced motion leaves zero running animations', (
      tester,
    ) async {
      await saveProgramFor(18, const FireworksChallenge().optimalProgram());
      await openScreen(tester, buildChallengeScreen(18), disableAnimations: true);
      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pump();
      await runAnalysis(tester);
      expect(find.text('Aceito'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  test('all challenges are registered', () {
    expect(labChallengeIds, [15, 17, 18]);
  });
}
