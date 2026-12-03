/// Detailed progress for a single problem: attempt history and per-question stats.
class ProblemProgressDetail {
  /// Student attempts ordered from oldest to newest.
  final List<AttemptRecord> attempts;

  /// All questions for the problem in quiz order, including unanswered ones.
  final List<QuestionStats> perQuestion;

  /// Question with the most errors (ties broken by lowest accuracy); null if none missed.
  final QuestionStats? mostMissedQuestion;

  const ProblemProgressDetail({
    required this.attempts,
    required this.perQuestion,
    required this.mostMissedQuestion,
  });
}

/// A single attempt in the problem history.
class AttemptRecord {
  /// 1-based attempt index (1 for first attempt, 2 for second, etc.).
  final int attemptNumber;

  /// Score from 0 to 100.
  final double score;

  /// Number of correct answers.
  final int correctCount;

  /// Total questions in the quiz.
  final int totalQuestions;

  /// Duration in seconds (0 if not recorded).
  final int timeSeconds;

  /// Local date and time when the attempt finished.
  final DateTime completedAt;

  const AttemptRecord({
    required this.attemptNumber,
    required this.score,
    required this.correctCount,
    required this.totalQuestions,
    required this.timeSeconds,
    required this.completedAt,
  });
}

/// Student performance on a single question aggregated across all attempts.
class QuestionStats {
  /// Question position in the quiz (`question_order`).
  final int questionOrder;

  /// Question statement.
  final String statement;

  /// Number of times answered.
  final int timesAnswered;

  /// Number of times answered correctly.
  final int timesCorrect;

  /// `timesCorrect / timesAnswered` from 0 to 1 (0 if never answered).
  final double accuracy;

  const QuestionStats({
    required this.questionOrder,
    required this.statement,
    required this.timesAnswered,
    required this.timesCorrect,
    required this.accuracy,
  });

  /// Number of times answered incorrectly.
  int get timesWrong => timesAnswered - timesCorrect;
}
