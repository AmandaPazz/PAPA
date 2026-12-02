import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/question.dart';
import 'progress_signal.dart';

/// Student answer to a single question, recorded during a quiz session.
class QuestionAnswer {
  final int questionId;
  final int selectedOption;
  final bool isCorrect;

  const QuestionAnswer({
    required this.questionId,
    required this.selectedOption,
    required this.isCorrect,
  });
}

/// Thrown when there is no authenticated user to save an attempt.
class UnauthenticatedUserException implements Exception {
  const UnauthenticatedUserException();
}

/// Summary of what was persisted to the database at the end of a quiz.
class SavedQuizResult {
  final int attemptNumber;
  final double bestScore;

  const SavedQuizResult({required this.attemptNumber, required this.bestScore});
}

/// Centralizes database access used by the quiz flow.
class QuizService {
  final SupabaseClient _client;

  QuizService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  /// Fetches questions for a problem ordered by `question_order`.
  Future<List<Question>> fetchQuestions(int problemId) async {
    final response = await _client
        .from('questions')
        .select()
        .eq('problem_id', problemId)
        .order('question_order', ascending: true);

    return response.map(Question.fromMap).toList();
  }

  /// Fetches the full problem summary text.
  Future<String> fetchSummary(int problemId) async {
    final row = await _client
        .from('problems')
        .select('summary')
        .eq('id', problemId)
        .single();
    return row['summary'] as String;
  }

  /// Fetches the next available problem ID in the track after [currentProblemId].
  Future<int?> fetchNextProblemId(int currentProblemId) async {
    final response = await _client
        .from('problems')
        .select('id')
        .gt('id', currentProblemId)
        .order('id', ascending: true)
        .limit(1);

    if (response.isNotEmpty) {
      return (response.first['id'] as num).toInt();
    }
    return null;
  }

  /// Saves the complete attempt: `problem_attempts`, `question_attempts`, and
  /// consolidated progress in `problem_progression`.
  Future<SavedQuizResult> saveAttempt({
    required int problemId,
    required List<QuestionAnswer> answers,
    required int timeSeconds,
    int? totalQuestions,
    bool completed = true,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const UnauthenticatedUserException();

    final total = totalQuestions ?? answers.length;
    final correctCount = answers.where((r) => r.isCorrect).length;
    // Matches database `score_percentage` calculation (2 decimal places)
    final score = total == 0
        ? 0.0
        : double.parse((correctCount / total * 100).toStringAsFixed(2));

    // 1. Attempt number = previous attempts by this student on this problem + 1
    final previousCount = await _client
        .from('problem_attempts')
        .count(CountOption.exact)
        .eq('user_id', user.id)
        .eq('problem_id', problemId);
    final attemptNumber = previousCount + 1;

    // 2. Insert attempt row (`score_percentage` is computed by the database)
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final attempt = await _client
        .from('problem_attempts')
        .insert({
          'user_id': user.id,
          'problem_id': problemId,
          'attempt_number': attemptNumber,
          'correct_count': correctCount,
          'total_questions': total,
          'time_seconds': timeSeconds,
          'completed_at': nowIso,
        })
        .select('id')
        .single();
    final attemptId = (attempt['id'] as num).toInt();

    // 3. Insert one row per answered question
    if (answers.isNotEmpty) {
      await _client
          .from('question_attempts')
          .insert(
            answers
                .map(
                  (r) => {
                    'attempt_id': attemptId,
                    'question_id': r.questionId,
                    'selected_option': r.selectedOption,
                    'is_correct': r.isCorrect,
                  },
                )
                .toList(),
          );
    }

    // 4. Upsert consolidated progression: keep best score and increment attempts
    final previousProgression = await _client
        .from('problem_progression')
        .select('status, best_score, total_attempts')
        .eq('user_id', user.id)
        .eq('problem_id', problemId)
        .maybeSingle();

    final previousStatus = previousProgression?['status'] as String?;
    final previousBest = _toDouble(previousProgression?['best_score']);
    final previousTotal =
        (previousProgression?['total_attempts'] as num?)?.toInt() ?? 0;
    final bestScore = max(previousBest, score);
    final nextStatus = (completed || previousStatus == 'completed')
        ? 'completed'
        : 'in_progress';

    await _client.from('problem_progression').upsert({
      'user_id': user.id,
      'problem_id': problemId,
      'status': nextStatus,
      'best_score': bestScore,
      'total_attempts': previousTotal + 1,
      'updated_at': nowIso,
    }, onConflict: 'user_id,problem_id');

    // 5. Notify progress screens that new data is available
    progressSignal.value++;

    return SavedQuizResult(attemptNumber: attemptNumber, bestScore: bestScore);
  }

  /// Numeric columns may arrive as either `num` or `String` depending on driver.
  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}
