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
import 'account_settings_screen.dart';
import 'progress_screen.dart';

/// Profile tab: student details, progress summary, daily goal, and sign-out.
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

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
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
    if (confirmed == true) await _controller.signOut();
  }

  void _openAllProgress() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ProgressScreen(controller: _controller)),
  );

  void _openAccountSettings() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => AccountSettingsScreen(controller: _controller),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final profile = _controller.profile;
    if (profile != null) return _buildProfileContent(profile);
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

  Widget _buildProfileContent(ProfileData profile) {
    final summary = profile.summary;
    final error = _controller.errorMessage;

    return ProgressPage(
      onRefresh: _controller.refresh,
      children: [
        Column(
          spacing: 12,
          children: [
            _buildHeader(summary),
            if (error != null) ProgressErrorBanner(text: error),
          ],
        ),
        _buildStudentCard(profile),
        _buildProgressCard(summary),
        _buildHighlights(summary.highlights),
        DailyGoalCard(controller: _controller),
        OutlinedButton.icon(
          onPressed: _confirmSignOut,
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: const Text('Sair da conta'),
          style: OutlinedButton.styleFrom(
            foregroundColor: ProgressStyle.red,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            side: const BorderSide(color: ProgressStyle.border, width: 1.8),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ProgressSummary summary) {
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
                value: summary.currentStreakDays.toDouble(),
                trigger: summary,
                format: (v) => formatQuantity(v.round(), 'dia', 'dias'),
                style: ProgressStyle.strong(13, ProgressStyle.dark),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStudentCard(ProfileData profile) {
    final borderRadius = BorderRadius.circular(20);
    return Material(
      color: ProgressStyle.softBlue,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _openAccountSettings,
        borderRadius: borderRadius,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: ProgressStyle.blue,
                child: Text(
                  profile.initials,
                  textScaler: TextScaler.noScaling,
                  style: ProgressStyle.title(20, Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.displayName, style: ProgressStyle.title(17)),
                    if (profile.username.isNotEmpty &&
                        profile.username.toLowerCase() !=
                            profile.displayName.toLowerCase()) ...[
                      const SizedBox(height: 2),
                      Text(
                        '@${profile.username}',
                        style: ProgressStyle.strong(12.5, ProgressStyle.blue),
                      ),
                    ],
                    if (profile.email.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        profile.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ProgressStyle.text(12.5),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: ProgressStyle.blue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'PAPA Bronze',
                        style: ProgressStyle.strong(11, Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.settings_outlined,
                  color: ProgressStyle.blue,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard(ProgressSummary summary) {
    Widget buildMetric(
      String label,
      double value,
      Color color,
      String Function(double) format,
    ) {
      return Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CountUp(
              value: value,
              trigger: summary,
              format: format,
              style: ProgressStyle.title(16, color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: ProgressStyle.text(11.5),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProgressStyle.blue, width: 1.8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Meu Progresso', style: ProgressStyle.title(16)),
              ),
              InkWell(
                onTap: _openAllProgress,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ver tudo',
                        style: ProgressStyle.strong(12.5, ProgressStyle.blue),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: ProgressStyle.blue,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SemicircleProgress(
            value: summary.completionRate,
            trigger: summary,
            builder: (v) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatPercentage(v), style: ProgressStyle.title(26)),
                Text(
                  'concluído '
                  '(${summary.completedProblems}/${summary.totalProblems})',
                  style: ProgressStyle.text(11.5, ProgressStyle.body),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1.5, color: Colors.white),
          const SizedBox(height: 14),
          EqualColumns(
            children: [
              buildMetric(
                'Média geral',
                summary.averageBestScore,
                ProgressStyle.blue,
                formatScore,
              ),
              buildMetric(
                'Taxa acerto',
                summary.accuracy,
                ProgressStyle.green,
                formatPercentage,
              ),
              buildMetric(
                'Tempo estudo',
                summary.totalTimeSeconds.toDouble(),
                ProgressStyle.orange,
                (v) => formatDuration(v.round()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHighlights(ProgressHighlights highlights) {
    final strongest = highlights.strongestArea;
    final weakest = highlights.weakestArea;

    Widget buildHighlightCard({
      required String tag,
      required Color tagColor,
      required Color background,
      required SkillArea area,
    }) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tag, style: ProgressStyle.strong(10.5, tagColor)),
            const SizedBox(height: 6),
            Text(
              ProgressStyle.areaLabel(area.key, area.label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ProgressStyle.title(14),
            ),
            const SizedBox(height: 2),
            Text(
              '${formatPercentage(area.accuracy)} de acerto',
              style: ProgressStyle.text(11.5, ProgressStyle.body),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Destaques do Papa', style: ProgressStyle.title(15)),
        const SizedBox(height: 12),
        if (strongest == null)
          ProgressCard(
            child: Text(
              'Responda um problema para ver seus destaques.',
              style: ProgressStyle.text(13),
            ),
          )
        else
          EqualColumns(
            children: [
              buildHighlightCard(
                tag: 'PONTO FORTE',
                tagColor: ProgressStyle.green,
                background: ProgressStyle.softGreen,
                area: strongest,
              ),
              if (weakest != null)
                buildHighlightCard(
                  tag: 'A MELHORAR',
                  tagColor: ProgressStyle.orange,
                  background: ProgressStyle.softOrange,
                  area: weakest,
                ),
            ],
          ),
      ],
    );
  }
}
