import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/components/progress_style.dart';
import 'package:papa/components/trail_celebration.dart';
import 'package:papa/components/trail_emblem.dart';
import 'package:papa/components/trail_filter.dart';
import 'package:papa/components/trail_style.dart';
import 'package:papa/components/trail_toast.dart';
import 'package:papa/models/problem_progress.dart';
import 'package:papa/models/trail.dart';

const _problema = ProblemProgress(
  problemId: 1,
  title: 'P1',
  description: '',
  difficulty: 'easy',
  difficultyLabel: 'Fácil',
  topic: 'greedy',
  topicLabel: 'Guloso',
  status: ProgressStatus.completed,
  bestScore: 100,
  attempts: 1,
  lastAttemptAt: null,
  lastAttemptResults: [],
  level: ProgressLevel.none,
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> abrir(
    WidgetTester tester,
    Widget Function(BuildContext context) corpo, {
    bool semAnimacao = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: semAnimacao),
          child: child!,
        ),
        home: Scaffold(body: Builder(builder: corpo)),
      ),
    );
  }

  group('cores das trilhas', () {
    test('cada trilha tem uma cor própria, da paleta, sem ser o laranja', () {
      final paleta = {ProgressStyle.blue, ...ProgressStyle.areaColors.values};
      final cores = trilhas.map((t) => t.color).toList();
      expect(cores.toSet(), hasLength(trilhas.length));
      for (final cor in cores) {
        expect(paleta, contains(cor));
        expect(cor, isNot(TrailStyle.accent));
      }
    });

    test('confete do Figma: azul, laranja e verde', () {
      expect(TrailStyle.confetti, [
        ProgressStyle.blue,
        ProgressStyle.orange,
        ProgressStyle.green,
      ]);
    });

    test('trilha concluída fica verde; incompleta ou vazia, na sua cor', () {
      final trilha = trilhas[1];
      TrailProgress com(List<TrailNodeState> estados) => TrailProgress(trilha, [
        for (final e in estados) TrailNode(_problema, e),
      ], locked: false);
      expect(
        TrailStyle.of(com(List.filled(3, TrailNodeState.completed))),
        ProgressStyle.green,
      );
      expect(
        TrailStyle.of(com([TrailNodeState.completed, TrailNodeState.current])),
        trilha.color,
      );
      expect(TrailStyle.of(com(const [])), trilha.color);
    });

    test('fundo claro e texto legível derivados da cor', () {
      for (final t in trilhas) {
        expect(TrailStyle.tint(t.color).computeLuminance(), greaterThan(0.75));
        // Contraste de pelo menos 4.5:1 sobre o branco
        final l = TrailStyle.ink(t.color).computeLuminance();
        expect(1.05 / (l + 0.05), greaterThanOrEqualTo(4.5));
      }
      final laranja = TrailStyle.ink(TrailStyle.accent).computeLuminance();
      expect(1.05 / (laranja + 0.05), greaterThanOrEqualTo(4.5));
    });
  });

  testWidgets('emblemas desenham as quatro trilhas, abertas e fechadas', (
    tester,
  ) async {
    await abrir(
      tester,
      (_) => Wrap(
        children: [
          for (final t in trilhas) ...[
            TrailEmblem(trail: t, size: 48),
            TrailEmblem(trail: t, size: 48, locked: true),
          ],
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(trilhas.length));
    expect(tester.getSize(find.byType(TrailEmblem).first), const Size(48, 48));
  });

  group('aviso', () {
    testWidgets('aparece, some sozinho e o novo substitui o anterior', (
      tester,
    ) async {
      await abrir(
        tester,
        (context) => Column(
          children: [
            TextButton(
              onPressed: () => showTrailToast(context, 'Primeiro'),
              child: const Text('a'),
            ),
            TextButton(
              onPressed: () => showTrailToast(context, 'Segundo'),
              child: const Text('b'),
            ),
          ],
        ),
      );
      await tester.tap(find.text('a'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Primeiro'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

      await tester.tap(find.text('b'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Primeiro'), findsNothing);
      expect(find.text('Segundo'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.byType(TrailToast), findsNothing);
    });

    testWidgets('com animações reduzidas aparece parado', (tester) async {
      await abrir(
        tester,
        (context) => TextButton(
          onPressed: () => showTrailToast(context, 'Parado'),
          child: const Text('a'),
        ),
        semAnimacao: true,
      );
      await tester.tap(find.text('a'));
      await tester.pump();
      expect(find.text('Parado'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('Parado'), matching: find.byType(Opacity)),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.byType(TrailToast), findsNothing);
    });
  });

  group('filtro', () {
    Widget filtro(String? valor, ValueChanged<String?> aoMudar) =>
        TrailFilterChip(
          name: 'Dificuldade',
          value: valor,
          options: const {'easy': 'Fácil', 'hard': 'Difícil'},
          onChanged: aoMudar,
        );

    testWidgets('abre a folha, escolhe e fecha', (tester) async {
      String? escolhido = 'x';
      await abrir(tester, (_) => filtro(null, (v) => escolhido = v));
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

      await tester.tap(find.text('Dificuldade'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Todos'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(find.text('Difícil'));
      await tester.pumpAndSettle();
      expect(escolhido, 'hard');
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('escolhido: mostra o valor, marca na folha e limpa no x', (
      tester,
    ) async {
      String? escolhido = 'hard';
      await abrir(tester, (_) => filtro('hard', (v) => escolhido = v));
      expect(find.text('Dificuldade: Difícil'), findsOneWidget);
      final semantica = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(TrailFilterChip),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantica.properties.selected, isTrue);
      expect(semantica.properties.button, isTrue);

      await tester.tap(find.byTooltip('Remover filtro'));
      expect(escolhido, isNull);

      await tester.tap(find.text('Dificuldade: Difícil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      expect(escolhido, isNull);
    });
  });

  testWidgets('trilha concluída: robô comemorando e botão laranja', (
    tester,
  ) async {
    await abrir(
      tester,
      (context) => TextButton(
        onPressed: () => mostrarTrilhaConcluida(context, trilhas.last),
        child: const Text('a'),
      ),
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Trilha concluída!'), findsOneWidget);
    expect(find.text(trilhas.last.name), findsOneWidget);
    final robo = tester.widget<Image>(find.byType(Image));
    expect(
      (robo.image as AssetImage).assetName,
      'assets/images/papa_comemorando.png',
    );
    final botao = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(botao.style!.backgroundColor!.resolve({}), TrailStyle.accent);
    await tester.tap(find.text('Vamos lá!'));
    await tester.pumpAndSettle();
    expect(find.text('Trilha concluída!'), findsNothing);
  });

  group('confete', () {
    const presets = {
      'node': ConfettiPreset.node,
      'cannons': ConfettiPreset.cannons,
      'rain': ConfettiPreset.rain,
      'unlock': ConfettiPreset.unlock,
      'sprinkle': ConfettiPreset.sprinkle,
    };

    test('número de pedaços limitado', () {
      for (final p in presets.values) {
        expect(p.count * p.emitters.length, lessThanOrEqualTo(120));
      }
    });

    for (final MapEntry(key: nome, value: preset) in presets.entries) {
      testWidgets('$nome termina limpo e avisa uma vez', (tester) async {
        var fins = 0;
        await abrir(
          tester,
          (_) => SizedBox.expand(
            child: ConfettiBurst(preset: preset, onEnd: () => fins++),
          ),
        );
        await tester.pump(preset.duration ~/ 2);
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        expect(tester.takeException(), isNull);
        await tester.pump(preset.duration);
        await tester.pump();
        expect(fins, 1);
        expect(tester.binding.transientCallbackCount, 0);
      });
    }

    testWidgets('animações reduzidas: não toca, mas avisa o fim', (
      tester,
    ) async {
      var fins = 0;
      await abrir(
        tester,
        (_) => SizedBox.expand(
          child: ConfettiBurst(
            preset: ConfettiPreset.cannons,
            onEnd: () => fins++,
          ),
        ),
        semAnimacao: true,
      );
      await tester.pump();
      expect(fins, 1);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('sair da tela no meio para tudo sem erro', (tester) async {
      var fins = 0;
      await abrir(
        tester,
        (_) => SizedBox.expand(
          child: ConfettiBurst(
            preset: ConfettiPreset.rain,
            onEnd: () => fins++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
      expect(fins, 0);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('trilhas liberadas', () {
    final novas = trilhas.skip(1).toList();

    testWidgets('libera um por um e no fim não sobra nada animando', (
      tester,
    ) async {
      await abrir(
        tester,
        (_) => Center(child: EmblemsUnlocking(trails: novas)),
      );
      await tester.pump();
      // Todos fechados no começo
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));

      // Primeiro liberado, com estouro só dele
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
      expect(find.byType(ConfettiBurst), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byType(ConfettiBurst), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('animações reduzidas: já aparecem liberados', (tester) async {
      await abrir(
        tester,
        (_) => Center(child: EmblemsUnlocking(trails: novas)),
        semAnimacao: true,
      );
      await tester.pump();
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byType(ConfettiBurst), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  testWidgets('diálogo com animações reduzidas: aparece parado', (
    tester,
  ) async {
    await abrir(
      tester,
      (context) => TextButton(
        onPressed: () => mostrarTrilhasLiberadas(context),
        child: const Text('a'),
      ),
      semAnimacao: true,
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    expect(find.byType(ConfettiBurst), findsNothing);
    // Emblemas já liberados, sem cadeado
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    // Só a onda de toque do botão (do Material) ainda corre; depois, nada
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('diálogo de trilha concluída: chuva termina e sai da árvore', (
    tester,
  ) async {
    await abrir(
      tester,
      (context) => TextButton(
        onPressed: () => mostrarTrilhaConcluida(context, trilhas.last),
        child: const Text('a'),
      ),
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ConfettiBurst), findsOneWidget);
    await tester.pump(ConfettiPreset.rain.duration);
    await tester.pump();
    expect(find.byType(ConfettiBurst), findsNothing);
    expect(find.text('Trilha concluída!'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
