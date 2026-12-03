import 'activity.dart';
import 'problem_progress.dart';

/// Aggregated student progress summary used by the progress screens.
///
/// Fractions for animating arcs and bars are in `0..1`; scores are in `0..100`.
/// No numeric field is ever `NaN` or infinite, even with zero attempts.
class ProgressSummary {
  /// Total number of registered problems in the track.
  final int totalProblems;

  /// Number of problems completed (quiz finished with remaining lives).
  final int completedProblems;

  /// `completedProblems / totalProblems`, from 0 to 1 (semicircle gauge).
  final double completionRate;

  /// Average of best scores (`0..100`) across attempted problems only.
  final double averageBestScore;

  /// Correct answers divided by total answers (`0..1`) across all attempts.
  final double accuracy;

  /// Total answers submitted across all attempts (repeated questions count each time).
  final int answeredQuestions;

  /// Total number of those answers that were correct.
  final int correctAnswers;

  /// Total saved attempts, including retries of the same problem.
  final int totalAttempts;

  /// Sum of durations across all attempts, in seconds.
  final int totalTimeSeconds;

  /// Sum of durations for today's attempts (local calendar day), in seconds.
  final int todayTimeSeconds;

  /// Consecutive days with at least one attempt, ending today or yesterday (0 if broken).
  final int currentStreakDays;

  /// Longest consecutive-day streak achieved by the student.
  final int bestStreakDays;

  /// Always 3 items, ordered: easy, medium, hard.
  final List<DifficultyProgress> byDifficulty;

  /// One item per topic present in `problems` (radar axes), in consistent order.
  /// Fewer than 3 topics cannot form a radar chart.
  final List<TopicProgress> byTopic;

  /// Always the 5 skill-map areas, in consistent order. An area with `total == 0`
  /// has no registered problems and is rendered muted.
  final List<SkillArea> byArea;

  /// All attempts ordered from oldest to newest (timeline chart).
  final List<ScorePoint> scoreTimeline;

  /// All problems including unstarted ones, ordered by status and difficulty.
  final List<ProblemProgress> problems;

  /// Computed highlights for summary cards (e.g., strongest area).
  final ProgressHighlights highlights;

  const ProgressSummary({
    required this.totalProblems,
    required this.completedProblems,
    required this.completionRate,
    required this.averageBestScore,
    required this.accuracy,
    required this.answeredQuestions,
    required this.correctAnswers,
    required this.totalAttempts,
    required this.totalTimeSeconds,
    required this.todayTimeSeconds,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.byDifficulty,
    required this.byTopic,
    required this.byArea,
    required this.scoreTimeline,
    required this.problems,
    required this.highlights,
  });

  /// Problems already attempted, ordered from most recent to oldest.
  List<ProblemProgress> get answeredProblems =>
      problems.where((p) => p.lastAttemptAt != null).toList()
        ..sort((a, b) => b.lastAttemptAt!.compareTo(a.lastAttemptAt!));

  /// Latest attempt score minus first attempt score (0..100); null when fewer
  /// than 2 attempts exist. Uses rounded values matching the displayed 0..10
  /// scale so the math stays consistent with the UI.
  double? get scoreEvolution => scoreTimeline.length < 2
      ? null
      : scoreTimeline.last.score.roundToDouble() -
            scoreTimeline.first.score.roundToDouble();

  /// Study calendar for any month (only year and month of [month] are used).
  MonthActivity activityOf(DateTime month) => MonthActivity.of(
    month,
    scoreTimeline.map((p) => (date: p.date, seconds: p.timeSeconds)),
  );
}

/// Progress breakdown for a single difficulty level.
class DifficultyProgress {
  /// Database key: `'easy'`, `'medium'`, or `'hard'`.
  final String key;

  /// Localized label: `'Fácil'`, `'Médio'`, or `'Difícil'`.
  final String label;

  /// Total problems in this difficulty.
  final int total;

