import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Objetivo do desafio, dicas já reveladas e as ações "Dica" e "Ver solução
/// ótima".
class LabGoalCard extends StatelessWidget {
  final LabChallenge challenge;

  /// Passos da lógica do problema; as [hintsShown] primeiras são dicas.
  final List<String> steps;
  final int hintsShown;
  final VoidCallback? onHint;
  final VoidCallback onSolution;

  const LabGoalCard({
    super.key,
    required this.challenge,
    required this.steps,
    required this.hintsShown,
    required this.onHint,
    required this.onSolution,
  });

  @override
  Widget build(BuildContext context) {
    final mostradas = hintsShown.clamp(0, steps.length);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TrailTag(
            text: 'Objetivo',
            color: ProgressStyle.blue,
            icon: Icons.flag_rounded,
          ),
          const SizedBox(height: 8),
          Text(challenge.goal, style: ProgressStyle.title(15.5)),
          const SizedBox(height: 4),
          Text(
            'Use as ferramentas para simular o exemplo e depois responda '
            'embaixo.',
            style: ProgressStyle.text(12.5),
          ),
          LabAnimatedSize(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < mostradas; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _Dica(numero: i + 1, texto: steps[i]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LabPillButton(
                label: mostradas >= steps.length
                    ? 'Sem mais dicas'
                    : 'Dica (${steps.length - mostradas})',
                icon: Icons.lightbulb_outline_rounded,
                color: TrailStyle.accent,
                onPressed: mostradas >= steps.length ? null : onHint,
              ),
              LabPillButton(
                label: 'Ver solução ótima',
                icon: Icons.play_circle_outline_rounded,
                onPressed: onSolution,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dica extends StatelessWidget {
  final int numero;
  final String texto;

  const _Dica({required this.numero, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_rounded,
            size: 18,
            color: TrailStyle.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Dica $numero: $texto',
              style: ProgressStyle.text(13, ProgressStyle.dark),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo "Minha resposta", botão "Conferir" e o retorno da última conferida.
class LabAnswerCard extends StatefulWidget {
  final LabChallenge challenge;
  final LabAnswerFeedback? feedback;
  final int attempts;
  final ValueChanged<String> onCheck;

  const LabAnswerCard({
    super.key,
    required this.challenge,
    required this.feedback,
    required this.attempts,
    required this.onCheck,
  });

  @override
  State<LabAnswerCard> createState() => _LabAnswerCardState();
}

class _LabAnswerCardState extends State<LabAnswerCard> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.challenge;
    final retorno = widget.feedback;
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(d.answerLabel, style: ProgressStyle.title(15)),
              ),
              if (widget.attempts > 0)
                TrailTag(
                  text: 'Tentativas: ${widget.attempts}',
                  color: ProgressStyle.blue,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _campo,
            minLines: d.multilineAnswer ? 3 : 1,
            maxLines: d.multilineAnswer ? 6 : 1,
            keyboardType: d.multilineAnswer
                ? TextInputType.multiline
                : TextInputType.text,
            style: ProgressStyle.text(14.5, ProgressStyle.dark),
            decoration: InputDecoration(
              hintText: d.answerHint,
              filled: true,
              fillColor: ProgressStyle.neutral,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: labDuration(context, 260),
            transitionBuilder: (filho, a) => FadeTransition(
              opacity: a,
              child: SizeTransition(sizeFactor: a, child: filho),
            ),
            child: retorno == null
                ? const SizedBox(width: double.infinity)
                : _Retorno(key: ValueKey(widget.attempts), feedback: retorno),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => widget.onCheck(_campo.text),
            style: FilledButton.styleFrom(
              backgroundColor: ProgressStyle.blue,
              minimumSize: const Size(48, 52),
              textStyle: ProgressStyle.title(15, Colors.white),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Conferir'),
          ),
        ],
      ),
    );
  }
}

class _Retorno extends StatelessWidget {
  final LabAnswerFeedback feedback;

  const _Retorno({super.key, required this.feedback});

  @override
  Widget build(BuildContext context) {
    final cor = feedback.correct ? ProgressStyle.green : TrailStyle.accent;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: TrailStyle.tint(cor),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              feedback.correct
                  ? Icons.check_circle_rounded
                  : Icons.info_rounded,
              color: cor,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                feedback.message,
                style: ProgressStyle.text(13, ProgressStyle.dark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
