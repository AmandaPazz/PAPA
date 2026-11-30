import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_style.dart';

/// Radar das áreas e lista expansível de tópicos de raciocínio lógico.
class SkillMap extends StatefulWidget {
  final ProgressSummary summary;

  const SkillMap({super.key, required this.summary});

  @override
  State<SkillMap> createState() => _SkillMapState();
}

class _SkillMapState extends State<SkillMap> {
  int? _aberta;
  final Map<int, GlobalKey> _chaves = {};

  void _alternar(int i) => setState(() => _aberta = _aberta == i ? null : i);

  void _abrirPeloRadar(int i) {
    if (_aberta != i) setState(() => _aberta = i);
    WidgetsBinding.instance.addPostFrameCallback((_) => _mostrar(i));
  }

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
        const SizedBox(height: 12),
        for (final (i, area) in areas.indexed) ...[
          if (i > 0) const Divider(height: 12, color: ProgressStyle.border),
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

Duration _duracao(BuildContext context) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 250);

/// Uma área de raciocínio lógico, com os tópicos logo abaixo quando aberta.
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
    final nomeAmigavel = ProgressStyle.areaLabel(area.key, area.label);
    final corArea = ProgressStyle.area(area.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: aberta,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(
                  children: [
                    Expanded(
                      child: _Acerto(
                        label: nomeAmigavel,
                        attempted: area.attempted,
                        accuracy: area.accuracy,
                        trigger: trigger,
                        color: corArea,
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
        ),
        AnimatedSize(
          duration: _duracao(context),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: aberta
              ? Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ProgressStyle.neutral,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _topicos(nomeAmigavel),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _topicos(String nomeAmigavel) {
    if (area.topics.isEmpty) {
      return Text(
        'Ainda não há problemas de $nomeAmigavel.',
        style: ProgressStyle.text(13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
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

class _Acerto extends StatelessWidget {
  final String label;
  final int attempted;
  final double accuracy;
  final Object? trigger;
  final Color color;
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
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              label,
              style: ProgressStyle.strong(
                13.5,
                highlighted ? color : ProgressStyle.dark,
              ),
            ),
            Text(
              attempted == 0 ? 'Sem notas' : formatarPorcentagem(accuracy),
              style: attempted == 0
                  ? ProgressStyle.text(12.5)
                  : ProgressStyle.strong(13.5, ProgressStyle.dark),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedBar(value: accuracy, trigger: trigger, color: color, height: 6),
      ],
    );
  }
}
