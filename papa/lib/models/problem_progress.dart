/// Student status on a problem.
enum ProgressStatus {
  notStarted('Não iniciado'),
  inProgress('Em andamento'),
  completed('Concluído');

  const ProgressStatus(this.label);

  /// Display text for the UI.
  final String label;
}

/// Mastery level for a problem, determined by the best score.
enum ProgressLevel {
  /// No attempts yet.
  none('Sem nota'),

  /// Best score below 70.
  practice('Praticar'),

  /// Best score from 70 up to below 100.
  good('Bom'),

  /// Best score equal to 100.
  mastered('Dominado');

  const ProgressLevel(this.label);

  /// Display text for the UI.
  final String label;
}

/// Student progress for a single problem (list item).
class ProblemProgress {
  /// Problem ID used to open the detail screen.
  final int problemId;

  /// Problem title.
  final String title;

  /// Short introductory sentence; empty if absent in the database.
  final String description;

  /// Database value: `'easy'`, `'medium'`, or `'hard'`.
  final String difficulty;

  /// Localized label: `'Fácil'`, `'Médio'`, or `'Difícil'`.
  final String difficultyLabel;

  /// Database value, e.g., `'ad_hoc'`.
  final String topic;

  /// Localized topic label, e.g., `'Ad hoc'`.
  final String topicLabel;

  /// Not started, in progress, or completed (use `status.label` in the UI).
  final ProgressStatus status;

  /// Best score (0..100); null if never attempted.
  final double? bestScore;

  /// Number of attempts made on this problem.
  final int attempts;

  /// Local date and time of the latest attempt; null if never attempted.
  final DateTime? lastAttemptAt;

  /// Correct (`true`) or wrong (`false`) answers in the latest attempt, in
  /// question order. Empty if never attempted; shorter than the quiz if lives
  /// ran out before completion.
  final List<bool> lastAttemptResults;

  /// Mastery level based on the best score (use `level.label` in the UI).
  final ProgressLevel level;

  const ProblemProgress({
    required this.problemId,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.difficultyLabel,
    required this.topic,
    required this.topicLabel,
    required this.status,
    required this.bestScore,
    required this.attempts,
    required this.lastAttemptAt,
    required this.lastAttemptResults,
    required this.level,
  });
}
