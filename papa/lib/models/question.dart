import 'dart:convert';

/// Represents a quiz question for a problem (from the `questions` table).
class Question {
  final int id;
  final int problemId;
  final int order;
  final String statement;

  /// List containing the 4 alternative texts (A, B, C, D).
  final List<String> alternatives;

  /// Zero-based index of the correct alternative (0..3), not the letter.
  final int correct;
  final String explanation;

  /// Optional hint text; may be null in the database.
  final String? hint;

  const Question({
    required this.id,
    required this.problemId,
    required this.order,
    required this.statement,
    required this.alternatives,
    required this.correct,
    required this.explanation,
    this.hint,
  });

  /// Builds a [Question] from a raw Supabase row.
  factory Question.fromMap(Map<String, dynamic> map) {
    // jsonb usually arrives as a List; accept JSON string as a fallback.
    final raw = map['alternatives'];
    final list = raw is String ? jsonDecode(raw) as List : raw as List;

    return Question(
      id: (map['id'] as num).toInt(),
      problemId: (map['problem_id'] as num).toInt(),
      order: (map['question_order'] as num).toInt(),
      statement: map['statement'] as String,
      alternatives: list.map((item) => item.toString()).toList(),
      correct: (map['correct'] as num).toInt(),
      explanation: map['explanation'] as String,
      hint: map['hint'] as String?,
    );
  }

  /// Whether this question has a non-empty hint to display.
  bool get hasHint => hint != null && hint!.trim().isNotEmpty;
}
