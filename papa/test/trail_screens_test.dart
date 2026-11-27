import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/progress_style.dart';
import 'package:papa/components/trail_cards.dart';
import 'package:papa/components/trail_celebration.dart';
import 'package:papa/components/trail_emblem.dart';
import 'package:papa/components/trail_problems_view.dart';
import 'package:papa/components/trail_style.dart';
import 'package:papa/components/trail_toast.dart';
import 'package:papa/controllers/progress_controller.dart';
import 'package:papa/mocks/progress_service_mock.dart';
import 'package:papa/models/profile_data.dart';
import 'package:papa/models/trail.dart';
import 'package:papa/screens/problem_detail_screen.dart';
import 'package:papa/screens/trail_screen.dart';
import 'package:papa/services/progress_calculator.dart';
import 'package:papa/services/progress_signal.dart';
import 'package:papa/services/trail_celebrations.dart';

// No mock, Primeiros Passos está em 5 de 6: falta o 12 (Jokenpô Misterioso)

class Servico extends ProgressServiceMock {
  ProfileData? outro;

  @override
  Future<ProfileData> buscarPerfil() async => outro ?? super.buscarPerfil();
}

/// Perfil com os problemas [concluidos] terminados no dia 20 de novembro.
ProfileData perfilCom(Set<int> concluidos) => ProgressCalculator.perfil(
  agora: DateTime(2026, 11, 25),
  problemas: [
    for (var id = 1; id <= 18; id++)
      {
        'id': id,
        'title': 'Problema $id',
        'topic': 'greedy',
        'difficulty': 'easy',
        if (concluidos.contains(id)) ...{
          'problem_progression': [
            {'status': 'completed', 'best_score': 100},
          ],
          'problem_attempts': [
            {
              'id': id,
              'score_percentage': 100,
              'completed_at': DateTime(2026, 11, 20).toUtc().toIso8601String(),
            },
          ],
        },
      },
  ],
);

