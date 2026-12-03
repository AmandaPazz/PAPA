import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/bottom_nav_bar.dart';
import 'package:papa/components/header_widget.dart';
import 'package:papa/components/home_loading_view.dart';
import 'package:papa/components/progress_card_widget.dart';
import 'package:papa/components/welcome_card_widget.dart';
import 'package:papa/controllers/progress_controller.dart';
import 'package:papa/mocks/progress_service_mock.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenges.dart';
import 'package:papa/screens/account_settings_screen.dart';
import 'package:papa/screens/lab_program_screen.dart';
import 'package:papa/screens/lab_screen.dart';
import 'package:papa/screens/lab_steps_screen.dart';
import 'package:papa/screens/login_screen.dart';
import 'package:papa/screens/onboarding_screen.dart';
import 'package:papa/screens/problem_detail_screen.dart';
import 'package:papa/screens/quiz_screen.dart';
import 'package:papa/screens/reset_password_screen.dart';
import 'package:papa/screens/signup_screen.dart';
import 'package:papa/services/lab_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _sampleProblem = LabProblem(
  id: 15,
  title: 'Decifrando Palavras',
  summary: 'Exemplo de problema para teste de layout.',
  logic: '1. Leia as letras.\n2. Conte frequências.\n3. Compare com a meta.',
);

void main() {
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
  });

  Future<void> pumpViewport(
    WidgetTester tester,
    Widget child, {
    required Size size,
    required double textScale,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: inner!,
        ),
        home: child,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Advances UI frames for screens containing continuous animations.
  Future<void> pumpFrames(WidgetTester tester, [int count = 8]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> scrollDownTo(WidgetTester tester, Finder target) async {
    final scrollables = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    if (scrollables.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        target,
        250,
        scrollable: scrollables.first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
  }

  const viewports = [
    (Size(320, 568), 1.0),
    (Size(320, 568), 1.5),
    (Size(640, 360), 1.0),
    (Size(1280, 800), 1.0),
  ];

  for (final (size, textScale) in viewports) {
    group('Viewport $size @ ${textScale}x', () {
      testWidgets('OnboardingScreen steps 1-3 render without overflow', (
        tester,
      ) async {
        await pumpViewport(
          tester,
          OnboardingScreen(onCompleted: () {}),
          size: size,
          textScale: textScale,
        );

        expect(find.text('PAPA'), findsOneWidget);
        await scrollDownTo(tester, find.text('Continuar'));
        await tester.tap(find.text('Continuar'));
        await pumpFrames(tester, 6);

        expect(find.text('Problemas Guiados'), findsOneWidget);
        await scrollDownTo(tester, find.text('Continuar'));
        await tester.tap(find.text('Continuar'));
        await pumpFrames(tester, 6);

        expect(find.text('Pratique com Quizzes'), findsOneWidget);
        expect(find.text('Vamos Começar'), findsOneWidget);
      });

      testWidgets('Auth screens and forgot password dialog render cleanly', (
        tester,
      ) async {
        await pumpViewport(
          tester,
          const LoginScreen(),
          size: size,
          textScale: textScale,
        );
        await scrollDownTo(tester, find.text('Esqueci minha senha'));
        await tester.tap(find.text('Esqueci minha senha'));
        await pumpFrames(tester, 4);
        expect(find.text('Recuperar senha'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await pumpFrames(tester, 4);

        await pumpViewport(
          tester,
          const SignUpScreen(),
          size: size,
          textScale: textScale,
        );
        expect(find.text('Criar conta'), findsOneWidget);

        await pumpViewport(
          tester,
          const ResetPasswordScreen(),
          size: size,
          textScale: textScale,
        );
        expect(find.text('Salvar nova senha'), findsOneWidget);
      });

      testWidgets('Home components and navigation bar render cleanly', (
        tester,
      ) async {
        await pumpViewport(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: const [
                  HeaderWidget(streakDays: 14),
                  SizedBox(height: 16),
                  WelcomeCardWidget(
                    userName: 'estudante_longo',
                    userSubtitle: 'Vamos destravar mais um raciocínio hoje?',
                    buttonText: 'PAPA Bronze',
                  ),
                  SizedBox(height: 16),
                  ProgressCardWidget(
                    title: 'Trilha Lógica Bronze',
                    progressPercentage: '100%',
                    progressValue: 1.0,
                    completedText: '18 concluídos',
                    inProgressText: '12 em andamento',
                  ),
                  SizedBox(height: 16),
                  HomeLoadingView(),
                ],
              ),
            ),
            bottomNavigationBar: CustomBottomNavBar(
              currentIndex: 1,
              onTap: (_) {},
            ),
          ),
          size: size,
          textScale: textScale,
        );

        expect(find.text('Problemas'), findsOneWidget);
        expect(find.text('14 dias'), findsOneWidget);
      });

      testWidgets('AccountSettingsScreen, Goal sheet, and About dialog', (
        tester,
      ) async {
        final controller = ProgressController(service: ProgressServiceMock());
        addTearDown(controller.dispose);
        await controller.load();

        await pumpViewport(
          tester,
          AccountSettingsScreen(controller: controller),
          size: size,
          textScale: textScale,
        );
        await tester.pumpAndSettle();

        final metaItem = find.text('Meta diária de estudo');
        await scrollDownTo(tester, metaItem);
        await tester.tap(metaItem);
        await tester.pumpAndSettle();
        expect(find.text('Concluir'), findsOneWidget);

        await tester.tap(find.text('Concluir'));
        await tester.pumpAndSettle();

        final aboutItem = find.text('Sobre o aplicativo');
        await scrollDownTo(tester, aboutItem);
        await tester.tap(aboutItem);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Sobre o PAPA'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('ProblemDetailScreen and QuizScreen states render cleanly', (
        tester,
      ) async {
        await pumpViewport(
          tester,
          const ProblemDetailScreen(problemId: 1),
          size: size,
          textScale: textScale,
        );
        await pumpFrames(tester, 12);
        expect(find.text('Detalhes do problema'), findsOneWidget);

        await pumpViewport(
          tester,
          const QuizScreen(problemId: 1, problemTitle: 'Problema 1'),
          size: size,
          textScale: textScale,
        );
        await pumpFrames(tester, 12);
        expect(find.byType(QuizScreen), findsOneWidget);
      });

      testWidgets('Lab screens render cleanly without overflow', (
        tester,
      ) async {
        await pumpViewport(
          tester,
          LabStepsScreen(problem: _sampleProblem, random: math.Random(1)),
          size: size,
          textScale: textScale,
        );
        await tester.pumpAndSettle();
        expect(find.text('Dica'), findsOneWidget);
        expect(find.text('Verificar'), findsOneWidget);

        await pumpViewport(
          tester,
          LabProgramScreen(
            problem: _sampleProblem,
            challenge: labChallenges[15]!,
            judge: (c, p) async => judgeProgram(c, p),
          ),
          size: size,
          textScale: textScale,
        );
        await tester.pumpAndSettle();
        final analyzeButton = find.text('Analisar meu algoritmo');
        await scrollDownTo(tester, analyzeButton);
        expect(analyzeButton, findsOneWidget);

        await pumpViewport(
          tester,
          const LabScreen(
            problemId: 15,
            problem: _sampleProblem,
            scratch: true,
          ),
          size: size,
          textScale: textScale,
        );
        await tester.pumpAndSettle();
        expect(find.byType(LabScreen), findsOneWidget);
      });
    });
  }
}
