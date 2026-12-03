import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/trail_cards.dart';
import 'package:papa/components/trail_celebration.dart';
import 'package:papa/components/trail_emblem.dart';
import 'package:papa/components/trail_problems_view.dart';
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

// In mock data, Primeiros Passos is at 5 of 6: missing #12 (Jokenpô Misterioso).

class MockProgressService extends ProgressServiceMock {
  ProfileData? customProfile;

  @override
  Future<ProfileData> fetchProfile() async =>
      customProfile ?? super.fetchProfile();
}

/// Profile with [completedIds] finished on November 20.
ProfileData profileWith(Set<int> completedIds) => ProgressCalculator.buildProfile(
  now: DateTime(2026, 11, 25),
  problems: [
    for (var id = 1; id <= 18; id++)
      {
        'id': id,
        'title': 'Problema $id',
        'topic': 'greedy',
        'difficulty': 'easy',
        if (completedIds.contains(id)) ...{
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
  late MockProgressService service;
  late ProgressController controller;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    service = MockProgressService();
    controller = ProgressController(service: service);
    trailCelebrations.clear();
  });

  tearDown(() => controller.dispose());

  Future<void> openScreen(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(400, 800),
    double textScale = 1,
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: Scaffold(body: screen),
      ),
    );
    await tester.pump();
  }

  Future<void> settleAnimations(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget buildHomeCard() =>
      SingleChildScrollView(child: TrailHomeCard(controller: controller));

  List<Map<String, dynamic>> problemRows() => [
    for (final p in controller.summary!.problems)
      {
        'id': p.problemId,
        'title': p.title,
        'topic': p.topic,
        'difficulty': p.difficulty,
      },
  ]..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));

  Widget buildProblemsView() => TrailProblemsView(
    controller: controller,
    problems: problemRows(),
    onRefresh: () async {},
    cardBuilder: (p) => ListTile(title: Text('${p['id']}. ${p['title']}')),
  );

  /// Horizontal center of the [name] trail card on the Problems tab.
  double cardCenterX(WidgetTester tester, String name) => tester
      .getCenter(
        find.ancestor(of: find.text(name), matching: find.byType(TrailCard)),
      )
      .dx;

  final stepByStepDone = {
    ...trails.first.problemIds,
    ...trails[1].problemIds,
  };

  group('Problems tab centers the focused trail', () {
    testWidgets('animates until the next trail is centered', (tester) async {
      service.customProfile = profileWith(stepByStepDone);
      await controller.load();
      await openScreen(tester, buildProblemsView());
      final name = trails[2].name;
      // Starts off-screen to the right and scrolls into center.
      expect(cardCenterX(tester, name), greaterThan(400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await settleAnimations(tester);
      expect(cardCenterX(tester, name), closeTo(200, 1));
    });

    testWidgets('reduced motion jumps straight to center', (tester) async {
      service.customProfile = profileWith(stepByStepDone);
      await controller.load();
      await openScreen(tester, buildProblemsView(), disableAnimations: true);
      await tester.pump();
      expect(cardCenterX(tester, trails[2].name), closeTo(200, 1));
    });

    testWidgets('hidden tab waits until visible; updates center on focus change', (
      tester,
    ) async {
      service.customProfile = profileWith(stepByStepDone);
      await controller.load();
      final visible = ValueNotifier(false);
      addTearDown(visible.dispose);
      await openScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, v, child) => TickerMode(enabled: v, child: child!),
          child: buildProblemsView(),
        ),
      );
      await settleAnimations(tester);
      expect(cardCenterX(tester, trails[2].name), greaterThan(400));

      visible.value = true;
      await settleAnimations(tester);
      expect(cardCenterX(tester, trails[2].name), closeTo(200, 1));

      // Finished Testar: focus moves to Pensar diferente.
      service.customProfile = profileWith({
        ...stepByStepDone,
        ...trails[2].problemIds,
      });
      await controller.refresh();
      await settleAnimations(tester);
      // Last trail: list scrolls to maxScrollExtent (cannot scroll past end).
      final position = tester
          .state<ScrollableState>(
            find.ancestor(
              of: find.text(trails[3].name),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.right,
              ),
            ),
          )
          .position;
      expect(position.pixels, position.maxScrollExtent);
      expect(
        tester.getRect(find.text(trails[3].name)).right,
        lessThanOrEqualTo(400),
      );
    });
  });

  /// BoxDecoration of the white trail card for [name] on the Problems tab.
  BoxDecoration cardDecorationFor(WidgetTester tester, String name) =>
      tester
              .widget<DecoratedBox>(
                find.descendant(
                  of: find.ancestor(
                    of: find.text(name),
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

  testWidgets('Problems tab: completed tagged; only focused trail has border', (
    tester,
  ) async {
    service.customProfile = profileWith(stepByStepDone);
    await controller.load();
    await openScreen(
      tester,
      buildProblemsView(),
      size: const Size(1280, 800),
    );
    await settleAnimations(tester);

    expect(cardDecorationFor(tester, trails[1].name).border, isNotNull); // done
    expect(cardDecorationFor(tester, trails[2].name).border, isNotNull); // focused
    expect(cardDecorationFor(tester, trails[3].name).border, isNull);

    final emblem = tester.widget<TrailEmblem>(
      find.descendant(
        of: find.ancestor(
          of: find.text(trails[1].name),
          matching: find.byType(TrailCard),
        ),
        matching: find.byType(TrailEmblem),
      ),
    );
    expect(emblem.done, isTrue);
    expect(find.text('Concluída'), findsNWidgets(2));
  });

  testWidgets('Problems tab: locked trail has no border; entry trail focused', (
    tester,
  ) async {
    await controller.load();
    await openScreen(
      tester,
      buildProblemsView(),
      size: const Size(1280, 800),
    );
    await settleAnimations(tester);
    expect(cardDecorationFor(tester, trails[1].name).border, isNull);
    expect(cardDecorationFor(tester, trails.first.name).border, isNotNull);
  });

  testWidgets('home: Primeiros Passos highlight opens the trail', (
    tester,
  ) async {
    // Wider viewport so test font metrics fit inside problem detail.
    await openScreen(tester, buildHomeCard(), size: const Size(520, 800));
    await settleAnimations(tester);
    expect(find.text('Sua primeira trilha'), findsOneWidget);
    expect(find.text('Primeiros Passos'), findsOneWidget);
    expect(find.text('5 de 6 concluídos'), findsOneWidget);
    expect(find.text('Próximo: Jokenpô Misterioso'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    await tester.tap(find.text('Primeiros Passos'));
    await settleAnimations(tester);
    expect(find.byType(TrailScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('1. Misturando Leite: Concluído'),
      findsOneWidget,
    );

    // Tapping a node opens the standard problem detail screen.
    await tester.tap(find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'));
    await settleAnimations(tester);
    final detail = tester.widget<ProblemDetailScreen>(
      find.byType(ProblemDetailScreen),
    );
    expect(detail.problemId, 12);
  });

  testWidgets('completed note only appears when at least one problem is done', (
    tester,
  ) async {
    const note =
        'Problemas que você já resolveu fora da trilha também aparecem '
        'como concluídos aqui.';
    service.customProfile = profileWith({});
    await openScreen(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await settleAnimations(tester);
    expect(find.text(note), findsNothing);

    service.customProfile = profileWith({2});
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text(note), findsOneWidget);
  });

  testWidgets('home: all completed trails show Concluída tag', (tester) async {
    service.customProfile = profileWith({for (var i = 1; i <= 18; i++) i});
    await openScreen(tester, buildHomeCard());
    await settleAnimations(tester);
    expect(find.text('Você concluiu todas as trilhas!'), findsOneWidget);
    expect(find.text('Concluída'), findsNWidgets(trails.length));
  });

  testWidgets('trail: quiz signal updates node states', (tester) async {
    service.customProfile = profileWith({2});
    await openScreen(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await settleAnimations(tester);
    expect(find.bySemanticsLabel('2. Problema 13: Próximo'), findsOneWidget);
    expect(find.bySemanticsLabel('3. Problema 4: Bloqueado'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('3. Problema 4: Bloqueado'));
    await tester.pump();
    expect(find.textContaining('Conclua o problema anterior'), findsOneWidget);
    expect(find.byType(ProblemDetailScreen), findsNothing);

    service.customProfile = profileWith({2, 13});
    progressSignal.value++;
    await settleAnimations(tester);
    expect(find.bySemanticsLabel('2. Problema 13: Concluído'), findsOneWidget);
    expect(find.bySemanticsLabel('3. Problema 4: Próximo'), findsOneWidget);
  });

  testWidgets('home after completing a trail: next trail in order', (
    tester,
  ) async {
    service.customProfile = profileWith({...trails.first.problemIds});
    await openScreen(tester, buildHomeCard());
    await settleAnimations(tester);
    expect(find.text('Próxima trilha'), findsOneWidget);
    expect(find.text('Passo a passo'), findsOneWidget);
    expect(find.text('Começar'), findsOneWidget);

    // Completed Passo a passo: next is Testar todas as possibilidades.
    service.customProfile = profileWith({
      ...trails.first.problemIds,
      ...trails[1].problemIds,
    });
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text('Próxima trilha'), findsOneWidget);
    expect(find.text(trails[2].name), findsOneWidget);

    service.customProfile = profileWith({...trails.first.problemIds, 14});
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text('Continue sua trilha'), findsOneWidget);
    expect(find.text('Pensar diferente'), findsOneWidget);
    expect(find.text('1 de 3 concluídos'), findsOneWidget);
    expect(find.text('Próximo: Problema 11'), findsOneWidget);

    service.customProfile = profileWith({for (var i = 1; i <= 18; i++) i});
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text('Você concluiu todas as trilhas!'), findsOneWidget);
  });

  testWidgets('problems: locked trails, search, and filters', (tester) async {
    await controller.load();
    await openScreen(tester, buildProblemsView());
    await settleAnimations(tester);

    expect(find.text('Primeiros Passos'), findsOneWidget);
    expect(find.text('Próximo: Jokenpô Misterioso'), findsOneWidget);
    expect(find.text(lockedTrailHint), findsNWidgets(3));
    expect(find.text('18 problemas'), findsOneWidget);

    // Locked trail stays closed: card shakes and shows toast.
    final before = tester.getTopLeft(find.text('Passo a passo'));
    await tester.tap(find.text('Passo a passo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.text('Passo a passo')), isNot(before));
    expect(find.byType(TrailToast), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(find.text('Passo a passo')), before);
    expect(find.byType(TrailToast), findsOneWidget);
    expect(find.text(lockedTrailHint), findsNWidgets(4));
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

  testWidgets('problems: skill-map category chips filter and group catalog', (
    tester,
  ) async {
    await controller.load();
    await openScreen(tester, buildProblemsView());
    await settleAnimations(tester);

    // Category chips appear above the filter chips
    expect(find.text('Todos'), findsOneWidget);
    final areaChip = find.text('Análise de Casos').first;
    await tester.ensureVisible(areaChip);
    await tester.tap(areaChip);
    await settleAnimations(tester);

    // Filtered subset belongs strictly to techniques topics
    expect(find.text('18 problemas'), findsNothing);
    expect(find.textContaining('de 18 problemas'), findsOneWidget);

    // Tópico filter options are scoped to selected category
    await tester.tap(find.text('Tópico'));
    await tester.pumpAndSettle();
    expect(find.text('Guloso'), findsNothing);
    await tester.tap(find.text('Todos').last);
    await tester.pumpAndSettle();

    // Tapping Todos chip restores all 18 problems
    final allChip = find.text('Todos').first;
    await tester.ensureVisible(allChip);
    await tester.tap(allChip);
    await settleAnimations(tester);
    expect(find.text('18 problemas'), findsOneWidget);
  });

  testWidgets('current node pulse pauses off-screen and resumes on-screen', (
    tester,
  ) async {
    await openScreen(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
      size: const Size(400, 420),
    );
    await settleAnimations(tester);
    final scrollable = find.byType(Scrollable).first;
    // On screen (trail auto-scrolls to it): pulsing.
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    // Scrolled to top, away from node: nothing animating.
    await tester.drag(scrollable, const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);

    // Back in view: pulses again.
    await tester.drag(scrollable, const Offset(0, -3000));
    await settleAnimations(tester);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
  });

  testWidgets('reduced motion: trail leaves no running animations', (
    tester,
  ) async {
    await openScreen(
      tester,
      TrailScreen(
        trailId: 'primeiros_passos',
        controller: controller,
        heroTag: 'x',
      ),
      disableAnimations: true,
    );
    await settleAnimations(tester);
    expect(
      find.bySemanticsLabel('4. Jokenpô Misterioso: Próximo'),
      findsOneWidget,
    );
    // No infinite pulse: zero active animations.
    expect(tester.binding.transientCallbackCount, 0);
  });

  Widget buildTrailScreen() => TrailScreen(
    trailId: 'primeiros_passos',
    controller: controller,
    heroTag: 'x',
  );

  /// Simulates a quiz on top of the trail that saves [completed] and pops.
  Future<void> completeQuiz(WidgetTester tester, Set<int> completed) async {
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await settleAnimations(tester);
    service.customProfile = profileWith(completed);
    progressSignal.value++;
    await settleAnimations(tester);
    // Hidden behind quiz: trail waits to celebrate.
    expect(find.byType(ConfettiBurst, skipOffstage: false), findsNothing);
    nav.pop();
    await tester.pump();
  }

  testWidgets('celebrates newly completed node and unlocks trails at end', (
    tester,
  ) async {
    final allFirstSteps = {...trails.first.problemIds};
    service.customProfile = profileWith({2});
    await openScreen(tester, buildTrailScreen());
    await settleAnimations(tester);
    expect(find.byType(ConfettiBurst), findsNothing);

    await completeQuiz(tester, {2, 13});
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ConfettiBurst), findsOneWidget);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    await settleAnimations(tester);

    await completeQuiz(tester, allFirstSteps);
    await tester.pump(const Duration(milliseconds: 300));
    // One confetti burst per newly completed node (4, 12, 1, 9) plus cannons.
    expect(find.byType(ConfettiBurst), findsNWidgets(5));
    await settleAnimations(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    await tester.tap(find.text('Vamos lá!'));
    await settleAnimations(tester);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);

    // Each event plays only once.
    await openScreen(tester, const SizedBox());
    await openScreen(tester, buildTrailScreen());
    await settleAnimations(tester);
    expect(find.byType(ConfettiBurst), findsNothing);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
  });

  testWidgets('another trail completed: celebrating robot dialog once', (
    tester,
  ) async {
    final base = {...trails.first.problemIds, 14, 11};
    service.customProfile = profileWith(base);
    await openScreen(
      tester,
      TrailScreen(
        trailId: 'pensar_diferente',
        controller: controller,
        heroTag: 'x',
      ),
    );
    await settleAnimations(tester);
    await completeQuiz(tester, {...base, 16});
    await settleAnimations(tester);
    expect(find.text('Você dominou a trilha'), findsOneWidget);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    await tester.tap(find.text('Vamos lá!'));
    await settleAnimations(tester);
    expect(find.text('Você dominou a trilha'), findsNothing);
    // Cannons, node bursts, and rain have all exited the tree.
    expect(find.byType(ConfettiBurst), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('home announces once when Primeiros Passos finishes', (
    tester,
  ) async {
    final allFirstSteps = {...trails.first.problemIds};
    service.customProfile = profileWith({...allFirstSteps}..remove(9));
    await openScreen(tester, buildHomeCard());
    await settleAnimations(tester);
    service.customProfile = profileWith(allFirstSteps);
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    await tester.tap(find.text('Vamos lá!'));
    await controller.refresh();
    await settleAnimations(tester);
    expect(find.text('Novas trilhas liberadas!'), findsNothing);
    expect(find.text('Próxima trilha'), findsOneWidget);
  });

  testWidgets('reduced motion: no confetti, still shows unlock dialog', (
    tester,
  ) async {
    service.customProfile = profileWith({
      ...trails.first.problemIds,
    }..remove(9));
    await openScreen(tester, buildTrailScreen(), disableAnimations: true);
    await settleAnimations(tester);
    await completeQuiz(tester, {...trails.first.problemIds});
    await settleAnimations(tester);
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('popToTrailOrHome returns to trail if opened from one', (
    tester,
  ) async {
    await openScreen(tester, const Text('início'));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    MaterialPageRoute<void> page(String text, [String? routeName]) =>
        MaterialPageRoute(
          settings: RouteSettings(name: routeName),
          builder: (_) => Scaffold(body: Text(text)),
        );

    // Opened outside a trail: pops to home as before.
    nav.push(page('detalhe'));
    nav.push(page('quiz'));
    await settleAnimations(tester);
    nav.popUntil(popToTrailOrHome);
    await settleAnimations(tester);
    expect(find.text('início'), findsOneWidget);

    nav.push(page('trilha', TrailScreen.routeName));
    nav.push(page('detalhe'));
    nav.push(page('quiz'));
    await settleAnimations(tester);
    nav.popUntil(popToTrailOrHome);
    await settleAnimations(tester);
    expect(find.text('trilha'), findsOneWidget);
  });

  // Any layout overflow automatically fails the test.
  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('trails have no overflow at $size with text ${textScale}x', (
      tester,
    ) async {
      await controller.load();
      for (final screen in [
        buildHomeCard(),
        buildProblemsView(),
        for (final t in trails)
          TrailScreen(trailId: t.id, controller: controller, heroTag: t.id),
      ]) {
        await openScreen(
          tester,
          screen,
          size: size,
          textScale: textScale,
        );
        await settleAnimations(tester);
      }
      service.customProfile = profileWith({...trails.first.problemIds});
      await controller.refresh();
      await openScreen(
        tester,
        buildHomeCard(),
        size: size,
        textScale: textScale,
      );
      await settleAnimations(tester);
    });
  }
}
