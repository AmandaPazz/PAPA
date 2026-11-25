/// Detalhe do progresso em um problema: histórico e desempenho por pergunta.
class ProblemProgressDetail {
  /// Tentativas do aluno, da mais antiga para a mais recente.
  final List<AttemptRecord> attempts;

  /// Todas as perguntas do problema, na ordem do quiz, mesmo as não respondidas.
  final List<QuestionStats> perQuestion;

  /// Pergunta com mais erros (no empate, a de menor acerto); nula se não errou.
  final QuestionStats? mostMissedQuestion;

  const ProblemProgressDetail({
    required this.attempts,
    required this.perQuestion,
    required this.mostMissedQuestion,
  });
}

/// Uma tentativa no histórico do problema.
class AttemptRecord {
  /// 1 para a primeira tentativa, 2 para a segunda...
  final int attemptNumber;

  /// Nota, de 0 a 100.
  final double score;

  /// Perguntas certas.
  final int correctCount;

  /// Perguntas do quiz.
  final int totalQuestions;

  /// Duração em segundos (0 se não foi registrada).
  final int timeSeconds;

  /// Data e hora local em que terminou.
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

/// Desempenho do aluno em uma pergunta, somando todas as tentativas.
class QuestionStats {
  /// Posição da pergunta no quiz (question_order).
  final int questionOrder;

  /// Enunciado.
  final String statement;

  /// Vezes em que foi respondida.
  final int timesAnswered;

  /// Vezes em que acertou.
  final int timesCorrect;

  /// timesCorrect / timesAnswered, de 0 a 1 (0 se nunca respondida).
  final double accuracy;

  const QuestionStats({
    required this.questionOrder,
    required this.statement,
    required this.timesAnswered,
    required this.timesCorrect,
    required this.accuracy,
  });

  /// Vezes em que errou.
  int get timesWrong => timesAnswered - timesCorrect;
}
