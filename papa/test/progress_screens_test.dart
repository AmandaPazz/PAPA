import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/bottom_nav_bar.dart';
import 'package:papa/components/home_loading_view.dart';
import 'package:papa/components/progress_charts.dart';
import 'package:papa/components/progress_overview_tab.dart';
import 'package:papa/components/progress_style.dart';
import 'package:papa/components/study_calendar.dart';
import 'package:papa/controllers/progress_controller.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/mocks/progress_service_mock.dart';
import 'package:papa/models/profile_data.dart';
import 'package:papa/screens/main_screen.dart';
import 'package:papa/screens/problems_screen.dart';
import 'package:papa/screens/profile_screen.dart';
import 'package:papa/screens/progress_screen.dart';
import 'package:papa/services/progress_calculator.dart';
import 'package:papa/services/progress_signal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mock service that can also fail or return a custom profile.
class MockProgressService extends ProgressServiceMock {
  bool shouldFail = false;
  bool shouldFailGoal = false;
  ProfileData? customProfile;

  /// Holds the response until completed (to verify loading skeletons).
  Completer<void>? gate;

  @override
  Future<ProfileData> fetchProfile() async {
    await gate?.future;
    if (shouldFail) throw Exception('sem internet');
    return customProfile ?? super.fetchProfile();
  }

  @override
  Future<void> saveDailyGoal(int minutes) async {
    if (shouldFailGoal) throw Exception('sem internet');
  }
}

