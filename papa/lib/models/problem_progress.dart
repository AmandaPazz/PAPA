/// Situação do aluno em um problema.
enum ProgressStatus {
  notStarted('Não iniciado'),
  inProgress('Em andamento'),
  completed('Concluído');

  const ProgressStatus(this.label);

  /// Texto pronto para a tela.
  final String label;
}

/// Nível de domínio de um problema, definido pela melhor nota.
enum ProgressLevel {
  /// Nenhuma tentativa ainda.
  none('Sem nota'),

  /// Melhor nota abaixo de 70.
  practice('Praticar'),

  /// Melhor nota de 70 até menos de 100.
  good('Bom'),

  /// Melhor nota igual a 100.
  mastered('Dominado');

  const ProgressLevel(this.label);

  /// Texto pronto para a tela.
  final String label;
}

/// Progresso do aluno em um problema (item da lista).
class ProblemProgress {
  /// Id do problema, para abrir a tela de detalhe.
  final int problemId;

  /// Título do problema.
  final String title;

  /// Frase curta que apresenta o problema; vazia se não houver no banco.
  final String description;

  /// Valor do banco: 'easy', 'medium' ou 'hard'.
  final String difficulty;

  /// 'Fácil', 'Médio' ou 'Difícil'.
  final String difficultyLabel;

  /// Valor do banco, ex.: 'ad_hoc'.
  final String topic;

  /// Texto para a tela, ex.: 'Ad hoc'.
  final String topicLabel;

  /// Não iniciado, em andamento ou concluído (use status.label na tela).
  final ProgressStatus status;

  /// Melhor nota (0..100); nula se nunca tentou.
  final double? bestScore;

  /// Tentativas feitas nesse problema.
  final int attempts;

  /// Data e hora local da última tentativa; nula se nunca tentou.
  final DateTime? lastAttemptAt;

  /// Acerto (true) ou erro (false) na última tentativa, na ordem das perguntas.
  /// Vazia se nunca tentou; menor que o quiz se as vidas acabaram antes do fim.
  final List<bool> lastAttemptResults;

  /// Nível de domínio pela melhor nota (use level.label na tela).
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
