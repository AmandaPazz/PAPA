import 'package:flutter/foundation.dart';

import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import '../services/progress_calculator.dart';
import '../services/progress_service.dart';
import '../services/progress_signal.dart';
import '../services/quiz_service.dart' show UnauthenticatedUserException;

/// State controller for profile and progress screens. Automatically reloads when
/// the quiz saves an attempt ([progressSignal]). Call [dispose] when closed.
class ProgressController extends ChangeNotifier {
  final ProgressService _service;

  ProfileData? _profile;
  bool _isLoading = false;
  String? _errorMessage;
  int _currentRequest = 0;
  bool _disposed = false;
  bool _isSignedOut = false;
  int? _sessionGoal;

  ProgressController({ProgressService? service})
    : _service = service ?? ProgressService() {
    progressSignal.addListener(refresh);
  }

  /// Loaded profile data; null until the first fetch finishes. During refresh,
  /// previous data stays available so charts can animate smoothly.
  ProfileData? get profile => _profile;

  /// Shortcut to the progress summary.
  ProgressSummary? get summary => _profile?.summary;

  /// Whether a fetch is currently in flight.
  bool get isLoading => _isLoading;

  /// User-ready error message; null on success.
  String? get errorMessage => _errorMessage;

  /// Whether no student is currently authenticated.
  bool get isSignedOut => _isSignedOut;

  /// Daily goal in minutes. Updates immediately on selection even before
  /// persistence completes.
  int get dailyGoalMinutes =>
      _sessionGoal ??
      _profile?.dailyGoalMinutes ??
      ProgressCalculator.defaultDailyGoal;

  /// Updates the daily goal. Returns `false` if remote persistence failed (in
  /// which case the choice lasts only for the current session).
  Future<bool> setDailyGoal(int minutes) async {
    _sessionGoal = minutes;
    notifyListeners();
    try {
      await _service.saveDailyGoal(minutes);
      return true;
    } catch (e) {
      debugPrint('Failed to save daily goal: $e');
      return false;
    }
  }

  /// Signs out of the account and refreshes state ([isSignedOut]).
  Future<void> signOut() async {
    try {
      await _service.signOut();
    } catch (e) {
      // Offline sign-out still clears local session; refresh confirms state
      debugPrint('Error signing out: $e');
    }
    if (!_disposed) await refresh();
  }

  /// Loads data only if not already fetched (for `initState`).
  Future<void> load() async {
    if (_profile != null || _isLoading) return;
    await refresh();
  }

  /// Re-fetches all profile and progress data (pull-to-refresh or retry).
  Future<void> refresh() async {
    final requestId = ++_currentRequest;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    ProfileData? fetchedProfile;
    String? error;
    var signedOut = false;
    try {
      fetchedProfile = await _service.fetchProfile();
    } on UnauthenticatedUserException {
      // Clear stale profile when no student is signed in
      signedOut = true;
      error = 'Entre na sua conta para ver seu progresso.';
    } catch (e) {
      debugPrint('Failed to load progress: $e');
      error = 'Não foi possível carregar seu progresso.';
      fetchedProfile = _profile;
    }

    // Ignore stale responses if disposed or superseded by a newer request
    if (_disposed || requestId != _currentRequest) return;
    _profile = fetchedProfile;
    _isSignedOut = signedOut;
    if (signedOut) _sessionGoal = null;
    _errorMessage = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Fetches detailed attempt history for [problemId]. Rethrows on failure.
  Future<ProblemProgressDetail> loadDetail(int problemId) =>
      _service.fetchDetail(problemId);

  @override
  void dispose() {
    _disposed = true;
    progressSignal.removeListener(refresh);
    super.dispose();
  }
}
