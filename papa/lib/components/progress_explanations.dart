import '../models/progress_summary.dart';
import 'progress_style.dart';

// Textos do "i" de cada cartão, com os números do próprio aluno. Cada função
// devolve os parágrafos da janela e só faz conta, sem depender da tela.

String _problemas(int n) => formatarQuantidade(n, 'problema', 'problemas');

String _tentativas(int n) => formatarQuantidade(n, 'tentativa', 'tentativas');

String _dias(int n) => formatarQuantidade(n, 'dia', 'dias');

/// "72% (13 de 18 respostas)".
String _acerto(double fracao, int certas, int respondidas) =>
    '${formatarPorcentagem(fracao)} ($certas de '
    '${formatarQuantidade(respondidas, 'resposta', 'respostas')})';

int _tentados(ProgressSummary r) =>
    r.problems.where((p) => p.bestScore != null).length;

const _regraConcluido =
    'Um problema conta como concluído quando você chega ao fim do quiz com ao '
    'menos uma vida. Depois de concluído, continua concluído.';

List<String> explicarMapa(ProgressSummary r) {
  final semTentativas = r.byArea
      .where((a) => a.attempted == 0)
      .map((a) => a.label);
  return [
    'Cada ponta mostra sua taxa de acerto nas perguntas daquela área: as '
        'respostas certas entre todas as que você deu, somando todas as '
        'tentativas. O centro vale 0% e a borda, 100%.',
    'É o mesmo número da lista abaixo do mapa. Se você refaz um problema, as '
        'perguntas dele contam de novo.',
    for (final a in r.byArea.where((a) => a.attempted > 0))
      a.answered == 0
          ? 'Em ${a.label} ainda não há respostas registradas.'
          : 'Em ${a.label} você acertou '
                '${_acerto(a.accuracy, a.correct, a.answered)}.',
    if (semTentativas.isNotEmpty)
      'Sem tentativas ainda, no centro do mapa: ${semTentativas.join(', ')}.',
  ];
}

List<String> explicarDificuldades(ProgressSummary r) => [
  'A barra mostra quantos problemas daquela dificuldade você já concluiu. '
      '$_regraConcluido',
  for (final d in r.byDifficulty)
    if (d.total == 0)
      '${d.label}: nenhum problema cadastrado.'
    else
      '${d.label}: ${d.completed} de ${d.total} concluídos '
          '(${formatarPorcentagem(d.completionRate)}). ${_mediaDe(r, d)}',
];

String _mediaDe(ProgressSummary r, DifficultyProgress d) {
  final tentados = r.problems
      .where((p) => p.difficulty == d.key && p.bestScore != null)
      .length;
  if (tentados == 0) return 'Sem notas, porque você ainda não tentou nenhum.';
  if (tentados == 1) {
    return 'A média ${formatarNota(d.averageScore)} é a sua melhor nota no '
        'único problema que tentou.';
  }
  return 'A média ${formatarNota(d.averageScore)} é das suas melhores notas '
      'nos ${_problemas(tentados)} que tentou.';
}

List<String> explicarNotas(ProgressSummary r) {
  const regra =
      'Cada ponto é uma tentativa, da mais antiga para a mais recente. A nota '
      'é o número de respostas certas dividido pelo total de perguntas do '
      'quiz, de 0 a 10. Se as vidas acabam, as perguntas que faltaram contam '
      'como erro.';
  if (r.scoreTimeline.isEmpty) {
    return [regra, 'Você ainda não tem tentativas.'];
  }

  String conta(ScorePoint p) =>
      'tentativa em "${p.title}", no dia ${formatarData(p.date)}, com '
      '${p.correctCount} de ${p.totalQuestions} perguntas certas';

  final primeira = r.scoreTimeline.first;
  final ultima = r.scoreTimeline.last;
  // A mesma regra do gráfico: no empate, a mais antiga
  final menor = r.scoreTimeline.reduce((a, b) => b.score < a.score ? b : a);
  final evolucao = r.scoreEvolution;

  return [
    regra,
    'O ponto azul, ${formatarNota(ultima.score)}, é a sua última '
        '${conta(ultima)}.',
    if (menor != ultima)
      'O ponto laranja, ${formatarNota(menor.score)}, é a sua menor nota: '
          '${conta(menor)}.',
    if (evolucao != null)
      'O selo ${formatarEvolucao(evolucao)} é a diferença entre a última nota '
          '(${formatarNota(ultima.score)}) e a primeira '
          '(${formatarNota(primeira.score)}, ${conta(primeira)}).',
  ];
}

List<String> explicarConcluidos(ProgressSummary r) => [
  'Você concluiu ${r.completedProblems} de ${_problemas(r.totalProblems)} '
      '(${formatarPorcentagem(r.completionRate)}).',
  _regraConcluido,
];

List<String> explicarMedia(ProgressSummary r) {
  final tentados = _tentados(r);
  if (tentados == 0) {
    return ['Você ainda não tentou nenhum problema, então não há média.'];
  }
  return [
    '${formatarNota(r.averageBestScore)} é a média das suas melhores notas em '
        '${_problemas(tentados)} que você já tentou.',
    'De cada problema entra só a melhor nota. Os que você não tentou ficam de '
        'fora da conta.',
  ];
}

List<String> explicarAcerto(ProgressSummary r) {
  if (r.answeredQuestions == 0) {
    return ['Você ainda não respondeu nenhuma pergunta.'];
  }
  return [
    'Sua taxa de acerto é de '
        '${_acerto(r.accuracy, r.correctAnswers, r.answeredQuestions)}, '
        'somando todas as tentativas. Se você refaz um problema, as perguntas '
        'dele contam de novo.',
    'Acertar usando o "Tentar novamente" conta como acerto. Perguntas que você '
        'não chegou a responder não entram na conta.',
  ];
}

List<String> explicarTentativas(ProgressSummary r) => [
  if (r.totalAttempts == 0)
    'Você ainda não tem tentativas salvas.'
  else
    'Você fez ${_tentativas(r.totalAttempts)} em '
        '${_problemas(r.answeredProblems.length)}.',
  'Cada quiz que vai até o resultado conta como uma tentativa, mesmo quando as '
      'vidas acabam. Refazer um problema conta de novo.',
];

List<String> explicarTempo(ProgressSummary r) => [
  'Você estudou ${formatarTempo(r.totalTimeSeconds)} no total, somando '
      '${_tentativas(r.totalAttempts)}. Hoje: '
      '${formatarTempo(r.todayTimeSeconds)}.',
  'O tempo vai do começo do quiz até o resultado. Quizzes abandonados no meio '
      'não são salvos e não entram na conta.',
];

List<String> explicarOfensiva(ProgressSummary r) => [
  r.currentStreakDays == 0
      ? 'Você está sem ofensiva: não houve tentativa hoje nem ontem.'
      : 'Sua ofensiva é de ${_dias(r.currentStreakDays)} com ao menos uma '
            'tentativa, sem pular nenhum dia.',
  'Ela continua valendo se a última tentativa foi hoje ou ontem. Sua melhor '
      'ofensiva foi de ${_dias(r.bestStreakDays)}.',
];
