import 'dart:convert';

/// Representa uma pergunta do quiz de um problema (tabela "questions").
class Question {
  final int id;
  final int problemId;
  final int order;
  final String statement;

  /// Lista com os 4 textos das alternativas (A, B, C, D).
  final List<String> alternatives;

  /// Índice da alternativa correta (0 a 3), não a letra.
  final int correct;
  final String explanation;

  /// Dica opcional: pode vir nula do banco.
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

  /// Monta a pergunta a partir de uma linha devolvida pelo Supabase.
  factory Question.fromMap(Map<String, dynamic> map) {
    // O jsonb normalmente chega como lista; por garantia, aceitamos texto JSON.
    final bruto = map['alternatives'];
    final lista = bruto is String ? jsonDecode(bruto) as List : bruto as List;

    return Question(
      id: (map['id'] as num).toInt(),
      problemId: (map['problem_id'] as num).toInt(),
      order: (map['question_order'] as num).toInt(),
      statement: map['statement'] as String,
      alternatives: lista.map((item) => item.toString()).toList(),
      correct: (map['correct'] as num).toInt(),
      explanation: map['explanation'] as String,
      hint: map['hint'] as String?,
    );
  }

  /// Indica se existe uma dica com texto para mostrar.
  bool get temDica => hint != null && hint!.trim().isNotEmpty;
}
