import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../services/progress_service.dart';
import '../services/quiz_service.dart' show UnauthenticatedUserException;
import 'progress_mock.dart';

/// Mock progress service for previewing screens without login or network:
/// `ProgressController(service: ProgressServiceMock())`.
class ProgressServiceMock implements ProgressService {
  final MockScenario scenario;
  bool _signedOut = false;

  ProgressServiceMock({this.scenario = MockScenario.standard});

  @override
  Future<ProfileData> fetchProfile() async {
    if (_signedOut) throw const UnauthenticatedUserException();
    return ProgressMock.buildProfile(scenario: scenario);
  }

  @override
  Future<ProblemProgressDetail> fetchDetail(int problemId) async =>
      ProgressMock.buildDetail(problemId, scenario: scenario);

  @override
  Future<void> saveDailyGoal(int minutes) async {}

  @override
  Future<void> signOut() async => _signedOut = true;
}
