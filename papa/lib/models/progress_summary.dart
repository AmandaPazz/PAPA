import 'activity.dart';
import 'problem_progress.dart';

/// Resumo do progresso do aluno: tudo que a tela de progresso precisa.
///
/// Frações para animar arcos e barras vêm em 0..1; notas vêm em 0..100.
/// Nenhum número é NaN ou infinito, nem para um aluno sem tentativas.
class ProgressSummary {
  /// Quantidade de problemas cadastrados na trilha.
  final int totalProblems;

  /// Quantos deles o aluno concluiu (terminou o quiz com vidas).
  final int completedProblems;

  /// completedProblems / totalProblems, de 0 a 1 (arco semicircular).
  final double completionRate;

  /// Média das melhores notas (0..100), só dos problemas já tentados.
  final double averageBestScore;

  /// Respostas certas / respostas dadas, de 0 a 1, em todas as tentativas.
  final double accuracy;

  /// Respostas dadas em todas as tentativas (a mesma pergunta conta de novo a
  /// cada tentativa).
  final int answeredQuestions;

  /// Quantas dessas respostas estavam certas.
  final int correctAnswers;

  /// Total de tentativas salvas, contando repetições do mesmo problema.
  final int totalAttempts;

  /// Soma do tempo de todas as tentativas, em segundos.
  final int totalTimeSeconds;

  /// Soma do tempo das tentativas de hoje (dia local), em segundos.
  final int todayTimeSeconds;

  /// Dias seguidos com tentativa, terminando hoje ou ontem (0 se quebrou).
  final int currentStreakDays;

  /// Maior sequência de dias seguidos que o aluno já fez.
  final int bestStreakDays;

  /// Sempre 3 itens, na ordem: fácil, médio, difícil.
  final List<DifficultyProgress> byDifficulty;

  /// Um item por tópico que existe em problems (eixos do radar), sempre na
  /// mesma ordem. Com menos de 3 tópicos não dá para desenhar um radar.
  final List<TopicProgress> byTopic;

  /// Sempre as 5 áreas do mapa de habilidades, na mesma ordem. Área com
  /// total 0 não tem problemas cadastrados (desenhe apagada).
  final List<SkillArea> byArea;

  /// Todas as tentativas, da mais antiga para a mais recente (linha do tempo).
  final List<ScorePoint> scoreTimeline;

  /// Todos os problemas, inclusive os não iniciados. Ordenados por status
  /// (não iniciado, em andamento, concluído) e depois por dificuldade.
  final List<ProblemProgress> problems;

  /// Destaques para cartões do tipo "seu ponto forte".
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

  /// Problemas já respondidos, do mais recente ao mais antigo.
  List<ProblemProgress> get answeredProblems =>
      problems.where((p) => p.lastAttemptAt != null).toList()
        ..sort((a, b) => b.lastAttemptAt!.compareTo(a.lastAttemptAt!));

  /// Nota da última tentativa menos a da primeira, em pontos de 0 a 100; nula
  /// com menos de 2 tentativas. Usa as notas arredondadas como aparecem na tela
  /// (uma casa, de 0 a 10), para a conta fechar com os valores mostrados.
  double? get scoreEvolution => scoreTimeline.length < 2
      ? null
      : scoreTimeline.last.score.roundToDouble() -
            scoreTimeline.first.score.roundToDouble();

  /// Calendário de estudo de qualquer mês (basta o ano e o mês de [month]).
  MonthActivity activityOf(DateTime month) => MonthActivity.of(
    month,
    scoreTimeline.map((p) => (date: p.date, seconds: p.timeSeconds)),
  );
}

/// Progresso dentro de uma dificuldade.
class DifficultyProgress {
  /// Valor do banco: 'easy', 'medium' ou 'hard'.
  final String key;

  /// 'Fácil', 'Médio' ou 'Difícil'.
  final String label;

  /// Problemas cadastrados nessa dificuldade.
  final int total;

  /// Problemas concluídos nessa dificuldade.
  final int completed;

  /// completed / total, de 0 a 1 (0 se não houver problemas).
  final double completionRate;

  /// Média das melhores notas (0..100) dos problemas tentados; 0 se nenhum.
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

/// Progresso dentro de um tópico (um eixo do radar).
class TopicProgress {
  /// Valor do banco, ex.: 'complete_search'.
  final String key;

  /// Texto para a tela, ex.: 'Busca completa'.
  final String label;

  /// Problemas cadastrados nesse tópico.
  final int total;

  /// Problemas já tentados. Se for 0, averageScore 0 quer dizer "sem dados".
  final int attempted;

  /// Problemas concluídos nesse tópico.
  final int completed;

  /// Média das melhores notas (0..100) dos problemas tentados; 0 se nenhum.
  final double averageScore;

  /// averageScore / 100, de 0 a 1.
  final double normalized;

  /// Respostas certas / respostas dadas no tópico, de 0 a 1 (0 se nenhuma).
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

/// Uma área do mapa de habilidades: um grupo fixo de tópicos.
class SkillArea {
  /// Identificador estável, ex.: 'brute_force' (define a cor da área).
  final String key;

  /// Texto para a tela, ex.: 'Força bruta'.
  final String label;

  /// Problemas cadastrados na área; 0 = área sem conteúdo (apagada no radar).
  final int total;

  /// Problemas já tentados na área; 0 = "sem notas".
  final int attempted;

  /// Respostas certas / respostas dadas na área, de 0 a 1 (0 se nenhuma). É a
  /// distância do centro no radar e o valor da barra na lista.
  final double accuracy;

  /// Respostas dadas na área, somando todas as tentativas.
  final int answered;

  /// Quantas dessas respostas estavam certas.
  final int correct;

  /// Tópicos da área que existem em problems (barras ao tocar na área).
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

/// Um ponto do gráfico de linha: uma tentativa.
class ScorePoint {
  /// Data e hora local da tentativa.
  final DateTime date;

  /// Id do problema tentado.
  final int problemId;

  /// Título do problema (para tooltip).
  final String title;

  /// Nota da tentativa, de 0 a 100.
  final double score;

  /// Duração da tentativa, em segundos (0 se não foi registrada).
  final int timeSeconds;

  /// Perguntas certas na tentativa.
  final int correctCount;

  /// Perguntas do quiz, inclusive as que não foram respondidas.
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

/// Destaques calculados a partir do desempenho. Tudo nulo sem tentativas.
class ProgressHighlights {
  /// Tópico tentado com a maior média.
  final TopicProgress? strongestTopic;

  /// Tópico tentado com a menor média. Com um único tópico tentado, é o mesmo
  /// de strongestTopic: nesse caso, mostre só um dos cartões.
  final TopicProgress? weakestTopic;

  /// Área com a maior taxa de acerto; nula sem tentativas.
  final SkillArea? strongestArea;

  /// Área com a menor taxa de acerto; nula se menos de 2 áreas foram tentadas.
  final SkillArea? weakestArea;

  /// Problema não iniciado mais fácil do tópico mais fraco; se não houver, o
  /// problema tentado com a menor nota.
  final ProblemProgress? suggestedNextProblem;

  const ProgressHighlights({
    required this.strongestTopic,
    required this.weakestTopic,
    required this.strongestArea,
    required this.weakestArea,
    required this.suggestedNextProblem,
  });
}
