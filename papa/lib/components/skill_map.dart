import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_style.dart';

/// Radar das áreas e, abaixo, a lista que abre os tópicos de cada uma (uma
/// aberta por vez). Tocar no radar abre a linha da área: é só um atalho.
class SkillMap extends StatefulWidget {
  final ProgressSummary summary;

  const SkillMap({super.key, required this.summary});

  @override
  State<SkillMap> createState() => _SkillMapState();
}

class _SkillMapState extends State<SkillMap> {
  int? _aberta;

  // Para rolar até a linha aberta pelo radar
  final Map<int, GlobalKey> _chaves = {};

  void _alternar(int i) => setState(() => _aberta = _aberta == i ? null : i);

  void _abrirPeloRadar(int i) {
    if (_aberta != i) setState(() => _aberta = i);
    WidgetsBinding.instance.addPostFrameCallback((_) => _mostrar(i));
  }

  /// Rola só o necessário para a linha aparecer inteira.
  void _mostrar(int i) {
    final linha = _chaves[i]?.currentContext;
    if (linha == null) return;
    Scrollable.ensureVisible(
      linha,
      duration: _duracao(context),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final areas = widget.summary.byArea;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AreaRadar(
          areas: areas,
          selected: _aberta,
          onSelect: _abrirPeloRadar,
          trigger: widget.summary,
        ),
        const SizedBox(height: 8),
        for (final (i, area) in areas.indexed) ...[
          if (i > 0) const Divider(height: 9, color: ProgressStyle.border),
          _LinhaArea(
            key: _chaves.putIfAbsent(i, GlobalKey.new),
            area: area,
            aberta: i == _aberta,
            trigger: widget.summary,
            onTap: () => _alternar(i),
          ),
        ],
      ],
    );
  }
}

Duration _duracao(BuildContext context) => Duration(
  // AnimatedSize precisa de ao menos 1 ms
  milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 250,
);

/// Uma área da lista, com os tópicos logo abaixo quando aberta.
class _LinhaArea extends StatelessWidget {
  final SkillArea area;
  final bool aberta;
  final Object? trigger;
  final VoidCallback onTap;

  const _LinhaArea({
    super.key,
    required this.area,
    required this.aberta,
    required this.trigger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: aberta,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  Expanded(
                    child: _Acerto(
                      label: area.label,
                      attempted: area.attempted,
                      accuracy: area.accuracy,
                      trigger: trigger,
                      color: ProgressStyle.area(area.key),
                      highlighted: aberta,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: aberta ? 0.5 : 0,
                    duration: _duracao(context),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: ProgressStyle.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: _duracao(context),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: aberta
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 32, 12),
                  child: _topicos(),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _topicos() {
    if (area.topics.isEmpty) {
      return Text(
        'Ainda não há problemas de ${area.label}.',
        style: ProgressStyle.text(13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        for (final (i, t) in area.topics.indexed)
          _Acerto(
            label: t.label,
            attempted: t.attempted,
            accuracy: t.accuracy,
            trigger: trigger,
            color: ProgressStyle.topicShade(area.key, i),
          ),
      ],
    );
  }
}

/// Nome, taxa de acerto (ou "Sem notas") e barra fina.
class _Acerto extends StatelessWidget {
  final String label;
  final int attempted;
  final double accuracy;
  final Object? trigger;
  final Color color;

  /// Escreve o nome na cor da barra (linha aberta).
  final bool highlighted;

  const _Acerto({
    required this.label,
    required this.attempted,
    required this.accuracy,
    required this.trigger,
    required this.color,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Com letras grandes, o valor desce para a linha de baixo
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              label,
              style: ProgressStyle.strong(
                14,
                highlighted ? color : ProgressStyle.dark,
              ),
            ),
            Text(
              attempted == 0 ? 'Sem notas' : formatarPorcentagem(accuracy),
              style: attempted == 0
                  ? ProgressStyle.text(13)
                  : ProgressStyle.strong(14),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedBar(value: accuracy, trigger: trigger, color: color, height: 6),
      ],
    );
  }
}