  /// Completed problems in this difficulty.
  final int completed;

  /// `completed / total`, from 0 to 1 (0 if there are no problems).
  final double completionRate;

  /// Average best score (`0..100`) of attempted problems; 0 if none attempted.
  final double averageScore;

  const DifficultyProgress({
    required this.key,
    required this.label,
    required this.total,
    required this.completed,
    required this.completionRate,
    required this.averageScore,
  });
}

/// Progress within a single topic (one radar axis).
class TopicProgress {
  /// Database key, e.g., `'complete_search'`.
  final String key;

  /// Display label, e.g., `'Busca completa'`.
  final String label;

  /// Total problems in this topic.
  final int total;

  /// Attempted problems. When 0, `averageScore == 0` indicates no data.
  final int attempted;

  /// Completed problems in this topic.
  final int completed;

  /// Average best score (`0..100`) of attempted problems; 0 if none attempted.
  final double averageScore;

  /// `averageScore / 100`, from 0 to 1.
  final double normalized;

  /// Correct answers / submitted answers in this topic (`0..1`, 0 if none).
  final double accuracy;

  const TopicProgress({
    required this.key,
    required this.label,
    required this.total,
    required this.attempted,
    required this.completed,
    required this.averageScore,
    required this.normalized,
    required this.accuracy,
  });
}

/// A skill-map area representing a fixed group of topics.
class SkillArea {
  /// Stable identifier, e.g., `'brute_force'` (determines area color).
  final String key;

  /// Display label, e.g., `'Força bruta'`.
  final String label;

  /// Problems registered in this area; 0 means no content (muted on radar).
  final int total;

  /// Problems attempted in this area; 0 means unrated.
  final int attempted;

  /// Correct / submitted answers in this area (`0..1`, 0 if none). Used as
  /// radial distance on the radar and bar fill in the list.
  final double accuracy;

  /// Total submitted answers in this area across all attempts.
  final int answered;

  /// Number of those answers that were correct.
  final int correct;

  /// Topics belonging to this area that exist in `problems`.
  final List<TopicProgress> topics;

  const SkillArea({
    required this.key,
    required this.label,
    required this.total,
    required this.attempted,
    required this.accuracy,
    required this.answered,
    required this.correct,
    required this.topics,
  });
}

/// A single point on the score timeline chart representing one attempt.
class ScorePoint {
  /// Local date and time of the attempt.
  final DateTime date;

  /// Attempted problem ID.
  final int problemId;

  /// Problem title (shown in tooltips).
  final String title;

  /// Attempt score from 0 to 100.
  final double score;

  /// Attempt duration in seconds (0 if not recorded).
  final int timeSeconds;

  /// Correct answers in the attempt.
  final int correctCount;

  /// Total questions in the quiz, including unanswered ones.
  final int totalQuestions;

  const ScorePoint({
    required this.date,
    required this.problemId,
    required this.title,
    required this.score,
    required this.timeSeconds,
    required this.correctCount,
    required this.totalQuestions,
  });
}

/// Highlights computed from student performance. All fields are null without attempts.
class ProgressHighlights {
  /// Attempted topic with the highest average score.
  final TopicProgress? strongestTopic;

  /// Attempted topic with the lowest average score. When only one topic has
  /// been attempted, this matches [strongestTopic] and only one card is shown.
  final TopicProgress? weakestTopic;

  /// Area with the highest accuracy; null when no attempts exist.
  final SkillArea? strongestArea;

  /// Area with the lowest accuracy; null when fewer than 2 areas were attempted.
  final SkillArea? weakestArea;

  /// Easiest unstarted problem in the weakest topic; otherwise the attempted
  /// problem with the lowest score.
  final ProblemProgress? suggestedNextProblem;

  const ProgressHighlights({
    required this.strongestTopic,
    required this.weakestTopic,
    required this.strongestArea,
    required this.weakestArea,
    required this.suggestedNextProblem,
  });
}
