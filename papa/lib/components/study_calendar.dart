import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/progress_summary.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Quadradinhos de um mês: uma linha por semana e uma coluna por dia da semana,
/// coloridos pelo tempo de estudo. Navega do mês da primeira tentativa até o
/// mês atual.
class StudyCalendar extends StatefulWidget {
  final ProgressSummary summary;

  /// Dia considerado hoje (só muda em testes).
  final DateTime? today;

  const StudyCalendar({super.key, required this.summary, this.today});

  @override
  State<StudyCalendar> createState() => _StudyCalendarState();
}

class _StudyCalendarState extends State<StudyCalendar> {
  static const _dias = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
  static const _larguraRotulo = 34.0;

  /// Meses para trás a partir do atual (0 = mês atual).
  int _mesesAtras = 0;

  /// Dia do mês tocado.
  int? _diaTocado;

  DateTime get _hoje => widget.today ?? DateTime.now();

  DateTime get _mes => DateTime(_hoje.year, _hoje.month - _mesesAtras);

  bool get _temAnterior {
    final primeira = widget.summary.scoreTimeline.firstOrNull?.date;
    return primeira != null &&
        DateTime(primeira.year, primeira.month).isBefore(_mes);
  }

  void _mudarMes(int passo) => setState(() {
    _mesesAtras += passo;
    _diaTocado = null;
  });

  void _tocar(int dia) =>
      setState(() => _diaTocado = _diaTocado == dia ? null : dia);

  /// "12 nov: 18 min, 2 tentativas".
  String _descricao(ActivityDay dia) {
    final data = formatarDiaMes(dia.date);
    if (dia.attempts == 0) return '$data: sem estudo';
    final tempo = dia.seconds > 0 && dia.seconds < 60
        ? '${dia.seconds} s'
        : '${dia.seconds ~/ 60} min';
    return '$data: $tempo, '
        '${formatarQuantidade(dia.attempts, 'tentativa', 'tentativas')}';
  }

  @override
  Widget build(BuildContext context) {
    final mes = widget.summary.activityOf(_mes);
    final tocado = mes.weeks
        .expand((semana) => semana)
        .nonNulls
        .where((d) => d.date.day == _diaTocado)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mês anterior',
              onPressed: _temAnterior ? () => _mudarMes(1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                formatarMes(_mes),
                textAlign: TextAlign.center,
                style: ProgressStyle.strong(14),
              ),
            ),
            IconButton(
              tooltip: 'Próximo mês',
              onPressed: _mesesAtras > 0 ? () => _mudarMes(-1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _grade(mes),
        const SizedBox(height: 10),
        _legenda(),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            tocado == null
                ? 'Toque em um dia para ver a atividade.'
                : _descricao(tocado),
            textAlign: TextAlign.center,
            style: tocado == null
                ? ProgressStyle.text(13)
                : ProgressStyle.strong(13),
          ),
        ),
        const Divider(height: 24, color: ProgressStyle.border),
        Text(
          [
            formatarQuantidade(
              mes.studiedDays,
              'dia estudado',
              'dias estudados',
            ),
            formatarQuantidade(mes.attempts, 'tentativa', 'tentativas'),
            'ofensiva atual: ${formatarQuantidade(widget.summary.currentStreakDays, 'dia', 'dias')}',
          ].join(' • '),
          textAlign: TextAlign.center,
          style: ProgressStyle.strong(13, ProgressStyle.body),
        ),
      ],
    );
  }

  Widget _grade(MonthActivity mes) {
    return Column(
      children: [
        // O cabeçalho repete letras: o leitor de tela usa a data de cada dia
        ExcludeSemantics(
          child: Row(
            children: [
              const SizedBox(width: _larguraRotulo),
              for (final dia in _dias)
                Expanded(
                  child: Text(
                    dia,
                    textAlign: TextAlign.center,
                    style: ProgressStyle.text(12),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Reveal(
          trigger: (widget.summary, _mesesAtras),
          duration: const Duration(milliseconds: 600),
          builder: (_, t) => Column(
            children: [
              for (final (linha, semana) in mes.weeks.indexed)
                Row(
                  children: [
                    SizedBox(
                      width: _larguraRotulo,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatarSemana(semana),
                          style: ProgressStyle.text(10),
                        ),
                      ),
                    ),
                    for (final (coluna, dia) in semana.indexed)
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: dia == null
                              ? null
                              // Os quadrados acendem em diagonal
                              : _quadrado(
                                  dia,
                                  ((t * 2) - (linha + coluna) / 12).clamp(0, 1),
                                ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quadrado(ActivityDay dia, double t) {
    final ehHoje = DateUtils.isSameDay(dia.date, _hoje);
    final futuro = dia.date.isAfter(_hoje);
    final tocado = dia.date.day == _diaTocado;

    final quadrado = Container(
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: futuro
            ? null
            : Color.lerp(
                ProgressStyle.heat.first,
                ProgressStyle.heat[dia.level],
                t,
              ),
        borderRadius: BorderRadius.circular(6),
        border: tocado
            ? Border.all(color: ProgressStyle.dark, width: 2)
            : ehHoje
            ? Border.all(color: ProgressStyle.orange, width: 2)
            : futuro
            ? Border.all(color: ProgressStyle.border)
            : null,
      ),
    );
    // Dia que ainda não chegou: só o contorno, sem toque
    if (futuro) return quadrado;

    return Semantics(
      button: true,
      selected: tocado,
      label: _descricao(dia),
      child: GestureDetector(
        key: ValueKey('dia-${dia.date.day}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _tocar(dia.date.day),
        child: quadrado,
      ),
    );
  }

  Widget _legenda() {
    return Semantics(
      label: 'Legenda: cores mais fortes indicam mais tempo de estudo',
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text('Menos ', style: ProgressStyle.text(12)),
          for (final cor in ProgressStyle.heat)
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          Text(' Mais', style: ProgressStyle.text(12)),
        ],
      ),
    );
  }
}
