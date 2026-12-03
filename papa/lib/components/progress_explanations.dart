import '../models/progress_summary.dart';
import 'progress_style.dart';

// Explanatory paragraphs for each card's info ("i") sheet using the student's
// own metrics. Pure computation without widget dependencies.

String _problemsText(int n) => formatQuantity(n, 'problema', 'problemas');

String _attemptsText(int n) => formatQuantity(n, 'tentativa', 'tentativas');

String _daysText(int n) => formatQuantity(n, 'dia', 'dias');

/// Formats `"72% (13 de 18 respostas)"`.
String _accuracyText(double fraction, int correct, int answered) =>
    '${formatPercentage(fraction)} ($correct de '
    '${formatQuantity(answered, 'resposta', 'respostas')})';

int _attemptedCount(ProgressSummary summary) =>
    summary.problems.where((p) => p.bestScore != null).length;

const _completedRule =
    'Um problema conta como concluído quando você chega ao fim do quiz com ao '
    'menos uma vida. Depois de concluído, continua concluído.';

List<String> explainSkillMap(ProgressSummary summary) {
  final unattempted = summary.byArea
      .where((a) => a.attempted == 0)
      .map((a) => a.label);
  return [
    'Cada ponta mostra sua taxa de acerto nas perguntas daquela área: as '
        'respostas certas entre todas as que você deu, somando todas as '
        'tentativas. O centro vale 0% e a borda, 100%.',
    'É o mesmo número da lista abaixo do mapa. Se você refaz um problema, as '
        'perguntas dele contam de novo.',
    for (final a in summary.byArea.where((a) => a.attempted > 0))
      a.answered == 0
          ? 'Em ${a.label} ainda não há respostas registradas.'
          : 'Em ${a.label} você acertou '
                '${_accuracyText(a.accuracy, a.correct, a.answered)}.',
    if (unattempted.isNotEmpty)
      'Sem tentativas ainda, no centro do mapa: ${unattempted.join(', ')}.',
  ];
}

List<String> explainDifficulties(ProgressSummary summary) => [
  'A barra mostra quantos problemas daquela dificuldade você já concluiu. '
      '$_completedRule',
  for (final d in summary.byDifficulty)
    if (d.total == 0)
      '${d.label}: nenhum problema cadastrado.'
    else
      '${d.label}: ${d.completed} de ${d.total} concluídos '
          '(${formatPercentage(d.completionRate)}). '
          '${_difficultyAverage(summary, d)}',
];

String _difficultyAverage(ProgressSummary summary, DifficultyProgress d) {
  final attempted = summary.problems
      .where((p) => p.difficulty == d.key && p.bestScore != null)
      .length;
  if (attempted == 0) return 'Sem notas, porque você ainda não tentou nenhum.';
  if (attempted == 1) {
    return 'A média ${formatScore(d.averageScore)} é a sua melhor nota no '
        'único problema que tentou.';
  }
  return 'A média ${formatScore(d.averageScore)} é das suas melhores notas '
      'nos ${_problemsText(attempted)} que tentou.';
}

List<String> explainScores(ProgressSummary summary) {
  const rule =
      'Cada ponto é uma tentativa, da mais antiga para a mais recente. A nota '
      'é o número de respostas certas dividido pelo total de perguntas do '
      'quiz, de 0 a 10. Se as vidas acabam, as perguntas que faltaram contam '
      'como erro.';
  if (summary.scoreTimeline.isEmpty) {
    return [rule, 'Você ainda não tem tentativas.'];
  }

  String describeAttempt(ScorePoint p) =>
      'tentativa em "${p.title}", no dia ${formatDate(p.date)}, com '
      '${p.correctCount} de ${p.totalQuestions} perguntas certas';

  final first = summary.scoreTimeline.first;
  final latest = summary.scoreTimeline.last;
  // Same tie-breaker as the chart: earliest attempt wins ties
  final lowest = summary.scoreTimeline.reduce(
    (a, b) => b.score < a.score ? b : a,
  );
  final evolution = summary.scoreEvolution;

  return [
    rule,
    'O ponto azul, ${formatScore(latest.score)}, é a sua última '
        '${describeAttempt(latest)}.',
    if (lowest != latest)
      'O ponto laranja, ${formatScore(lowest.score)}, é a sua menor nota: '
          '${describeAttempt(lowest)}.',
    if (evolution != null)
      'O selo ${formatEvolution(evolution)} é a diferença entre a última nota '
          '(${formatScore(latest.score)}) e a primeira '
          '(${formatScore(first.score)}, ${describeAttempt(first)}).',
  ];
}

List<String> explainCompleted(ProgressSummary summary) => [
  'Você concluiu ${summary.completedProblems} de '
      '${_problemsText(summary.totalProblems)} '
      '(${formatPercentage(summary.completionRate)}).',
  _completedRule,
];

List<String> explainAverage(ProgressSummary summary) {
  final attempted = _attemptedCount(summary);
  if (attempted == 0) {
    return ['Você ainda não tentou nenhum problema, então não há média.'];
  }
  return [
    '${formatScore(summary.averageBestScore)} é a média das suas melhores '
        'notas em ${_problemsText(attempted)} que você já tentou.',
    'De cada problema entra só a melhor nota. Os que você não tentou ficam de '
        'fora da conta.',
  ];
}

List<String> explainAccuracy(ProgressSummary summary) {
  if (summary.answeredQuestions == 0) {
    return ['Você ainda não respondeu nenhuma pergunta.'];
  }
  return [
    'Sua taxa de acerto é de '
        '${_accuracyText(summary.accuracy, summary.correctAnswers, summary.answeredQuestions)}, '
        'somando todas as tentativas. Se você refaz um problema, as perguntas '
        'dele contam de novo.',
    'Acertar usando o "Tentar novamente" conta como acerto. Perguntas que você '
        'não chegou a responder não entram na conta.',
  ];
}

List<String> explainAttempts(ProgressSummary summary) => [
  if (summary.totalAttempts == 0)
    'Você ainda não tem tentativas salvas.'
  else
    'Você fez ${_attemptsText(summary.totalAttempts)} em '
        '${_problemsText(summary.answeredProblems.length)}.',
  'Cada quiz que vai até o resultado conta como uma tentativa, mesmo quando as '
      'vidas acabam. Refazer um problema conta de novo.',
];

List<String> explainStudyTime(ProgressSummary summary) => [
  'Você estudou ${formatDuration(summary.totalTimeSeconds)} no total, somando '
      '${_attemptsText(summary.totalAttempts)}. Hoje: '
      '${formatDuration(summary.todayTimeSeconds)}.',
  'O tempo vai do começo do quiz até o resultado. Quizzes abandonados no meio '
      'não são salvos e não entram na conta.',
];

List<String> explainStreak(ProgressSummary summary) => [
  summary.currentStreakDays == 0
      ? 'Você está sem ofensiva: não houve tentativa hoje nem ontem.'
      : 'Sua ofensiva é de ${_daysText(summary.currentStreakDays)} com ao '
            'menos uma tentativa, sem pular nenhum dia.',
  'Ela continua valendo se a última tentativa foi hoje ou ontem. Sua melhor '
      'ofensiva foi de ${_daysText(summary.bestStreakDays)}.',
];
