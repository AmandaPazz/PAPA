import 'package:flutter/material.dart';

import '../models/problem_progress.dart';
import '../models/problem_progress_detail.dart';
import '../models/progress_summary.dart';
import 'container_dot.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// "Problemas" tab on the progress screen listing already answered problems.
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
    final problems = summary.answeredProblems;

    return ProgressPage(
      onRefresh: onRefresh,
      children: [
        if (problems.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: ProgressMessage(
              icon: Icons.extension_outlined,
              title: 'Nenhum problema respondido ainda',
              text: 'Seus problemas aparecem aqui depois do primeiro quiz.',
            ),
          ),
        for (final p in problems)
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

/// Expandable card for an answered problem; tapping reveals attempt history.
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
  bool _isExpanded = false;
  Future<ProblemProgressDetail>? _detailFuture;

  ProblemProgress get _problem => widget.problem;

  @override
  void didUpdateWidget(AnsweredProblemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.problem != widget.problem) {
      _detailFuture = _isExpanded ? _fetchDetail() : null;
    }
  }

  Future<ProblemProgressDetail> _fetchDetail() =>
      widget.loadDetail(_problem.problemId);

  void _toggleExpanded() => setState(() {
    _isExpanded = !_isExpanded;
    if (_isExpanded) _detailFuture ??= _fetchDetail();
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isPractice = _problem.level == ProgressLevel.practice;
    final borderColor = (_isExpanded && isPractice)
        ? ProgressStyle.orange
        : ProgressStyle.border;

    return Material(
      color: _isExpanded
          ? Colors.white
          : ProgressStyle.softBlue.withValues(alpha: 0.45),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: borderColor,
          width: (_isExpanded && isPractice) ? 1.8 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _isExpanded,
            child: InkWell(
              onTap: _toggleExpanded,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _buildSummary(disableAnimations),
              ),
            ),
          ),
          AnimatedSize(
            duration: Duration(milliseconds: disableAnimations ? 1 : 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _buildHistory(),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  /// Displays [child] at natural size, scaling down only when exceeding
  /// [maxWidth] on narrow screens or large font scales.
  static Widget _fitMaxWidth(Widget child, {double maxWidth = 110}) =>
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      );

  Widget _buildSummary(bool disableAnimations) {
    final p = _problem;
    final levelColor = ProgressStyle.level(p.level);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top row: Difficulty + Topic on the left, Mastery badge on the right
        Row(
          children: [
            _fitMaxWidth(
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
            if (p.level != ProgressLevel.none) ...[
              const SizedBox(width: 8),
              _fitMaxWidth(
                maxWidth: 96,
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: levelColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    p.level.label,
                    style: ProgressStyle.strong(11, Colors.white),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        // Problem title
        Text(p.title, style: ProgressStyle.title(15)),
        const SizedBox(height: 4),

        // Subtitle: Best score • attempts • date
        Text(
          [
            'Melhor nota: ${formatScore(p.bestScore ?? 0)}',
            formatQuantity(p.attempts, 'tentativa', 'tentativas'),
            if (p.lastAttemptAt != null) formatDate(p.lastAttemptAt!),
          ].join(' • '),
          style: ProgressStyle.text(12, ProgressStyle.body),
        ),
        const SizedBox(height: 12),

        // Bottom row: Latest attempt dots + "Ver histórico ›"
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (p.lastAttemptResults.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _fitMaxWidth(
                    maxWidth: 80,
                    Text('Última:', style: ProgressStyle.strong(12)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Semantics(
                      label:
                          'Última tentativa: '
                          '${p.lastAttemptResults.where((r) => r).length} de '
                          '${p.lastAttemptResults.length} respostas certas',
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final isCorrect in p.lastAttemptResults)
                            ContainerDot(
                              color: isCorrect
                                  ? ProgressStyle.green
                                  : ProgressStyle.red,
                              size: 10,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            _fitMaxWidth(
              maxWidth: 140,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isExpanded ? 'Ocultar' : 'Ver histórico',
                    style: ProgressStyle.strong(12, ProgressStyle.blue),
                  ),
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: _isExpanded ? 0.25 : 0,
                    duration: Duration(
                      milliseconds: disableAnimations ? 0 : 250,
                    ),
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

  Widget _buildHistory() {
    return FutureBuilder(
      future: _detailFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final detail = snapshot.data;
        final mostMissed = detail?.mostMissedQuestion;
        final hasMistake = mostMissed != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (detail == null)
              TextButton(
                onPressed: () {
                  final nextDetail = _fetchDetail();
                  setState(() {
                    _detailFuture = nextDetail;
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
                  color: hasMistake
                      ? ProgressStyle.softOrange
                      : ProgressStyle.softBlue,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasMistake) ...[
                      Text(
                        'Atenção: Etapa ${mostMissed.questionOrder} com maior erro '
                        '(${mostMissed.timesWrong}x)',
                        style: ProgressStyle.strong(12, ProgressStyle.orange),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        mostMissed.statement,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProgressStyle.text(12, ProgressStyle.body),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (detail.attempts.isNotEmpty) ...[
                      Text(
                        detail.attempts.length == 1
                            ? '1ª tentativa: nota ${formatScore(detail.attempts.first.score)}'
                            : 'Evolução: começou com ${formatScore(detail.attempts.first.score)} '
                                  'e chegou a ${formatScore(detail.attempts.last.score)}',
                        style: ProgressStyle.strong(12, ProgressStyle.dark),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (i, a) in detail.attempts.indexed)
                            _buildAttemptChip(i + 1, a.score),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    InkWell(
                      onTap: () =>
                          widget.onOpenQuiz(_problem.problemId, _problem.title),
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

  Widget _buildAttemptChip(int attemptIndex, double score) {
    final color = score >= 80
        ? ProgressStyle.green
        : score >= 50
        ? ProgressStyle.blue
        : ProgressStyle.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text.rich(
        TextSpan(
          style: ProgressStyle.text(11.5, ProgressStyle.muted),
          children: [
            TextSpan(text: '$attemptIndexª: '),
            TextSpan(
              text: formatScore(score),
              style: ProgressStyle.strong(11.5, color),
            ),
          ],
        ),
      ),
    );
  }
}
