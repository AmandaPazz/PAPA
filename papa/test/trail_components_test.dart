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

const _sampleProblem = ProblemProgress(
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

  Future<void> openWidget(
    WidgetTester tester,
    Widget Function(BuildContext context) body, {
    bool disableAnimations = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: Scaffold(body: Builder(builder: body)),
      ),
    );
  }

  group('trail colors', () {
    test('no trail uses green, which marks completed trails', () {
      for (final t in trails) {
        expect(t.color, isNot(ProgressStyle.green), reason: t.name);
      }
    });

    test('completed trail turns green; incomplete or empty uses own color', () {
      final trail = trails[1];
      TrailProgress withStates(List<TrailNodeState> states) => TrailProgress(
        trail,
        [for (final s in states) TrailNode(_sampleProblem, s)],
        locked: false,
      );
      expect(
        TrailStyle.of(withStates(List.filled(3, TrailNodeState.completed))),
        ProgressStyle.green,
      );
      expect(
        TrailStyle.of(
          withStates([TrailNodeState.completed, TrailNodeState.current]),
        ),
        trail.color,
      );
      expect(TrailStyle.of(withStates(const [])), trail.color);
    });
  });

  testWidgets('emblems render all four trails, unlocked and locked', (
    tester,
  ) async {
    await openWidget(
      tester,
      (_) => Wrap(
        children: [
          for (final t in trails) ...[
            TrailEmblem(trail: t, size: 48),
            TrailEmblem(trail: t, size: 48, locked: true),
          ],
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(trails.length));
    expect(tester.getSize(find.byType(TrailEmblem).first), const Size(48, 48));
  });

  group('toast', () {
    testWidgets('appears, auto-dismisses, and new toast replaces previous', (
      tester,
    ) async {
      await openWidget(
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

    testWidgets('with reduced motion appears without fade animation', (
      tester,
    ) async {
      await openWidget(
        tester,
        (context) => TextButton(
          onPressed: () => showTrailToast(context, 'Parado'),
          child: const Text('a'),
        ),
        disableAnimations: true,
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

  group('filter', () {
    Widget buildFilter(String? value, ValueChanged<String?> onChanged) =>
        TrailFilterChip(
          name: 'Dificuldade',
          value: value,
          options: const {'easy': 'Fácil', 'hard': 'Difícil'},
          onChanged: onChanged,
        );

    testWidgets('opens sheet, selects option, and closes', (tester) async {
      String? selected = 'x';
      await openWidget(tester, (_) => buildFilter(null, (v) => selected = v));
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

      await tester.tap(find.text('Dificuldade'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Todos'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(find.text('Difícil'));
      await tester.pumpAndSettle();
      expect(selected, 'hard');
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('selected: shows label, checks option in sheet, clears on x', (
      tester,
    ) async {
      String? selected = 'hard';
      await openWidget(tester, (_) => buildFilter('hard', (v) => selected = v));
      expect(find.text('Dificuldade: Difícil'), findsOneWidget);
      final semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(TrailFilterChip),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.selected, isTrue);
      expect(semantics.properties.button, isTrue);

      await tester.tap(find.byTooltip('Remover filtro'));
      expect(selected, isNull);

      await tester.tap(find.text('Dificuldade: Difícil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
    });
  });

  testWidgets('completed trail: celebrating robot and orange button', (
    tester,
  ) async {
    await openWidget(
      tester,
      (context) => TextButton(
        onPressed: () => showCompletedTrailDialog(context, trails.last),
        child: const Text('a'),
      ),
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Trilha concluída!'), findsOneWidget);
    expect(find.text(trails.last.name), findsOneWidget);
    final robot = tester.widget<Image>(find.byType(Image));
    expect(
      (robot.image as AssetImage).assetName,
      'assets/images/papa_comemorando.png',
    );
    await tester.tap(find.text('Vamos lá!'));
    await tester.pumpAndSettle();
    expect(find.text('Trilha concluída!'), findsNothing);
  });

  group('confetti', () {
    const presets = {
      'node': ConfettiPreset.node,
      'cannons': ConfettiPreset.cannons,
      'rain': ConfettiPreset.rain,
      'unlock': ConfettiPreset.unlock,
      'sprinkle': ConfettiPreset.sprinkle,
    };

    test('piece count stays bounded', () {
      for (final p in presets.values) {
        expect(p.count * p.emitters.length, lessThanOrEqualTo(120));
      }
    });

    for (final MapEntry(key: name, value: preset) in presets.entries) {
      testWidgets('$name finishes cleanly and notifies once', (tester) async {
        var endCount = 0;
        await openWidget(
          tester,
          (_) => SizedBox.expand(
            child: ConfettiBurst(preset: preset, onEnd: () => endCount++),
          ),
        );
        await tester.pump(preset.duration ~/ 2);
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        expect(tester.takeException(), isNull);
        await tester.pump(preset.duration);
        await tester.pump();
        expect(endCount, 1);
        expect(tester.binding.transientCallbackCount, 0);
      });
    }

    testWidgets('reduced motion: skips animation and still invokes onEnd', (
      tester,
    ) async {
      var endCount = 0;
      await openWidget(
        tester,
        (_) => SizedBox.expand(
          child: ConfettiBurst(
            preset: ConfettiPreset.cannons,
            onEnd: () => endCount++,
          ),
        ),
        disableAnimations: true,
      );
      await tester.pump();
      expect(endCount, 1);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('disposing mid-animation stops cleanly without errors', (
      tester,
    ) async {
      var endCount = 0;
      await openWidget(
        tester,
        (_) => SizedBox.expand(
          child: ConfettiBurst(
            preset: ConfettiPreset.rain,
            onEnd: () => endCount++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
      expect(endCount, 0);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('unlocked trails', () {
    final unlocked = trails.skip(1).toList();

    testWidgets('unlocks one by one and leaves no running animations', (
      tester,
    ) async {
      await openWidget(
        tester,
        (_) => Center(child: EmblemsUnlocking(trails: unlocked)),
      );
      await tester.pump();
      // All locked at start.
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));

      // First unlocked with its own small burst.
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
      expect(find.byType(ConfettiBurst), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byType(ConfettiBurst), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion: appears already unlocked', (tester) async {
      await openWidget(
        tester,
        (_) => Center(child: EmblemsUnlocking(trails: unlocked)),
        disableAnimations: true,
      );
      await tester.pump();
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byType(ConfettiBurst), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  testWidgets('unlocked dialog with reduced motion: renders statically', (
    tester,
  ) async {
    await openWidget(
      tester,
      (context) => TextButton(
        onPressed: () => showUnlockedTrailsDialog(context),
        child: const Text('a'),
      ),
      disableAnimations: true,
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    expect(find.byType(ConfettiBurst), findsNothing);
    // Emblems already unlocked, no padlock.
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    // Only button ripple runs briefly; afterwards zero active tickers.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Novas trilhas liberadas!'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('completed trail dialog: rain finishes and exits tree', (
    tester,
  ) async {
    await openWidget(
      tester,
      (context) => TextButton(
        onPressed: () => showCompletedTrailDialog(context, trails.last),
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
