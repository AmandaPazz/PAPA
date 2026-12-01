import 'dart:async';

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

/// Serviço de exemplo que também sabe falhar ou devolver outro perfil.
class Servico extends ProgressServiceMock {
  bool falhar = false;
  bool falharMeta = false;
  ProfileData? outro;

  /// Segura a resposta até completar (para ver o carregamento).
  Completer<void>? segurar;

  @override
  Future<ProfileData> buscarPerfil() async {
    await segurar?.future;
    if (falhar) throw Exception('sem internet');
    return outro ?? super.buscarPerfil();
  }

  @override
  Future<void> salvarMetaDiaria(int minutos) async {
    if (falharMeta) throw Exception('sem internet');
  }
}

void main() {
  late Servico servico;
  late ProgressController controller;

  // O HomeScreen (aba inicial da barra) cria um AuthService, que lê
  // Supabase.instance. Endereço fictício: nenhuma chamada sai do teste.
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://teste.invalid', publishableKey: 'teste');
  });

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    servico = Servico();
    controller = ProgressController(service: servico);
  });

  tearDown(() => controller.dispose());

  Future<void> abrir(
    WidgetTester tester,
    Widget tela, {
    Size tamanho = const Size(360, 700),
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
        home: tela,
      ),
    );
    await tester.pump();
  }

  /// Deixa as animações terminarem (há telas com animação infinita).
  Future<void> passar(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> mostrar(WidgetTester tester, Finder alvo) async {
    await tester.ensureVisible(alvo);
    await passar(tester);
  }

  Finder barra(WidgetTester tester, String rotulo) =>
      find.bySemanticsLabel(rotulo).last;

  testWidgets('perfil mostra os dados e nenhum rótulo proibido', (
    tester,
  ) async {
    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);

    expect(find.text('Ana Exemplo'), findsOneWidget);
    expect(find.text('ana@exemplo.com'), findsOneWidget);
    expect(find.text('6 dias'), findsOneWidget);
    final r = controller.summary!;
    expect(find.text('concluído (${r.completedProblems}/18)'), findsOneWidget);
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

  testWidgets('perfil: erro com nova tentativa', (tester) async {
    servico.falhar = true;
    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);
    expect(
      find.text('Não foi possível carregar seu progresso.'),
      findsOneWidget,
    );

    servico.falhar = false;
    await tester.tap(find.text('Tentar novamente'));
    await passar(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);

    // Falha ao atualizar: os dados continuam, com um aviso
    servico.falhar = true;
    progressSignal.value++;
    await passar(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);
    expect(find.textContaining('Puxe para atualizar'), findsOneWidget);
  });

  testWidgets('sair da conta pede confirmação e mostra o estado sem login', (
    tester,
  ) async {
    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);
    await mostrar(tester, find.text('Sair da conta'));
    await tester.tap(find.text('Sair da conta'));
    await passar(tester);
    await tester.tap(find.text('Cancelar'));
    await passar(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);

    await tester.tap(find.text('Sair da conta'));
    await passar(tester);
    await tester.tap(find.text('Sair'));
    await passar(tester);
    expect(find.text('Você não está conectado'), findsOneWidget);
    expect(find.text('Ana Exemplo'), findsNothing);
  });

  testWidgets('meta diária: muda, e avisa se não salvar', (tester) async {
    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);
    // A meta é ajustada no slider; soltar nele salva
    Future<void> escolher(int minutos) async {
      final slider = find.byType(Slider);
      await mostrar(tester, slider);
      tester.widget<Slider>(slider).onChangeEnd!(minutos.toDouble());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await escolher(30);
    expect(find.textContaining('de 30 min hoje'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    servico.falharMeta = true;
    await escolher(5);
    expect(find.textContaining('de 5 min hoje'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('mapa: lista abre uma área por vez e o radar é atalho', (
    tester,
  ) async {
    await abrir(tester, ProgressScreen(controller: controller));
    await passar(tester);
    final r = controller.summary!;
    expect(
      find.text('${r.completedProblems} de 18 problemas concluídos'),
      findsOneWidget,
    );
    expect(find.byType(ChoiceChip), findsNothing);

    final radar = find.byType(AreaRadar);
    final raciocinio = find.widgetWithText(InkWell, 'Dedução Lógica');
    final tecnicas = find.widgetWithText(
      InkWell,
      'Padrões e Regras',
    );
    int? noRadar() => tester.widget<AreaRadar>(radar).selected;

    // Linhas confortáveis de tocar, com acerto ou "Sem notas"
    for (final area in r.byArea) {
      final linha = find.widgetWithText(
        InkWell,
        ProgressStyle.areaLabel(area.key, area.label),
      );
      expect(tester.getSize(linha).height, greaterThanOrEqualTo(48));
      expect(
        find.descendant(
          of: linha,
          matching: find.text(
            area.attempted == 0
                ? 'Sem notas'
                : formatarPorcentagem(area.accuracy),
          ),
        ),
        findsOneWidget,
      );
    }

    await mostrar(tester, raciocinio);
    await tester.tap(raciocinio);
    await passar(tester);
    expect(find.text('Ad hoc'), findsOneWidget);
    expect(noRadar(), 4);

    // Abrir outra fecha a primeira
    await mostrar(tester, tecnicas);
    await tester.tap(tecnicas);
    await passar(tester);
    expect(find.text('Ad hoc'), findsNothing);
    expect(find.text('Ainda não há problemas de Padrões e Regras.'), findsOneWidget);

    // Tocar de novo fecha
    await tester.tap(tecnicas);
    await passar(tester);
    expect(noRadar(), isNull);

    // Atalho: vértice de cima (Implementação) e rótulo da esquerda (Raciocínio)
    Future<void> tocarRadar(double x, double y) async {
      await mostrar(tester, radar);
      final caixa = tester.getRect(radar);
      await tester.tapAt(
        Offset(caixa.left + caixa.width * x, caixa.top + caixa.height * y),
      );
      await passar(tester);
    }

    await tocarRadar(0.5, 0.15);
    expect(noRadar(), 0);
    await tocarRadar(0.12, 0.36);
    expect(noRadar(), 4);
    expect(find.text('Ad hoc'), findsOneWidget);
    // A tela rolou o suficiente para mostrar a linha aberta
    expect(tester.getRect(raciocinio).bottom, lessThanOrEqualTo(700));
  });

  testWidgets('sugestão abre o quiz do problema sugerido', (tester) async {
    final resumo = ProgressMock.resumo();
    (int, String)? aberto;
    await abrir(
      tester,
      Scaffold(
        body: ProgressOverviewTab(
          summary: resumo,
          onRefresh: () async {},
          onOpenQuiz: (id, titulo) => aberto = (id, titulo),
        ),
      ),
    );
    await passar(tester);
    await tester.tap(find.byType(ActionChip));
    final sugerido = resumo.highlights.suggestedNextProblem!;
    expect(aberto, (sugerido.problemId, sugerido.title));
  });

  testWidgets('progresso: calendário troca de mês', (tester) async {
    await abrir(tester, ProgressScreen(controller: controller));
    await passar(tester);
    await tester.tap(find.text('Evolução'));
    await passar(tester);
    expect(find.byType(ScoreLineChart), findsOneWidget);

    final proximo = find.byTooltip('Próximo mês');
    final anterior = find.byTooltip('Mês anterior');
    await mostrar(tester, anterior);
    IconButton botao(Finder f) => tester.widget(
      find.ancestor(of: f, matching: find.byType(IconButton)).first,
    );
    expect(find.byType(StudyCalendar), findsOneWidget);
    expect(botao(proximo).onPressed, isNull);

    var meses = 0;
    while (botao(anterior).onPressed != null) {
      await tester.tap(anterior);
      await passar(tester);
      meses++;
    }
    // O mock tem 16 semanas: 3 ou 4 meses para trás, e para ali
    expect(meses, inInclusiveRange(3, 4));
    await tester.tap(proximo);
    await passar(tester);
    expect(botao(anterior).onPressed, isNotNull);
  });

  testWidgets('o "i" explica com os números do aluno', (tester) async {
    await abrir(
      tester,
      ProgressScreen(controller: controller),
      tamanho: const Size(360, 2400),
    );
    await passar(tester);
    final r = controller.summary!;
    Future<void> ver(Finder alvo, List<String> textos) async {
      await tester.tap(alvo);
      await passar(tester);
      for (final texto in textos) {
        expect(find.textContaining(texto), findsWidgets, reason: texto);
      }
      await tester.tapAt(const Offset(10, 10));
      await passar(tester);
      expect(find.byType(BottomSheet), findsNothing);
    }

    final area = r.byArea.last;
    await ver(find.byTooltip('Entenda: Mapa de Habilidades'), [
      '(${area.correct} de ${area.answered} respostas)',
      'no centro do mapa: Técnicas.',
    ]);
    expect(find.textContaining('.'), findsNothing); // só vírgula decimal
    await ver(find.byTooltip('Entenda: Por Dificuldade'), [
      'Fácil: 6 de 10 concluídos (60%)',
    ]);
    await ver(find.text('Taxa de acerto'), [
      '(${r.correctAnswers} de ${r.answeredQuestions} respostas)',
    ]);
    await ver(find.text('Concluídos'), ['Você concluiu 8 de 18 problemas']);
    await ver(find.text('Média geral'), ['em 11 problemas']);
    await ver(find.text('Tentativas'), ['Você fez 90 tentativas']);
    await ver(find.text('Tempo estudo'), [formatarTempo(r.totalTimeSeconds)]);
    await ver(find.text('Ofensiva'), ['Sua melhor ofensiva foi de 9 dias']);

    await tester.tap(find.text('Evolução'));
    await passar(tester);
    final ultima = r.scoreTimeline.last;
    await ver(find.byTooltip('Entenda: Notas por Tentativa'), [
      'O ponto azul, ${formatarNota(ultima.score)}',
      '${ultima.correctCount} de ${ultima.totalQuestions} perguntas certas',
    ]);
  });

  testWidgets('calendário: tocar num dia mostra tempo e tentativas', (
    tester,
  ) async {
    final resumo = ProgressCalculator.resumo(
      agora: DateTime(2026, 11, 25, 12),
      problemas: [
        {
          'id': 1,
          'title': 'A',
          'topic': 'greedy',
          'difficulty': 'easy',
          'problem_attempts': [
            for (final (i, segundos) in [480, 600].indexed)
              {
                'id': i,
                'score_percentage': 100,
                'time_seconds': segundos,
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
    await abrir(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: StudyCalendar(
            summary: resumo,
            today: DateTime(2026, 11, 25, 12),
          ),
        ),
      ),
    );
    await passar(tester);
    Finder dia(int n) => find.byKey(ValueKey('dia-$n'));

    for (final rotulo in ['D', 'T', '8–14', '29–30', 'Menos ', ' Mais']) {
      expect(find.text(rotulo), findsOneWidget);
    }
    await tester.tap(dia(12));
    await tester.pump();
    expect(find.text('12 nov: 18 min, 2 tentativas'), findsOneWidget);
    await tester.tap(dia(13));
    await tester.pump();
    expect(find.text('13 nov: sem estudo'), findsOneWidget);
    await tester.tap(dia(13));
    await tester.pump();
    expect(find.text('Toque em um dia para ver a atividade.'), findsOneWidget);

    // Hoje dá para tocar; amanhã ainda não
    expect(dia(25), findsOneWidget);
    expect(dia(26), findsNothing);
    // Uma linha por semana (nov/2026 começa no domingo), uma coluna por dia
    expect(tester.getCenter(dia(1)).dy, tester.getCenter(dia(7)).dy);
    expect(tester.getCenter(dia(1)).dx, tester.getCenter(dia(8)).dx);
    // Os quadrados ocupam a largura até a borda direita
    expect(
      tester.getRect(dia(7)).right,
      closeTo(tester.getRect(find.byType(StudyCalendar)).right, 1),
    );
    expect(
      find.text('1 dia estudado • 2 tentativas • ofensiva atual: 0 dias'),
      findsOneWidget,
    );
  });

  testWidgets('progresso: problema abre histórico e botão de refazer', (
    tester,
  ) async {
    await abrir(tester, ProgressScreen(controller: controller));
    await passar(tester);
    await tester.tap(find.text('Problemas'));
    await passar(tester);

    final p = controller.summary!.answeredProblems.first;
    await tester.tap(find.text(p.title));
    await passar(tester);
    expect(
      find.textContaining(RegExp('1ª tentativa: nota|Evolução: começou')),
      findsOneWidget,
    );
    expect(find.textContaining('com maior erro ('), findsOneWidget);
    expect(find.text('Refazer problema agora'), findsOneWidget);
  });

  testWidgets('aluno sem tentativas não quebra nenhuma aba', (tester) async {
    servico.outro = ProgressCalculator.perfil(
      problemas: [
        {'id': 1, 'title': 'A', 'topic': 'greedy', 'difficulty': 'easy'},
      ],
      agora: DateTime.now(),
    );
    await abrir(tester, ProgressScreen(controller: controller));
    await passar(tester);
    await mostrar(tester, find.text('Fácil (0/1)'));
    await tester.tap(find.text('Evolução'));
    await passar(tester);
    expect(
      find.text('Responda um problema para ver sua evolução.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Problemas'));
    await passar(tester);
    expect(find.text('Nenhum problema respondido ainda'), findsOneWidget);

    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);
    expect(
      find.text('Responda um problema para ver seus destaques.'),
      findsOneWidget,
    );
    expect(find.text('0 de 15 min hoje'), findsOneWidget);
  });

  testWidgets('animações reduzidas: já abre nos valores finais', (
    tester,
  ) async {
    await abrir(
      tester,
      ProfileScreen(controller: controller),
      semAnimacao: true,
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

  testWidgets('o sinal do quiz anima de novo, mas só quando a tela aparece', (
    tester,
  ) async {
    await abrir(tester, ProfileScreen(controller: controller));
    await passar(tester);

    // Outra tela cobre o perfil enquanto o quiz salva
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await passar(tester);
    progressSignal.value++;
    await passar(tester);
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('6 dias'), findsNothing); // ainda contando
    await passar(tester);
    expect(find.text('6 dias'), findsOneWidget);
  });

  testWidgets('início: carrega a tela inteira, sem piscar "Estudante"', (
    tester,
  ) async {
    servico.segurar = Completer<void>();
    await abrir(
      tester,
      MainScreen(controller: controller),
      tamanho: const Size(520, 700),
    );
    await passar(tester);
    expect(find.byType(HomeLoadingView), findsOneWidget);
    expect(find.textContaining('Estudante'), findsNothing);
    expect(find.text('Seu progresso'), findsNothing);

    servico.segurar!.complete();
    await passar(tester);
    expect(find.byType(HomeLoadingView), findsNothing);
    expect(find.text('Oi, ana.exemplo!'), findsOneWidget);
    expect(find.text('Seu progresso'), findsOneWidget);
  });

  testWidgets('início: nunca mostra USACO (nome de terceiro)', (tester) async {
    await abrir(
      tester,
      MainScreen(controller: controller),
      tamanho: const Size(520, 700),
    );
    await passar(tester);
    expect(
      find.textContaining(RegExp('usaco', caseSensitive: false)),
      findsNothing,
    );
    expect(find.text('PAPA Bronze'), findsOneWidget);
  });

  testWidgets('barra flutuante troca de aba e mantém o estado', (tester) async {
    // Mais largo que um celular: a fonte do teste é larga demais para o home
    await abrir(
      tester,
      MainScreen(controller: controller),
      tamanho: const Size(520, 700),
    );
    await passar(tester);
    // O início já mostra o progresso, então o perfil carrega na abertura
    expect(controller.profile, isNotNull);

    await tester.tap(barra(tester, 'Perfil'));
    await passar(tester);
    expect(find.text('Ana Exemplo'), findsOneWidget);
    await mostrar(tester, find.text('Sair da conta'));
    // O último botão fica acima da barra flutuante
    expect(
      tester.getRect(find.text('Sair da conta')).bottom,
      lessThan(tester.getRect(find.byType(CustomBottomNavBar)).top),
    );
    final posicao = tester.getTopLeft(find.text('Sair da conta'));

    await tester.tap(barra(tester, 'Problemas'));
    await passar(tester);
    expect(find.text('Ana Exemplo'), findsNothing);
    await tester.tap(barra(tester, 'Perfil'));
    await passar(tester);
    expect(tester.getTopLeft(find.text('Sair da conta')), posicao);
  });

  testWidgets('aba Problemas: erro, nova tentativa e lista', (tester) async {
    var falhar = true;
    await abrir(
      tester,
      ProblemsScreen(
        loadProblems: () async {
          if (falhar) throw Exception('sem internet');
          return [
            {'id': 7, 'title': 'Fila', 'topic': 'greedy', 'difficulty': 'hard'},
          ];
        },
      ),
    );
    await passar(tester);
    falhar = false;
    await tester.tap(find.text('Tentar novamente'));
    await passar(tester);
    expect(find.text('7. Fila'), findsOneWidget);
    expect(find.text('Difícil'), findsOneWidget);
    expect(find.text('Guloso'), findsOneWidget);
  });

  // Um estouro de layout faz o teste falhar sozinho
  for (final (tamanho, texto) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('sem estouro em $tamanho com texto ${texto}x', (tester) async {
      await abrir(
        tester,
        ProfileScreen(controller: controller),
        tamanho: tamanho,
        texto: texto,
      );
      await passar(tester);
      await abrir(
        tester,
        ProgressScreen(controller: controller),
        tamanho: tamanho,
        texto: texto,
      );
      await passar(tester);
      await mostrar(tester, find.widgetWithText(InkWell, 'Dedução Lógica'));
      await tester.tap(find.widgetWithText(InkWell, 'Dedução Lógica'));
      await passar(tester);
      await tester.tap(find.text('Evolução'));
      await passar(tester);
      await tester.tap(find.text('Problemas'));
      await passar(tester);
      final p = controller.summary!.answeredProblems.first;
      await tester.tap(find.text(p.title));
      await passar(tester);
      expect(ProgressMock.detalhe(p.problemId).attempts, isNotEmpty);
    });
  }
}
