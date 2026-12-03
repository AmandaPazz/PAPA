import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import 'progress_calculator.dart';
import 'quiz_service.dart' show UnauthenticatedUserException;

/// Fetches profile and progress data for the authenticated student from Supabase.
/// All metric computations live in [ProgressCalculator].
class ProgressService {
  static const _timeout = Duration(seconds: 10);

  static const _attemptsSelect =
      'problem_attempts(id, attempt_number, correct_count, total_questions, '
      'score_percentage, time_seconds, completed_at, created_at, '
      'question_attempts(question_id, is_correct, questions(question_order)))';

  final SupabaseClient? _providedClient;

  // Access Supabase lazily on demand so screen initialization does not crash if
  // app startup failed.
  SupabaseClient get _client => _providedClient ?? Supabase.instance.client;

  ProgressService({SupabaseClient? client}) : _providedClient = client;

  /// Fetches profile with full progress summary: one query for problems (with
  /// nested progression and attempts) and one parallel query for the user row.
  Future<ProfileData> fetchProfile() async {
    final user = _requireUser();

    // User row lookup never throws, so it can run in parallel
    final userLookup = _fetchUserRow(user.id);
    final problems = await _client
        .from('problems')
        .select(
          'id, title, topic, difficulty, description, '
          'problem_progression(status, best_score), $_attemptsSelect',
        )
        .eq('problem_progression.user_id', user.id)
        .eq('problem_attempts.user_id', user.id)
        .timeout(_timeout);

    return ProgressCalculator.buildProfile(
      problems: problems,
      now: DateTime.now(),
      userRow: await userLookup,
      metadata: user.userMetadata,
      email: user.email,
      createdAt: user.createdAt,
    );
  }

  /// Fetches attempt history and per-question performance for one problem.
  Future<ProblemProgressDetail> fetchDetail(int problemId) async {
    final user = _requireUser();

    final problem = await _client
        .from('problems')
        .select('questions(id, question_order, statement), $_attemptsSelect')
        .eq('id', problemId)
        .eq('problem_attempts.user_id', user.id)
        .single()
        .timeout(_timeout);

    return ProgressCalculator.buildDetail(problem);
  }

  /// Stores the daily study goal in auth user metadata without a dedicated table.
  Future<void> saveDailyGoal(int minutes) async {
    _requireUser();
    await _client.auth
        .updateUser(UserAttributes(data: {'daily_goal_minutes': minutes}))
        .timeout(_timeout);
  }

  /// Signs out the current student session.
  Future<void> signOut() => _client.auth.signOut().timeout(_timeout);

  /// If `users` RLS blocks reading, returns null and falls back to auth metadata
  /// so progress screens still load.
  Future<Map<String, dynamic>?> _fetchUserRow(String id) async {
    try {
      return await _client
          .from('users')
          .select('name, username, created_at')
          .eq('id', id)
          .maybeSingle()
          .timeout(_timeout);
    } catch (error) {
      debugPrint('Unable to read public.users row: $error');
      return null;
    }
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) throw const UnauthenticatedUserException();
    return user;
  }
}
