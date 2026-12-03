import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/controllers/progress_controller.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress_detail.dart';
import 'package:papa/models/profile_data.dart';
import 'package:papa/services/progress_service.dart';
import 'package:papa/services/progress_signal.dart';
import 'package:papa/services/quiz_service.dart';

/// Fake service where each profile fetch stays pending until completed by the test.
class FakeProgressService implements ProgressService {
  final requests = <Completer<ProfileData>>[];

  @override
  Future<ProfileData> fetchProfile() {
    requests.add(Completer());
    return requests.last.future;
  }

  @override
  Future<ProblemProgressDetail> fetchDetail(int problemId) async =>
      ProgressMock.buildDetail(problemId);

  bool failGoalSave = false;

  @override
  Future<void> saveDailyGoal(int minutes) async {
    if (failGoalSave) throw Exception('sem internet');
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  late FakeProgressService service;
  late ProgressController controller;

  setUp(() {
    service = FakeProgressService();
    controller = ProgressController(service: service);
  });

  test('load shows loading state then data, only once', () async {
    final loading = controller.load();
    expect(controller.isLoading, isTrue);
    await controller.load(); // already loading: does not fetch again

    service.requests.single.complete(ProgressMock.buildProfile());
    await loading;
    expect(controller.isLoading, isFalse);
    expect(controller.summary!.totalProblems, 18);

    await controller.load(); // already has data: does not fetch again
    expect(service.requests, hasLength(1));
    controller.dispose();
  });

  test('quiz signal reloads without clearing existing data', () async {
    final loading = controller.load();
    service.requests.single.complete(ProgressMock.buildProfile());
    await loading;

    progressSignal.value++;
    expect(service.requests, hasLength(2));
    expect(controller.isLoading, isTrue);
    expect(controller.profile, isNotNull);

    final updated = ProgressMock.buildProfile();
    service.requests.last.complete(updated);
    await pumpEventQueue();
    expect(controller.profile, same(updated));
    controller.dispose();
  });

  test('stale response from an older request is ignored', () async {
    final older = ProgressMock.buildProfile();
    final newer = ProgressMock.buildProfile();
    controller.load();
    progressSignal.value++;

    service.requests[1].complete(newer);
    await pumpEventQueue();
    service.requests[0].complete(older);
    await pumpEventQueue();
    expect(controller.profile, same(newer));
    controller.dispose();
  });

  test('failure preserves data; unauthenticated error clears it', () async {
    final loading = controller.load();
    service.requests.last.complete(ProgressMock.buildProfile());
    await loading;

    final failed = controller.refresh();
    service.requests.last.completeError(Exception('sem internet'));
    await failed;
    expect(controller.errorMessage, isNotNull);
    expect(controller.profile, isNotNull);

    final signedOut = controller.refresh();
    service.requests.last.completeError(const UnauthenticatedUserException());
    await signedOut;
    expect(controller.errorMessage, contains('Entre na sua conta'));
    expect(controller.profile, isNull);
    controller.dispose();
  });

  test('daily goal uses account value, updates optimistically, survives failure', () async {
    expect(controller.dailyGoalMinutes, 15); // default before loading
    final loading = controller.load();
    service.requests.last.complete(ProgressMock.buildProfile());
    await loading;
    expect(controller.dailyGoalMinutes, 20);

    expect(await controller.setDailyGoal(5), isTrue);
    expect(controller.dailyGoalMinutes, 5);

    service.failGoalSave = true;
    expect(await controller.setDailyGoal(30), isFalse);
    expect(controller.dailyGoalMinutes, 30);

    // Refreshing does not revert the choice made in this session.
    final refreshing = controller.refresh();
    service.requests.last.complete(ProgressMock.buildProfile());
    await refreshing;
    expect(controller.dailyGoalMinutes, 30);
    controller.dispose();
  });

  test('signOut clears profile and resets session daily goal', () async {
    await controller.setDailyGoal(30);
    final signOutFuture = controller.signOut();
    await pumpEventQueue();
    service.requests.last.completeError(const UnauthenticatedUserException());
    await signOutFuture;
    expect(controller.isSignedOut, isTrue);
    expect(controller.profile, isNull);
    expect(controller.dailyGoalMinutes, 15);
    controller.dispose();
  });

  test('after dispose, ignores signals and notifications', () async {
    controller.load();
    controller.dispose();
    progressSignal.value++;
    service.requests.single.complete(ProgressMock.buildProfile());
    await pumpEventQueue();
    expect(service.requests, hasLength(1));
  });
}
