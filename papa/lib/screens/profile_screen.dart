import 'package:flutter/material.dart';

import '../components/container_dot.dart';
import '../components/daily_goal_card.dart';
import '../components/progress_charts.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/reveal.dart';
import '../controllers/progress_controller.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import 'progress_screen.dart';

/// Aba Perfil: dados do aluno, resumo do progresso, meta diária e sair.
class ProfileScreen extends StatefulWidget {
  final ProgressController controller;

  const ProfileScreen({super.key, required this.controller});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProgressController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  Future<void> _sair() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text('Seu progresso continua salvo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirmou == true) await _controller.signOut();
  }

  void _verTudo() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ProgressScreen(controller: _controller)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _conteudo(),
        ),
      ),
    );
  }

  Widget _conteudo() {
    final perfil = _controller.profile;
    if (perfil != null) return _perfil(perfil);
    if (_controller.isLoading) return const ProgressSkeleton();
    if (_controller.isSignedOut) {
      return ProgressMessage(
        icon: Icons.person_off_outlined,
        title: 'Você não está conectado',
        text: 'Entre na sua conta para ver seu perfil e seu progresso.',
        buttonLabel: 'Verificar de novo',
        onPressed: _controller.refresh,
      );
    }
    return ProgressMessage(
      icon: Icons.cloud_off_rounded,
      title: _controller.errorMessage ?? 'Não foi possível carregar o perfil.',
      buttonLabel: 'Tentar novamente',
      onPressed: _controller.refresh,
    );
  }

  Widget _perfil(ProfileData perfil) {
    final resumo = perfil.summary;
    final erro = _controller.errorMessage;

    return ProgressPage(
      onRefresh: _controller.refresh,
      children: [
        // Juntos para o aviso não deslocar (e reanimar) os outros cartões
        Column(
          spacing: 12,
          children: [
            _cabecalho(resumo),
            if (erro != null) ProgressErrorBanner(text: erro),
          ],
        ),
        _aluno(perfil),
        _progresso(resumo),
        DailyGoalCard(controller: _controller),
        _destaques(resumo.highlights),
        OutlinedButton.icon(
          onPressed: _sair,
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: const Text('Sair da conta'),
          style: OutlinedButton.styleFrom(
            foregroundColor: ProgressStyle.red,
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: ProgressStyle.border),
          ),
        ),
      ],
    );
  }

  Widget _cabecalho(ProgressSummary resumo) {
    return Row(
      children: [
        Expanded(child: Text('Perfil', style: ProgressStyle.title(22))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ContainerDot(color: ProgressStyle.orange, size: 10),
              const SizedBox(width: 7),
              CountUp(
                value: resumo.currentStreakDays.toDouble(),
                trigger: resumo,
                format: (v) => formatarQuantidade(v.round(), 'dia', 'dias'),
                style: ProgressStyle.title(13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _aluno(ProfileData perfil) {
    return ProgressCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: ProgressStyle.blue,
            child: Text(
              perfil.initials,
              textScaler: TextScaler.noScaling,
              style: ProgressStyle.title(20, Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(perfil.displayName, style: ProgressStyle.title(16)),
                if (perfil.email.isNotEmpty)
                  Text(perfil.email, style: ProgressStyle.text(13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progresso(ProgressSummary resumo) {
    Widget numero(
      String rotulo,
      double valor,
      String Function(double) formato,
    ) {
      return Column(
        children: [
          CountUp(
            value: valor,
            trigger: resumo,
            format: formato,
            style: ProgressStyle.title(17),
          ),
          Text(
            rotulo,
            textAlign: TextAlign.center,
            style: ProgressStyle.text(12),
          ),
        ],
      );
    }

    return ProgressCard(
      title: 'Meu Progresso',
      trailing: TextButton(
        onPressed: _verTudo,
        style: TextButton.styleFrom(foregroundColor: ProgressStyle.blue),
        child: const Text('Ver tudo'),
      ),
      child: Column(
        children: [
          SemicircleProgress(
            value: resumo.completionRate,
            trigger: resumo,
            builder: (v) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatarPorcentagem(v), style: ProgressStyle.title(28)),
                Text(
                  'concluído '
                  '(${resumo.completedProblems}/${resumo.totalProblems})',
                  style: ProgressStyle.text(12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          EqualColumns(
            children: [
              numero('média geral', resumo.averageBestScore, formatarNota),
              numero('taxa de acerto', resumo.accuracy, formatarPorcentagem),
              numero(
                'tempo de estudo',
                resumo.totalTimeSeconds.toDouble(),
                (v) => formatarTempo(v.round()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _destaques(ProgressHighlights destaques) {
    final forte = destaques.strongestArea;
    final fraca = destaques.weakestArea;

    Widget linha(IconData icone, Color cor, String rotulo, SkillArea area) {
      return Row(
        children: [
          Icon(icone, color: cor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rotulo, style: ProgressStyle.text(12)),
                Text(area.label, style: ProgressStyle.strong(14)),
              ],
            ),
          ),
          Expanded(
            child: Text(
              '${formatarPorcentagem(area.accuracy)} acerto',
              textAlign: TextAlign.end,
              style: ProgressStyle.strong(13, ProgressStyle.body),
            ),
          ),
        ],
      );
    }

    return ProgressCard(
      title: 'Destaques',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (forte == null)
            Text(
              'Responda um problema para ver seus destaques.',
              style: ProgressStyle.text(13),
            )
          else
            linha(
              Icons.trending_up_rounded,
              ProgressStyle.green,
              'Ponto forte',
              forte,
            ),
          if (fraca != null)
            linha(
              Icons.trending_down_rounded,
              ProgressStyle.orange,
              'A melhorar',
              fraca,
            ),
        ],
      ),
    );
  }
}