void main() {
  late Servico servico;
  late ProgressController controller;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    servico = Servico();
    controller = ProgressController(service: servico);
    trailCelebrations.clear();
  });

  tearDown(() => controller.dispose());

  Future<void> abrir(
    WidgetTester tester,
    Widget tela, {
    Size tamanho = const Size(400, 800),
    double texto = 1,
    bool semAnimacao = false,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(texto),
            disableAnimations: semAnimacao,
          ),
          child: child!,
        ),
        home: Scaffold(body: tela),
      ),
    );
    await tester.pump();
  }

  Future<void> passar(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget inicio() =>
      SingleChildScrollView(child: TrailHomeCard(controller: controller));

  List<Map<String, dynamic>> linhas() => [
    for (final p in controller.summary!.problems)
      {
        'id': p.problemId,
        'title': p.title,
        'topic': p.topic,
        'difficulty': p.difficulty,
      },
  ]..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));

  Widget problemas() => TrailProblemsView(
    controller: controller,
    problems: linhas(),
    onRefresh: () async {},
    cardBuilder: (p) => ListTile(title: Text('${p['id']}. ${p['title']}')),
  );

  /// Centro horizontal do cartão da trilha [nome] na aba Problemas.
  double centroDoCartao(WidgetTester tester, String nome) => tester
      .getCenter(
        find.ancestor(of: find.text(nome), matching: find.byType(TrailCard)),
      )
      .dx;

  final passoConcluida = {
    ...trilhas.first.problemIds,
    ...trilhas[1].problemIds,
  };

  group('aba Problemas centraliza a trilha em foco', () {
    testWidgets('anima até a próxima trilha ficar no meio', (tester) async {
      servico.outro = perfilCom(passoConcluida);
      await controller.load();
      await abrir(tester, problemas());
      final nome = trilhas[2].name;
      // Começa no início e desliza
      expect(centroDoCartao(tester, nome), greaterThan(400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await passar(tester);
      expect(centroDoCartao(tester, nome), closeTo(200, 1));
    });

    testWidgets('com animações reduzidas pula direto', (tester) async {
      servico.outro = perfilCom(passoConcluida);
      await controller.load();
      await abrir(tester, problemas(), semAnimacao: true);
      await tester.pump();
      expect(centroDoCartao(tester, trilhas[2].name), closeTo(200, 1));
    });

    testWidgets('aba escondida espera aparecer; muda o foco, centraliza', (
      tester,
    ) async {
      servico.outro = perfilCom(passoConcluida);
      await controller.load();
      final visivel = ValueNotifier(false);
      addTearDown(visivel.dispose);
      await abrir(
        tester,
        ValueListenableBuilder(
          valueListenable: visivel,
          builder: (_, v, filho) => TickerMode(enabled: v, child: filho!),
          child: problemas(),
        ),
      );
      await passar(tester);
      expect(centroDoCartao(tester, trilhas[2].name), greaterThan(400));

      visivel.value = true;
      await passar(tester);
      expect(centroDoCartao(tester, trilhas[2].name), closeTo(200, 1));

      // Terminou Testar: o foco passa para Pensar diferente
      servico.outro = perfilCom({...passoConcluida, ...trilhas[2].problemIds});
      await controller.refresh();
      await passar(tester);
      // É a última: a lista vai até o fim (não dá para passar do fim)
      final linha = tester
          .state<ScrollableState>(
            find.ancestor(
              of: find.text(trilhas[3].name),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.right,
              ),
            ),
          )
          .position;
      expect(linha.pixels, linha.maxScrollExtent);
      expect(
        tester.getRect(find.text(trilhas[3].name)).right,
        lessThanOrEqualTo(400),
      );
    });
  });

  /// Decoração do cartão branco da trilha [nome] na aba Problemas.
  BoxDecoration cartaoDe(WidgetTester tester, String nome) =>
      tester
              .widget<DecoratedBox>(
                find.descendant(
                  of: find.ancestor(
                    of: find.text(nome),
                    matching: find.byType(TrailCard),
                  ),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is DecoratedBox &&
                        w.decoration is BoxDecoration &&
                        (w.decoration as BoxDecoration).boxShadow != null,
                  ),
                ),
              )
              .decoration
          as BoxDecoration;

  testWidgets('aba Problemas: cartões brancos; foco azul, concluída verde', (
    tester,
  ) async {
    servico.outro = perfilCom(passoConcluida);
    await controller.load();
    await abrir(tester, problemas(), tamanho: const Size(1280, 800));
    await passar(tester);

    for (final t in trilhas) {
      final d = cartaoDe(tester, t.name);
      expect(d.color, Colors.white);
      expect(d.boxShadow, TrailStyle.floatingShadow);
    }
    final concluida = cartaoDe(tester, trilhas[1].name).border! as Border;
    expect(concluida.top.color, ProgressStyle.green);
    expect(concluida.top.width, 2);
    // A próxima trilha (em foco) tem a borda azul fina
    final foco = cartaoDe(tester, trilhas[2].name).border! as Border;
    expect(foco.top.color, ProgressStyle.blue);
    expect(foco.top.width, 1.5);
    expect(cartaoDe(tester, trilhas[3].name).border, isNull);

    final emblema = tester.widget<TrailEmblem>(
      find.descendant(
        of: find.ancestor(
          of: find.text(trilhas[1].name),
          matching: find.byType(TrailCard),
        ),
        matching: find.byType(TrailEmblem),
      ),
    );
    expect(emblema.done, isTrue);
    expect(find.text('Concluída'), findsNWidgets(2));
  });

  testWidgets('aba Problemas: trilha fechada sem borda e com texto apagado', (
    tester,
  ) async {
    await controller.load();
    await abrir(tester, problemas(), tamanho: const Size(1280, 800));
    await passar(tester);
    expect(cartaoDe(tester, trilhas[1].name).border, isNull);
    expect(
      tester.widget<Text>(find.text(trilhas[1].name)).style!.color,
      ProgressStyle.muted,
    );
    final foco = cartaoDe(tester, trilhas.first.name).border! as Border;
    expect(foco.top.color, ProgressStyle.blue);
  });

  testWidgets('início: destaque de Primeiros Passos abre a trilha', (
    tester,
  ) async {
    // Mais largo: a fonte do teste é larga demais para o detalhe do problema
    await abrir(tester, inicio(), tamanho: const Size(520, 800));
    await passar(tester);
    expect(find.text('Sua primeira trilha'), findsOneWidget);
    expect(find.text('Primeiros Passos'), findsOneWidget);
    expect(find.text('5 de 6 concluídos'), findsOneWidget);
    expect(find.text('Próximo: Jokenpô Misterioso'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    await tester.tap(find.text('Primeiros Passos'));
    await passar(tester);
    expect(find.byType(TrailScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('1. Misturando Leite: Concluído'),
      findsOneWidget,
    );

    // Tocar num círculo abre o detalhe do problema de sempre
    await tester.tap(find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'));
    await passar(tester);
    final detalhe = tester.widget<ProblemDetailScreen>(
      find.byType(ProblemDetailScreen),
    );
    expect(detalhe.problemId, 12);
  });

  testWidgets('nota dos concluídos só aparece com algum concluído', (
    tester,
  ) async {
    const nota =
        'Problemas que você já resolveu fora da trilha também aparecem '
        'como concluídos aqui.';
    servico.outro = perfilCom({});
    await abrir(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await passar(tester);
    expect(find.text(nota), findsNothing);

    servico.outro = perfilCom({2});
    await controller.refresh();
    await passar(tester);
    expect(find.text(nota), findsOneWidget);
  });

  testWidgets('início: todas concluídas aparecem com a etiqueta Concluída', (
    tester,
  ) async {
    servico.outro = perfilCom({for (var i = 1; i <= 18; i++) i});
    await abrir(tester, inicio());
    await passar(tester);
    expect(find.text('Você concluiu todas as trilhas!'), findsOneWidget);
    expect(find.text('Concluída'), findsNWidgets(trilhas.length));
  });

  testWidgets('trilha: o sinal do quiz atualiza os círculos', (tester) async {
    servico.outro = perfilCom({2});
    await abrir(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await passar(tester);
    expect(find.bySemanticsLabel('2. Problema 13: Próximo'), findsOneWidget);
    expect(find.bySemanticsLabel('3. Problema 4: Bloqueado'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('3. Problema 4: Bloqueado'));
    await tester.pump();
    expect(find.textContaining('Conclua o problema anterior'), findsOneWidget);
    expect(find.byType(ProblemDetailScreen), findsNothing);

    servico.outro = perfilCom({2, 13});
    progressSignal.value++;
    await passar(tester);
    expect(find.bySemanticsLabel('2. Problema 13: Concluído'), findsOneWidget);
    expect(find.bySemanticsLabel('3. Problema 4: Próximo'), findsOneWidget);
  });

  testWidgets('início depois de concluir uma trilha: a próxima, na ordem', (
    tester,
  ) async {
    servico.outro = perfilCom({...trilhas.first.problemIds});
    await abrir(tester, inicio());
    await passar(tester);
    expect(find.text('Próxima trilha'), findsOneWidget);
    expect(find.text('Passo a passo'), findsOneWidget);
    expect(find.text('Começar'), findsOneWidget);

    // Concluiu Passo a passo: a próxima é Testar todas as possibilidades
    servico.outro = perfilCom({
      ...trilhas.first.problemIds,
      ...trilhas[1].problemIds,
    });
    await controller.refresh();
    await passar(tester);
    expect(find.text('Próxima trilha'), findsOneWidget);
    expect(find.text(trilhas[2].name), findsOneWidget);

    servico.outro = perfilCom({...trilhas.first.problemIds, 14});
    await controller.refresh();
    await passar(tester);
    expect(find.text('Continue sua trilha'), findsOneWidget);
    expect(find.text('Pensar diferente'), findsOneWidget);
    expect(find.text('1 de 3 concluídos'), findsOneWidget);
    expect(find.text('Próximo: Problema 11'), findsOneWidget);

    servico.outro = perfilCom({for (var i = 1; i <= 18; i++) i});
    await controller.refresh();
    await passar(tester);
    expect(find.text('Você concluiu todas as trilhas!'), findsOneWidget);
  });

  testWidgets('problemas: trilhas fechadas, busca e filtros', (tester) async {
    await controller.load();
    await abrir(tester, problemas());
    await passar(tester);

    expect(find.text('Primeiros Passos'), findsOneWidget);
    expect(find.text('Próximo: Jokenpô Misterioso'), findsOneWidget);
    expect(find.text(dicaTrilhaFechada), findsNWidgets(3));
    expect(find.text('18 problemas'), findsOneWidget);

    // Trilha fechada não abre: o cartão balança e depois vem o aviso
    final antes = tester.getTopLeft(find.text('Passo a passo'));
    await tester.tap(find.text('Passo a passo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.text('Passo a passo')), isNot(antes));
    expect(find.byType(TrailToast), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(find.text('Passo a passo')), antes);
    expect(find.byType(TrailToast), findsOneWidget);
    expect(find.text(dicaTrilhaFechada), findsNWidgets(4));
    expect(find.byType(TrailScreen), findsNothing);

    await tester.enterText(find.byType(TextField), 'jokenpo');
    await tester.pump();
    expect(find.text('12. Jokenpô Misterioso'), findsOneWidget);
    expect(find.text('1 de 18 problemas'), findsOneWidget);

    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pump();
    await tester.tap(find.text('Dificuldade'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Difícil').last);
    await tester.pumpAndSettle();
    expect(find.text('Dificuldade: Difícil'), findsOneWidget);
    expect(find.text('3 de 18 problemas'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pump();
    await tester.tap(find.text('Limpar filtros'));
    await tester.pump();
    expect(find.text('18 problemas'), findsOneWidget);
    expect(find.text('Dificuldade'), findsOneWidget);
  });

  testWidgets('pulso do problema atual para fora da tela e volta nela', (
    tester,
  ) async {
    await abrir(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
      tamanho: const Size(400, 420),
    );
    await passar(tester);
    final lista = find.byType(Scrollable).first;
    // Na tela (a trilha rola até ele): pulsando
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    // Rolado para o topo, longe do círculo: nada animando (senão o
    // pumpAndSettle não termina)
    await tester.drag(lista, const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);

    // De volta: pulsa de novo
    await tester.drag(lista, const Offset(0, -3000));
    await passar(tester);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
  });

  testWidgets('animações reduzidas: a trilha não fica animando', (
    tester,
  ) async {
    await abrir(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
      semAnimacao: true,
    );
    await passar(tester);
    expect(
      find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'),
      findsOneWidget,
    );
    // Sem pulso infinito: nada continua animando
    expect(tester.binding.transientCallbackCount, 0);
  });

  Widget trilha() => TrailScreen(
    trailId: 'primeiros_passos',
    controller: controller,
    heroTag: 'x',
  );

  /// Simula um quiz por cima da trilha que salva [concluidos] e volta.
  Future<void> quiz(WidgetTester tester, Set<int> concluidos) async {
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await passar(tester);
    servico.outro = perfilCom(concluidos);
    progressSignal.value++;
    await passar(tester);
    // Escondida atrás do quiz, a trilha espera para comemorar
    expect(find.byType(ConfettiBurst, skipOffstage: false), findsNothing);
    nav.pop();
    await tester.pump();
  }

  testWidgets('comemora o problema novo e, no fim, libera as trilhas', (
    tester,
  ) async {
    final todosPP = {...trilhas.first.problemIds};
    servico.outro = perfilCom({2});
    await abrir(tester, trilha());
    await passar(tester);
    expect(find.byType(ConfettiBurst), findsNothing);

    await quiz(tester, {2, 13});
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ConfettiBurst), findsOneWidget);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    await passar(tester);

    await quiz(tester, todosPP);
    await tester.pump(const Duration(milliseconds: 300));
    // Um confete por círculo novo (4, 12, 1 e 9) e o grande, da trilha
    expect(find.byType(ConfettiBurst), findsNWidgets(5));
    await passar(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    await tester.tap(find.text('Vamos lá!'));
    await passar(tester);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);

    // Cada evento uma vez só
    await abrir(tester, const SizedBox());
    await abrir(tester, trilha());
    await passar(tester);
    expect(find.byType(ConfettiBurst), findsNothing);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
  });

  testWidgets('outra trilha concluída: robô comemorando uma vez', (
    tester,
  ) async {
    final base = {...trilhas.first.problemIds, 14, 11};
    servico.outro = perfilCom(base);
    await abrir(
      tester,
      TrailScreen(
        trailId: 'pensar_diferente',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await passar(tester);
    await quiz(tester, {...base, 16});
    await passar(tester);
    expect(find.text('Você dominou a trilha'), findsOneWidget);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    await tester.tap(find.text('Vamos lá!'));
    await passar(tester);
    expect(find.text('Você dominou a trilha'), findsNothing);
    // Canhões, estouros e chuva já terminaram e saíram da árvore
    expect(find.byType(ConfettiBurst), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('início avisa uma vez quando Primeiros Passos termina', (
    tester,
  ) async {
    final todosPP = {...trilhas.first.problemIds};
    servico.outro = perfilCom({...todosPP}..remove(9));
    await abrir(tester, inicio());
    await passar(tester);
    servico.outro = perfilCom(todosPP);
    await controller.refresh();
    await passar(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    await tester.tap(find.text('Vamos lá!'));
    await controller.refresh();
    await passar(tester);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    expect(find.text('Próxima trilha'), findsOneWidget);
  });

  testWidgets('animações reduzidas: sem confete, mas com o aviso', (
    tester,
  ) async {
    servico.outro = perfilCom({...trilhas.first.problemIds}..remove(9));
    await abrir(tester, trilha(), semAnimacao: true);
    await passar(tester);
    await quiz(tester, {...trilhas.first.problemIds});
    await passar(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    // O confete fica parado no fim (não desenha nada)
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('"Voltar para o início" do quiz: trilha se veio dela', (
    tester,
  ) async {
    await abrir(tester, const Text('início'));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    MaterialPageRoute<void> pagina(String texto, [String? nome]) =>
        MaterialPageRoute(
          settings: RouteSettings(name: nome),
          builder: (_) => Scaffold(body: Text(texto)),
        );

    // De fora de uma trilha: volta ao início, como antes
    nav.push(pagina('detalhe'));
    nav.push(pagina('quiz'));
    await passar(tester);
    nav.popUntil(voltarParaTrilhaOuInicio);
    await passar(tester);
    expect(find.text('início'), findsOneWidget);

    nav.push(pagina('trilha', TrailScreen.routeName));
    nav.push(pagina('detalhe'));
    nav.push(pagina('quiz'));
    await passar(tester);
    nav.popUntil(voltarParaTrilhaOuInicio);
    await passar(tester);
    expect(find.text('trilha'), findsOneWidget);
  });

  // Um estouro de layout faz o teste falhar sozinho
  for (final (tamanho, texto) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('trilhas sem estouro em $tamanho com texto ${texto}x', (
      tester,
    ) async {
      await controller.load();
      for (final tela in [
        inicio(),
        problemas(),
        for (final t in trilhas)
          TrailScreen(trailId: t.id, controller: controller, heroTag: t.id),
      ]) {
        await abrir(tester, tela, tamanho: tamanho, texto: texto);
        await passar(tester);
      }
      servico.outro = perfilCom({...trilhas.first.problemIds});
      await controller.refresh();
      await abrir(tester, inicio(), tamanho: tamanho, texto: texto);
      await passar(tester);
    });
  }
}
