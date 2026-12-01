import 'package:flutter/material.dart';

import '../models/problem_progress.dart';
import '../models/problem_progress_detail.dart';
import '../models/progress_summary.dart';
import 'container_dot.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Aba "Problemas" da tela de progresso: os problemas já respondidos.
class ProgressProblemsTab extends StatelessWidget {
  final ProgressSummary summary;
  final Future<void> Function() onRefresh;
  final Future<ProblemProgressDetail> Function(int problemId) loadDetail;
  final void Function(int problemId, String title) onOpenQuiz;

  const ProgressProblemsTab({
    super.key,
    required this.summary,
    required this.onRefresh,
    required this.loadDetail,
    required this.onOpenQuiz,
  });

  @override
  Widget build(BuildContext context) {
    final problemas = summary.answeredProblems;

    return ProgressPage(
      onRefresh: onRefresh,
      children: [
        if (problemas.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: ProgressMessage(
              icon: Icons.extension_outlined,
              title: 'Nenhum problema respondido ainda',
              text: 'Seus problemas aparecem aqui depois do primeiro quiz.',
            ),
          ),
        for (final p in problemas)
          AnsweredProblemCard(
            key: ValueKey(p.problemId),
            problem: p,
            loadDetail: loadDetail,
            onOpenQuiz: onOpenQuiz,
          ),
      ],
    );
  }
}

/// Cartão de um problema respondido; tocar abre o histórico.
class AnsweredProblemCard extends StatefulWidget {
  final ProblemProgress problem;
  final Future<ProblemProgressDetail> Function(int problemId) loadDetail;
  final void Function(int problemId, String title) onOpenQuiz;

  const AnsweredProblemCard({
    super.key,
    required this.problem,
    required this.loadDetail,
    required this.onOpenQuiz,
  });

  @override
  State<AnsweredProblemCard> createState() => _AnsweredProblemCardState();
}

class _AnsweredProblemCardState extends State<AnsweredProblemCard> {
  bool _aberto = false;
  Future<ProblemProgressDetail>? _detalhe;

  ProblemProgress get _problema => widget.problem;

