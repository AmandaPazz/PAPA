import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/lab_entry.dart';
import 'package:papa/components/lab_finish_card.dart';
import 'package:papa/components/lab_widgets.dart';
import 'package:papa/models/lab_block.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenge_fireworks.dart';
import 'package:papa/screens/lab_home_screen.dart';
import 'package:papa/screens/lab_screen.dart';
import 'package:papa/screens/lab_solution_screen.dart';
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
      expect(find.bySemanticsLabel('Ponteiro i'), findsOneWidget);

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
      expect(find.text('Desafio no Lab'), findsNWidgets(3));
      expect(find.text('Novo'), findsOneWidget);
      expect(find.text('Resolvido'), findsOneWidget);
      expect(find.text('Em andamento'), findsOneWidget);
      final y15 = tester.getTopLeft(find.text('15. Problema 15')).dy;
      final y1 = tester.getTopLeft(find.text('1. Problema 1')).dy;
      expect(y15, lessThan(y1));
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
      expect(find.byTooltip('Abrir no Laboratório'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byTooltip('Abrir no Laboratório'),
          matching: find.byType(LabProblemBadge),
        ),
        findsOneWidget,
      );
    });

    testWidgets('cartão do Laboratório abre o início', (tester) async {
      await abrir(tester, const Scaffold(body: LabEntryCard()));
      expect(find.text('3 desafios'), findsOneWidget);
    });
  });

  group('desafios preparados', () {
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

    Widget desafio(int id) => LabScreen(problemId: id, problem: problemaDo(id));

    for (final (id, esperado) in [
      (15, ['Palavras', 'Contas', 'Linhas']),
      (17, ['Turnos', 'Linha do tempo', 'Contas']),
      (18, ['Fogos (posição em metros)', 'Contas']),
    ]) {
      testWidgets('$id abre com o exemplo montado e o objetivo', (
        tester,
      ) async {
        await abrir(tester, desafio(id));
        expect(find.text('Desafio no Lab'), findsOneWidget);
        expect(find.textContaining('Descubra'), findsOneWidget);
        for (final titulo in esperado) {
          await rolarAte(tester, find.text(titulo));
          expect(find.text(titulo), findsOneWidget);
        }
        expect(find.text('Sua área está vazia'), findsNothing);
      });
    }

    testWidgets('resposta errada explica; certa comemora e salva', (
      tester,
    ) async {
      await abrir(tester, desafio(17));
      final campo = find.byType(TextField, skipOffstage: false).last;
      await rolarAte(tester, find.text('Conferir'));
      await tester.enterText(campo, '13');
      await tester.tap(find.text('Conferir'));
      await tester.pumpAndSettle();
      expect(find.textContaining('contadas duas'), findsOneWidget);
      expect(find.text('Tentativas: 1'), findsOneWidget);

      await tester.enterText(campo, '9');
      await rolarAte(tester, find.text('Conferir'));
      await tester.tap(find.text('Conferir'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LabFinishCard, skipOffstage: false), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        find.text('Desafio resolvido!', skipOffstage: false),
        findsOneWidget,
      );

      final s = await const LabStorage().loadChallenge(17);
      expect((s.solved, s.attempts, s.hints), (true, 2, 0));
    });

    testWidgets('dica revela o próximo passo da lógica e conta', (
      tester,
    ) async {
      await abrir(tester, desafio(18));
      await tester.tap(find.text('Dica (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Dica 1: Primeiro passo.'), findsOneWidget);
      await tester.tap(find.text('Dica (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Dica 2: Segundo passo.'), findsOneWidget);
      expect((await const LabStorage().loadChallenge(18)).hints, 2);
    });

    testWidgets('solução ótima: passos, tocar até o fim, reiniciar', (
      tester,
    ) async {
      await abrir(tester, desafio(15));
      await tester.tap(find.text('Ver solução ótima'));
      await tester.pumpAndSettle();
      expect(find.text('Solução ótima'), findsOneWidget);
      expect(find.textContaining('Passo 1 de'), findsOneWidget);
      expect(find.text('0 operações'), findsOneWidget);

      await tester.tap(find.byTooltip('Próximo passo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passo 2 de'), findsOneWidget);
      expect(find.text('1 operações'), findsOneWidget);
      expect(find.textContaining('"vamos" começa a linha 1'), findsOneWidget);

      await tester.tap(find.text('2x'));
      await tester.tap(find.bySemanticsLabel('Tocar'));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 900));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Pronto: 3 linhas'), findsOneWidget);
      expect(find.text('6 operações'), findsOneWidget);
      expect(find.text('praia hoje', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byTooltip('Reiniciar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passo 1 de'), findsOneWidget);
      expect(
        (await const LabStorage().loadChallenge(15)).solutionViewed,
        isTrue,
      );

      // A área do aluno continua como estava (a solução roda numa cópia)
      await tester.pageBack();
      await tester.pumpAndSettle();
      final area = await const LabStorage().loadWorkspace(15);
      expect(area, isNull);
      expect(find.text('vamos comer'), findsNothing);
    });

    testWidgets('testar complexidade mostra o gráfico e a explicação', (
      tester,
    ) async {
      await abrir(
        tester,
        LabSolutionScreenHarness.of(const FireworksChallenge()),
      );
      await rolarAte(tester, find.text('Testar complexidade'));
      await tester.tap(find.text('Testar complexidade'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('Gráfico de operações')),
        findsOneWidget,
      );
      expect(find.textContaining('n²'), findsWidgets);
      expect(find.text('Referência n'), findsOneWidget);
    });

    testWidgets('com animações reduzidas nada fica animando', (tester) async {
      await abrir(tester, desafio(18), semAnimacao: true);
      await rolarAte(tester, find.text('Conferir'));
      await tester.enterText(
        find.byType(TextField, skipOffstage: false).last,
        'posição 1, 5 fogos',
      );
      await tester.tap(find.text('Conferir'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(LabFinishCard, skipOffstage: false), findsOneWidget);
      // Só a onda de toque do botão (do Material) ainda corre; depois, nada
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Abre a solução ótima de um desafio direto, sem passar pela área.
abstract final class LabSolutionScreenHarness {
  static Widget of(LabChallenge d) =>
      LabSolutionScreen(challenge: d, title: 'Desafio ${d.problemId}');
}
