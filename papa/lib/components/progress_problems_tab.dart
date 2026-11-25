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

  // Buscado só quando o cartão abre
  Future<ProblemProgressDetail>? _detalhe;

  ProblemProgress get _problema => widget.problem;

  @override
  void didUpdateWidget(AnsweredProblemCard antigo) {
    super.didUpdateWidget(antigo);
    // Chegaram dados novos: o histórico aberto precisa ser buscado de novo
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

    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ProgressStyle.border, width: 1.2),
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

  Widget _resumo(bool semAnimacao) {
    final p = _problema;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  PillLabel(
                    text: p.difficultyLabel,
                    color: ProgressStyle.difficulty(p.difficulty),
                  ),
                  PillLabel(text: p.topicLabel, color: ProgressStyle.muted),
                  PillLabel(
                    text: p.level.label,
                    color: ProgressStyle.level(p.level),
                  ),
                ],
              ),
            ),
            AnimatedRotation(
              turns: _aberto ? 0.5 : 0,
              duration: Duration(milliseconds: semAnimacao ? 0 : 250),
              child: const Icon(
                Icons.expand_more_rounded,
                color: ProgressStyle.blue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(p.title, style: ProgressStyle.title(15))),
            const SizedBox(width: 12),
            Text(
              formatarNota(p.bestScore ?? 0),
              semanticsLabel: 'Melhor nota ${formatarNota(p.bestScore ?? 0)}',
              style: ProgressStyle.title(18, ProgressStyle.blue),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          [
            formatarQuantidade(p.attempts, 'tentativa', 'tentativas'),
            if (p.lastAttemptAt != null) formatarData(p.lastAttemptAt!),
          ].join(' • '),
          style: ProgressStyle.text(12.5),
        ),
        if (p.lastAttemptResults.isNotEmpty) ...[
          const SizedBox(height: 10),
          Semantics(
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
                    color: certa ? ProgressStyle.green : ProgressStyle.red,
                    size: 10,
                  ),
              ],
            ),
          ),
        ],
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1, color: ProgressStyle.border),
            const SizedBox(height: 12),
            if (detalhe == null)
              TextButton(
                onPressed: () => setState(() => _detalhe = _buscar()),
                child: const Text(
                  'Não foi possível carregar o histórico. Tentar novamente',
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              Text('Histórico', style: ProgressStyle.strong(13)),
              const SizedBox(height: 6),
              Text(
                [
                  for (final (i, a) in detalhe.attempts.indexed)
                    'T${i + 1} (${formatarNota(a.score)})',
                ].join(' → '),
                style: ProgressStyle.text(13, ProgressStyle.body),
              ),
              if (errada != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Pergunta ${errada.questionOrder} com maior erro '
                  '(${errada.timesWrong}x)',
                  style: ProgressStyle.strong(13),
                ),
                const SizedBox(height: 2),
                Text(errada.statement, style: ProgressStyle.text(12.5)),
              ],
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () =>
                  widget.onOpenQuiz(_problema.problemId, _problema.title),
              style: progressButtonStyle,
              icon: const Icon(Icons.replay_rounded, size: 20),
              label: const Text('Refazer problema agora'),
            ),
          ],
        );
      },
    );
  }
}