  @override
  void didUpdateWidget(AnsweredProblemCard antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.problem != widget.problem) {
      _detalhe = _aberto ? _buscar() : null;
    }
  }

  Future<ProblemProgressDetail> _buscar() =>
      widget.loadDetail(_problema.problemId);

  void _alternar() => setState(() {
    _aberto = !_aberto;
    if (_aberto) _detalhe ??= _buscar();
  });

  @override
  Widget build(BuildContext context) {
    final semAnimacao = MediaQuery.disableAnimationsOf(context);
    final isPraticar = _problema.level == ProgressLevel.practice;
    final corBorda = (_aberto && isPraticar)
        ? ProgressStyle.orange
        : ProgressStyle.border;

    return Material(
      color: _aberto
          ? Colors.white
          : ProgressStyle.softBlue.withValues(alpha: 0.45),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: corBorda,
          width: (_aberto && isPraticar) ? 1.8 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _aberto,
            child: InkWell(
              onTap: _alternar,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _resumo(semAnimacao),
              ),
            ),
          ),
          AnimatedSize(
            duration: Duration(milliseconds: semAnimacao ? 1 : 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _aberto
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _historico(),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  /// Mostra [filho] no tamanho natural; só encolhe (escala) se passar de
  /// [maxWidth], em tela estreita ou texto grande, em vez de estourar a linha.
  static Widget _encolhe(Widget filho, {double maxWidth = 110}) =>
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FittedBox(fit: BoxFit.scaleDown, child: filho),
      );

  Widget _resumo(bool semAnimacao) {
    final p = _problema;
    final corNivel = ProgressStyle.level(p.level);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Linha superior: Dificuldade + Tópico à esquerda, Selo Sólido à direita
        Row(
          children: [
            _encolhe(
              PillLabel(
                text: p.difficultyLabel,
                color: ProgressStyle.difficulty(p.difficulty),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                p.topicLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProgressStyle.text(12, ProgressStyle.body),
              ),
            ),
            if (p.level != ProgressLevel.none)
              _encolhe(
                Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: corNivel,
                  borderRadius: BorderRadius.circular(12),
                ),
                  child: Text(
                    p.level.label,
                    style: ProgressStyle.strong(11, Colors.white),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Título do problema
        Text(p.title, style: ProgressStyle.title(15)),
        const SizedBox(height: 4),

        // Subtítulo: Melhor nota • tentativas • data
        Text(
          [
            'Melhor nota: ${formatarNota(p.bestScore ?? 0)}',
            formatarQuantidade(p.attempts, 'tentativa', 'tentativas'),
            if (p.lastAttemptAt != null) formatarData(p.lastAttemptAt!),
          ].join(' • '),
          style: ProgressStyle.text(12, ProgressStyle.body),
        ),
        const SizedBox(height: 12),

        // Linha inferior: Bolinhas da última tentativa + "Ver histórico ›"
        Row(
          children: [
            if (p.lastAttemptResults.isNotEmpty) ...[
              _encolhe(
                maxWidth: 80,
                Text('Última:', style: ProgressStyle.strong(12)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label:
                      'Última tentativa: '
                      '${p.lastAttemptResults.where((r) => r).length} de '
                      '${p.lastAttemptResults.length} respostas certas',
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final certa in p.lastAttemptResults)
                        ContainerDot(
                          color: certa
                              ? ProgressStyle.green
                              : ProgressStyle.red,
                          size: 10,
                        ),
                    ],
                  ),
                ),
              ),
            ] else
              const Spacer(),
            _encolhe(
              maxWidth: 140,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _aberto ? 'Ocultar' : 'Ver histórico',
                    style: ProgressStyle.strong(12, ProgressStyle.blue),
                  ),
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: _aberto ? 0.25 : 0,
                    duration: Duration(milliseconds: semAnimacao ? 0 : 250),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: ProgressStyle.blue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _historico() {
    return FutureBuilder(
      future: _detalhe,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final detalhe = snapshot.data;
        final errada = detalhe?.mostMissedQuestion;
        final temErro = errada != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (detalhe == null)
              TextButton(
                onPressed: () {
                  final detalhe = _buscar();
                  setState(() {
                    _detalhe = detalhe;
                  });
                },
                child: const Text(
                  'Não foi possível carregar o histórico. Tentar novamente',
                  textAlign: TextAlign.center,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: temErro
                      ? ProgressStyle.softOrange
                      : ProgressStyle.softBlue,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (temErro) ...[
                      Text(
                        'Atenção: Etapa ${errada.questionOrder} com maior erro '
                        '(${errada.timesWrong}x)',
                        style: ProgressStyle.strong(12, ProgressStyle.orange),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        errada.statement,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProgressStyle.text(12, ProgressStyle.body),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (detalhe.attempts.isNotEmpty) ...[
                      Text(
                        detalhe.attempts.length == 1
                            ? '1ª tentativa: nota ${formatarNota(detalhe.attempts.first.score)}'
                            : 'Evolução: começou com ${formatarNota(detalhe.attempts.first.score)} '
                                  'e chegou a ${formatarNota(detalhe.attempts.last.score)}',
                        style: ProgressStyle.strong(12, ProgressStyle.dark),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (i, a) in detalhe.attempts.indexed)
                            _chipTentativa(i + 1, a.score),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    InkWell(
                      onTap: () => widget.onOpenQuiz(
                        _problema.problemId,
                        _problema.title,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Refazer problema agora',
                              style: ProgressStyle.title(
                                12.5,
                                ProgressStyle.blue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: ProgressStyle.blue,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _chipTentativa(int numero, double nota) {
    final cor = nota >= 80
        ? ProgressStyle.green
        : nota >= 50
        ? ProgressStyle.blue
        : ProgressStyle.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: RichText(
        text: TextSpan(
          style: ProgressStyle.text(11.5, ProgressStyle.muted),
          children: [
            TextSpan(text: '$numeroª: '),
            TextSpan(
              text: formatarNota(nota),
              style: ProgressStyle.strong(11.5, cor),
            ),
          ],
        ),
      ),
    );
  }
}