void main() {
  late MockProgressService service;
  late ProgressController controller;

  // HomeScreen (initial tab) constructs AuthService, which reads
  // Supabase.instance. Dummy URL ensures no network calls leave the test.
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://teste.invalid',
      publishableKey: 'teste',
    );
  });

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    service = MockProgressService();
    controller = ProgressController(service: service);
  });

  tearDown(() => controller.dispose());

  Future<void> openScreen(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(360, 700),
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
        home: screen,
      ),
    );
    await tester.pump();
  }

  /// Advances animations (some screens contain continuous animations).
  Future<void> settleAnimations(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> scrollToAndPump(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await settleAnimations(tester);
  }

  Finder navTab(WidgetTester tester, String label) =>
      find.bySemanticsLabel(label).last;

  testWidgets('profile displays user data and no forbidden labels', (
    tester,
  ) async {
    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);

    expect(find.text('Ana Exemplo'), findsOneWidget);
    expect(find.text('ana@exemplo.com'), findsOneWidget);
    expect(find.text('6 dias'), findsOneWidget);
    final s = controller.summary!;
    expect(find.text('concluído (${s.completedProblems}/18)'), findsOneWidget);
    expect(find.textContaining('de 20 min hoje'), findsOneWidget);
    expect(find.text('PONTO FORTE'), findsOneWidget);
    expect(find.text('A MELHORAR'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'usaco|(?<!papa )bronze', caseSensitive: false),
      ),
      findsNothing,
    );
  });

  testWidgets('profile: error state with retry', (tester) async {
    service.shouldFail = true;
    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);
    expect(
      find.text('Não foi possível carregar seu progresso.'),
      findsOneWidget,
    );

    service.shouldFail = false;
    await tester.tap(find.text('Tentar novamente'));
    await settleAnimations(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);

    // Refresh failure preserves existing data with a warning banner.
    service.shouldFail = true;
    progressSignal.value++;
    await settleAnimations(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);
    expect(find.textContaining('Puxe para atualizar'), findsOneWidget);
  });

  testWidgets('sign out asks for confirmation and shows signed-out state', (
    tester,
  ) async {
    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);
    await scrollToAndPump(tester, find.text('Sair da conta'));
    await tester.tap(find.text('Sair da conta'));
    await settleAnimations(tester);
    await tester.tap(find.text('Cancelar'));
    await settleAnimations(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);

    await tester.tap(find.text('Sair da conta'));
    await settleAnimations(tester);
    await tester.tap(find.text('Sair'));
    await settleAnimations(tester);
    expect(find.text('Você não está conectado'), findsOneWidget);
    expect(find.text('Ana Exemplo'), findsNothing);
  });

  testWidgets('daily goal: updates immediately and warns if save fails', (
    tester,
  ) async {
    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);
    // Goal adjusts via slider; releasing triggers save.
    Future<void> selectGoal(int minutes) async {
      final slider = find.byType(Slider);
      await scrollToAndPump(tester, slider);
      tester.widget<Slider>(slider).onChangeEnd!(minutes.toDouble());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await selectGoal(30);
    expect(find.textContaining('de 30 min hoje'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    service.shouldFailGoal = true;
    await selectGoal(5);
    expect(find.textContaining('de 5 min hoje'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('skill map: expands one area at a time and radar acts as shortcut', (
    tester,
  ) async {
    await openScreen(tester, ProgressScreen(controller: controller));
    await settleAnimations(tester);
    final s = controller.summary!;
    expect(
      find.text('${s.completedProblems} de 18 problemas concluídos'),
      findsOneWidget,
    );
    expect(find.byType(ChoiceChip), findsNothing);

    final radar = find.byType(AreaRadar);
    final reasoning = find.widgetWithText(InkWell, 'Dedução Lógica');
    final techniques = find.widgetWithText(InkWell, 'Padrões e Regras');
    int? selectedOnRadar() => tester.widget<AreaRadar>(radar).selected;

    // Rows have comfortable touch targets and display accuracy or "Sem notas".
    for (final area in s.byArea) {
      final row = find.widgetWithText(
        InkWell,
        ProgressStyle.areaLabel(area.key, area.label),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      expect(
        find.descendant(
          of: row,
          matching: find.text(
            area.attempted == 0
                ? 'Sem notas'
                : formatPercentage(area.accuracy),
          ),
        ),
        findsOneWidget,
      );
    }

    await scrollToAndPump(tester, reasoning);
    await tester.tap(reasoning);
    await settleAnimations(tester);
    expect(find.text('Ad hoc'), findsOneWidget);
    expect(selectedOnRadar(), 4);

    // Opening another collapses the first.
    await scrollToAndPump(tester, techniques);
    await tester.tap(techniques);
    await settleAnimations(tester);
    expect(find.text('Ad hoc'), findsNothing);
    expect(
      find.text('Ainda não há problemas de Padrões e Regras.'),
      findsOneWidget,
    );

    // Tapping again closes it.
    await tester.tap(techniques);
    await settleAnimations(tester);
    expect(selectedOnRadar(), isNull);

    // Shortcut: top vertex (Implementation) and left label (Reasoning).
    Future<void> tapRadar(double x, double y) async {
      await scrollToAndPump(tester, radar);
      final box = tester.getRect(radar);
      await tester.tapAt(
        Offset(box.left + box.width * x, box.top + box.height * y),
      );
      await settleAnimations(tester);
    }

    await tapRadar(0.5, 0.15);
    expect(selectedOnRadar(), 0);
    await tapRadar(0.12, 0.36);
    expect(selectedOnRadar(), 4);
    expect(find.text('Ad hoc'), findsOneWidget);
    // Screen scrolled enough to keep the expanded row visible.
    expect(tester.getRect(reasoning).bottom, lessThanOrEqualTo(700));
  });

  testWidgets('suggestion chip opens the suggested problem quiz', (
    tester,
  ) async {
    final summary = ProgressMock.buildSummary();
    (int, String)? opened;
    await openScreen(
      tester,
      Scaffold(
        body: ProgressOverviewTab(
          summary: summary,
          onRefresh: () async {},
          onOpenQuiz: (id, title) => opened = (id, title),
        ),
      ),
    );
    await settleAnimations(tester);
    await tester.tap(find.byType(ActionChip));
    final suggested = summary.highlights.suggestedNextProblem!;
    expect(opened, (suggested.problemId, suggested.title));
  });

  testWidgets('progress: study calendar switches months', (tester) async {
    await openScreen(tester, ProgressScreen(controller: controller));
    await settleAnimations(tester);
    await tester.tap(find.text('Evolução'));
    await settleAnimations(tester);
    expect(find.byType(ScoreLineChart), findsOneWidget);

    final nextMonth = find.byTooltip('Próximo mês');
    final prevMonth = find.byTooltip('Mês anterior');
    await scrollToAndPump(tester, prevMonth);
    IconButton iconButtonFor(Finder f) => tester.widget(
      find.ancestor(of: f, matching: find.byType(IconButton)).first,
    );
    expect(find.byType(StudyCalendar), findsOneWidget);
    expect(iconButtonFor(nextMonth).onPressed, isNull);

    var monthsBack = 0;
    while (iconButtonFor(prevMonth).onPressed != null) {
      await tester.tap(prevMonth);
      await settleAnimations(tester);
      monthsBack++;
    }
    // Mock spans 16 weeks: 3 or 4 months back before stopping.
    expect(monthsBack, inInclusiveRange(3, 4));
    await tester.tap(nextMonth);
    await settleAnimations(tester);
    expect(iconButtonFor(prevMonth).onPressed, isNotNull);
  });

  testWidgets('info sheets explain using student metrics', (tester) async {
    await openScreen(
      tester,
      ProgressScreen(controller: controller),
      size: const Size(360, 2400),
    );
    await settleAnimations(tester);
    final s = controller.summary!;
    Future<void> verifySheet(Finder target, List<String> texts) async {
      await tester.tap(target);
      await settleAnimations(tester);
      for (final text in texts) {
        expect(find.textContaining(text), findsWidgets, reason: text);
      }
      await tester.tapAt(const Offset(10, 10));
      await settleAnimations(tester);
      expect(find.byType(BottomSheet), findsNothing);
    }

    final area = s.byArea.last;
    await verifySheet(find.byTooltip('Entenda: Mapa de Habilidades'), [
      '(${area.correct} de ${area.answered} respostas)',
      'no centro do mapa: Técnicas.',
    ]);
    expect(find.textContaining('.'), findsNothing); // decimal comma only
    await verifySheet(find.byTooltip('Entenda: Por Dificuldade'), [
      'Fácil: 6 de 10 concluídos (60%)',
    ]);
    await verifySheet(find.text('Taxa de acerto'), [
      '(${s.correctAnswers} de ${s.answeredQuestions} respostas)',
    ]);
    await verifySheet(find.text('Concluídos'), [
      'Você concluiu 8 de 18 problemas',
    ]);
    await verifySheet(find.text('Média geral'), ['em 11 problemas']);
    await verifySheet(find.text('Tentativas'), ['Você fez 90 tentativas']);
    await verifySheet(find.text('Tempo estudo'), [
      formatDuration(s.totalTimeSeconds),
    ]);
    await verifySheet(find.text('Ofensiva'), [
      'Sua melhor ofensiva foi de 9 dias',
    ]);

    await tester.tap(find.text('Evolução'));
    await settleAnimations(tester);
    final latest = s.scoreTimeline.last;
    await verifySheet(find.byTooltip('Entenda: Notas por Tentativa'), [
      'O ponto azul, ${formatScore(latest.score)}',
      '${latest.correctCount} de ${latest.totalQuestions} perguntas certas',
    ]);
  });

  testWidgets('calendar: tapping a day shows study time and attempts', (
    tester,
  ) async {
    final summary = ProgressCalculator.buildSummary(
      now: DateTime(2026, 11, 25, 12),
      problems: [
        {
          'id': 1,
          'title': 'A',
          'topic': 'greedy',
          'difficulty': 'easy',
          'problem_attempts': [
            for (final (i, seconds) in [480, 600].indexed)
              {
                'id': i,
                'score_percentage': 100,
                'time_seconds': seconds,
                'completed_at': DateTime(
                  2026,
                  11,
                  12,
                  10 + i,
                ).toUtc().toIso8601String(),
              },
          ],
        },
      ],
    );
    await openScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: StudyCalendar(
            summary: summary,
            today: DateTime(2026, 11, 25, 12),
          ),
        ),
      ),
    );
    await settleAnimations(tester);
    Finder dayCell(int n) => find.byKey(ValueKey('dia-$n'));

    for (final label in ['D', 'T', '8–14', '29–30', 'Menos ', ' Mais']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(dayCell(12));
    await tester.pump();
    expect(find.text('12 nov: 18 min, 2 tentativas'), findsOneWidget);
    await tester.tap(dayCell(13));
    await tester.pump();
    expect(find.text('13 nov: sem estudo'), findsOneWidget);
    await tester.tap(dayCell(13));
    await tester.pump();
    expect(find.text('Toque em um dia para ver a atividade.'), findsOneWidget);

    // Today is tappable; tomorrow is not rendered.
    expect(dayCell(25), findsOneWidget);
    expect(dayCell(26), findsNothing);
    // One row per week (Nov 2026 starts on Sunday), one column per day.
    expect(tester.getCenter(dayCell(1)).dy, tester.getCenter(dayCell(7)).dy);
    expect(tester.getCenter(dayCell(1)).dx, tester.getCenter(dayCell(8)).dx);
    // Grid fills width up to the right edge.
    expect(
      tester.getRect(dayCell(7)).right,
      closeTo(tester.getRect(find.byType(StudyCalendar)).right, 1),
    );
    expect(
      find.text('1 dia estudado • 2 tentativas • ofensiva atual: 0 dias'),
      findsOneWidget,
    );
  });

  testWidgets('progress: problem opens attempt history and retry button', (
    tester,
  ) async {
    await openScreen(tester, ProgressScreen(controller: controller));
    await settleAnimations(tester);
    await tester.tap(find.text('Problemas'));
    await settleAnimations(tester);

    final p = controller.summary!.answeredProblems.first;
    await tester.tap(find.text(p.title));
    await settleAnimations(tester);
    expect(
      find.textContaining(RegExp('1ª tentativa: nota|Evolução: começou')),
      findsOneWidget,
    );
    expect(find.textContaining('com maior erro ('), findsOneWidget);
    expect(find.text('Refazer problema agora'), findsOneWidget);
  });

  testWidgets('student without attempts renders all tabs without errors', (
    tester,
  ) async {
    service.customProfile = ProgressCalculator.buildProfile(
      problems: [
        {'id': 1, 'title': 'A', 'topic': 'greedy', 'difficulty': 'easy'},
      ],
      now: DateTime.now(),
    );
    await openScreen(tester, ProgressScreen(controller: controller));
    await settleAnimations(tester);
    await scrollToAndPump(tester, find.text('Fácil (0/1)'));
    await tester.tap(find.text('Evolução'));
    await settleAnimations(tester);
    expect(
      find.text('Responda um problema para ver sua evolução.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Problemas'));
    await settleAnimations(tester);
    expect(find.text('Nenhum problema respondido ainda'), findsOneWidget);

    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);
    expect(
      find.text('Responda um problema para ver seus destaques.'),
      findsOneWidget,
    );
    expect(find.text('0 de 15 min hoje'), findsOneWidget);
  });

  testWidgets('reduced motion: opens immediately at final values', (
    tester,
  ) async {
    await openScreen(
      tester,
      ProfileScreen(controller: controller),
      disableAnimations: true,
    );
    await tester.pump();
    expect(find.text('6 dias'), findsOneWidget);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);

    progressSignal.value++;
    await tester.pump();
    await tester.pump();
    expect(find.text('6 dias'), findsOneWidget);
  });

  testWidgets('quiz signal replays animation only when screen becomes visible', (
    tester,
  ) async {
    await openScreen(tester, ProfileScreen(controller: controller));
    await settleAnimations(tester);

    // Another screen covers ProfileScreen while quiz saves.
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await settleAnimations(tester);
    progressSignal.value++;
    await settleAnimations(tester);
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('6 dias'), findsNothing); // still counting up
    await settleAnimations(tester);
    expect(find.text('6 dias'), findsOneWidget);
  });

  testWidgets('home: loads whole screen without flashing "Estudante"', (
    tester,
  ) async {
    service.gate = Completer<void>();
    await openScreen(
      tester,
      MainScreen(controller: controller),
      size: const Size(520, 700),
    );
    await settleAnimations(tester);
    expect(find.byType(HomeLoadingView), findsOneWidget);
    expect(find.textContaining('Estudante'), findsNothing);
    expect(find.text('Seu progresso'), findsNothing);

    service.gate!.complete();
    await settleAnimations(tester);
    expect(find.byType(HomeLoadingView), findsNothing);
    expect(find.text('Oi, ana.exemplo!'), findsOneWidget);
    expect(find.text('Seu progresso'), findsOneWidget);
  });

  testWidgets('home: never shows USACO (third-party name)', (tester) async {
    await openScreen(
      tester,
      MainScreen(controller: controller),
      size: const Size(520, 700),
    );
    await settleAnimations(tester);
    expect(
      find.textContaining(RegExp('usaco', caseSensitive: false)),
      findsNothing,
    );
    expect(find.text('PAPA Bronze'), findsOneWidget);
  });

  testWidgets('floating nav bar switches tabs and preserves scroll state', (
    tester,
  ) async {
    // Wider than a phone because test font metrics are wider on Home.
    await openScreen(
      tester,
      MainScreen(controller: controller),
      size: const Size(520, 700),
    );
    await settleAnimations(tester);
    // Home shows progress summary, so profile loads on startup.
    expect(controller.profile, isNotNull);

    await tester.tap(navTab(tester, 'Perfil'));
    await settleAnimations(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);
    await scrollToAndPump(tester, find.text('Sair da conta'));
    // Bottom button stays above the floating nav bar.
    expect(
      tester.getRect(find.text('Sair da conta')).bottom,
      lessThan(tester.getRect(find.byType(CustomBottomNavBar)).top),
    );
    final savedPos = tester.getTopLeft(find.text('Sair da conta'));

    await tester.tap(navTab(tester, 'Problemas'));
    await settleAnimations(tester);
    expect(find.text('Ana Exemplo'), findsNothing);
    await tester.tap(navTab(tester, 'Perfil'));
    await settleAnimations(tester);
    expect(tester.getTopLeft(find.text('Sair da conta')), savedPos);
  });

  testWidgets('Problems tab: error, retry, and problem list', (tester) async {
    var shouldFail = true;
    await openScreen(
      tester,
      ProblemsScreen(
        loadProblems: () async {
          if (shouldFail) throw Exception('sem internet');
          return [
            {'id': 7, 'title': 'Fila', 'topic': 'greedy', 'difficulty': 'hard'},
          ];
        },
      ),
    );
    await settleAnimations(tester);
    shouldFail = false;
    await tester.tap(find.text('Tentar novamente'));
    await settleAnimations(tester);
    expect(find.text('7. Fila'), findsOneWidget);
    expect(find.text('Difícil'), findsOneWidget);
    expect(find.text('Guloso'), findsOneWidget);
  });

  testWidgets('home: Ver todos switches to Problems tab catalog', (
    tester,
  ) async {
    final cachedProblems = [
      for (final p in ProgressMock.buildSummary().problems)
        {
          'id': p.problemId,
          'title': p.title,
          'topic': p.topic,
          'difficulty': p.difficulty,
          'summary': '',
          'logic': '1. Passo um\n2. Passo dois',
        },
    ];
    SharedPreferences.setMockInitialValues({
      'cache_problemas': jsonEncode(cachedProblems),
    });

    await openScreen(
      tester,
      MainScreen(
        controller: controller,
        loadProblems: () async => cachedProblems,
      ),
      size: const Size(520, 700),
    );
    await settleAnimations(tester);

    expect(find.text('Para você hoje'), findsOneWidget);
    expect(find.text('Ver todos'), findsOneWidget);

    await tester.ensureVisible(find.text('Ver todos'));
    await tester.tap(find.text('Ver todos'));
    await settleAnimations(tester);

    expect(find.text('Todos os problemas'), findsOneWidget);
  });

  // Any layout overflow automatically fails the test.
  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('no overflow at $size with text ${textScale}x', (tester) async {
      await openScreen(
        tester,
        ProfileScreen(controller: controller),
        size: size,
        textScale: textScale,
      );
      await settleAnimations(tester);
      await openScreen(
        tester,
        ProgressScreen(controller: controller),
        size: size,
        textScale: textScale,
      );
      await settleAnimations(tester);
      await scrollToAndPump(
        tester,
        find.widgetWithText(InkWell, 'Dedução Lógica'),
      );
      await tester.tap(find.widgetWithText(InkWell, 'Dedução Lógica'));
      await settleAnimations(tester);
      await tester.tap(find.text('Evolução'));
      await settleAnimations(tester);
      await tester.tap(find.text('Problemas'));
      await settleAnimations(tester);
      final p = controller.summary!.answeredProblems.first;
      await tester.tap(find.text(p.title));
      await settleAnimations(tester);
      expect(ProgressMock.buildDetail(p.problemId).attempts, isNotEmpty);
    });
  }
}
