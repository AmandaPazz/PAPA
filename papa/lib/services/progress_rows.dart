// Raw database row parsers used by ProgressCalculator.

/// Attempt row parsed from the database with typed fields and local timestamps.
class AttemptRow {
  final int id;
  final int attemptNumber;
  final int correctCount;
  final int totalQuestions;
  final double score;
  final int timeSeconds;
  final DateTime date;

  /// Question answers ordered by question order.
  final List<AnswerRow> answers;

  const AttemptRow({
    required this.id,
    required this.attemptNumber,
    required this.correctCount,
    required this.totalQuestions,
    required this.score,
    required this.timeSeconds,
    required this.date,
    required this.answers,
  });

  factory AttemptRow.fromMap(Map<String, dynamic> map) {
    final answers = parseRows(map['question_attempts'])
        .map(AnswerRow.fromMap)
        .toList();
    answers.sort((a, b) {
      final order = a.order.compareTo(b.order);
      return order != 0 ? order : a.questionId.compareTo(b.questionId);
    });

    return AttemptRow(
      id: parseInt(map['id']),
      attemptNumber: parseInt(map['attempt_number']),
      correctCount: parseInt(map['correct_count']),
      totalQuestions: parseInt(map['total_questions']),
      // Null in database when an attempt has 0 questions
      score: parseDouble(map['score_percentage']),
      timeSeconds: parseInt(map['time_seconds']),
      date:
          parseDate(map['completed_at']) ??
          parseDate(map['created_at']) ??
          (throw FormatException('Attempt ${map['id']} missing timestamp')),
      answers: answers,
    );
  }

  /// Comparator ordering attempts from oldest to newest.
  static int byDate(AttemptRow a, AttemptRow b) {
    final cmp = a.date.compareTo(b.date);
    return cmp != 0 ? cmp : a.id.compareTo(b.id);
  }
}

/// Answer to a single question within an attempt.
class AnswerRow {
  final int questionId;
  final int order;
  final bool isCorrect;

  const AnswerRow({
    required this.questionId,
    required this.order,
    required this.isCorrect,
  });

  factory AnswerRow.fromMap(Map<String, dynamic> map) {
    final question = map['questions'] as Map<String, dynamic>?;
    return AnswerRow(
      questionId: parseInt(map['question_id']),
      order: parseInt(question?['question_order']),
      isCorrect: map['is_correct'] == true,
    );
  }
}

/// Casts a nested Supabase list response, returning empty if null.
List<Map<String, dynamic>> parseRows(dynamic value) =>
    (value as List? ?? const []).cast<Map<String, dynamic>>().toList();

int parseInt(dynamic value) => parseDouble(value).toInt();

/// Numeric columns may arrive as either `num` or `String` depending on driver.
double parseDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

/// `timestamp` columns store UTC without an explicit offset; appending `'Z'`
/// prevents Dart from interpreting them as local time near midnight.
DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  final parsed = DateTime.tryParse(text);
  if (parsed == null || parsed.isUtc) return parsed?.toLocal();
  return DateTime.tryParse('${text}Z')?.toLocal();
}
