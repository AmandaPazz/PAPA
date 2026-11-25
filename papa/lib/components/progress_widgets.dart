import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'info_sheet.dart';
import 'reveal.dart';

/// Página rolável com puxar para atualizar. Os filhos surgem em cascata.
class ProgressPage extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  const ProgressPage({
    super.key,
    required this.onRefresh,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        // O padding inferior já inclui a barra de navegação flutuante
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, filho) in children.indexed)
                  Padding(
                    // Com chave, o estado acompanha o cartão se a ordem mudar
                    key: filho.key,
                    padding: const EdgeInsets.only(bottom: 16),
                    child: RevealCard(index: i, child: filho),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cartão branco com borda, título opcional e ação à direita do título.
class ProgressCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;

  /// Explicação aberta pelo "i" ao lado do título.
  final List<String>? info;
  final Widget child;

  const ProgressCard({
    super.key,
    this.title,
    this.trailing,
    this.info,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ProgressStyle.border, width: 1.2),
      ),
      // Dá superfície de toque (ripple) aos botões de dentro do cartão
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(title!, style: ProgressStyle.title(15)),
                        ),
                        if (info != null)
                          InfoButton(title: title!, paragraphs: info!),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Cartão pequeno: ícone, número que conta e legenda. Tocar explica o número.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final String Function(double) format;
  final Object? trigger;

  /// Explicação do número.
  final List<String> info;

  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.format,
    required this.trigger,
    required this.info,
  });

  @override
  Widget build(BuildContext context) {
    // O cartão inteiro é a área de toque; o "i" só indica que há explicação
    return Semantics(
      button: true,
      hint: 'Entenda este número',
      child: Material(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showInfoSheet(context, label, info),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: ProgressStyle.blue),
                const SizedBox(height: 8),
                CountUp(
                  value: value,
                  trigger: trigger,
                  format: format,
                  style: ProgressStyle.title(18),
                ),
                Row(
                  children: [
                    Flexible(child: Text(label, style: ProgressStyle.text(12))),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: ProgressStyle.muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Filhos em colunas iguais, todos da mesma altura.
class EqualColumns extends StatelessWidget {
  final List<Widget> children;

  const EqualColumns({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [for (final filho in children) Expanded(child: filho)],
      ),
    );
  }
}

/// Etiqueta em formato de pílula.
class PillLabel extends StatelessWidget {
  final String text;
  final Color color;

  const PillLabel({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        // Escurece a cor para o texto ter contraste sobre o fundo claro
        style: ProgressStyle.strong(
          11.5,
          Color.lerp(color, ProgressStyle.dark, 0.35)!,
        ),
      ),
    );
  }
}

/// Mensagem de tela inteira: erro, vazio ou sem login.
class ProgressMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? text;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  const ProgressMessage({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.buttonLabel,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: ProgressStyle.muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: ProgressStyle.title(16),
            ),
            if (text != null) ...[
              const SizedBox(height: 8),
              Text(
                text!,
                textAlign: TextAlign.center,
                style: ProgressStyle.text(13.5),
              ),
            ],
            if (buttonLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onPressed,
                style: progressButtonStyle,
                child: Text(buttonLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Botão azul cheio das telas de progresso.
final progressButtonStyle = FilledButton.styleFrom(
  backgroundColor: ProgressStyle.blue,
  foregroundColor: Colors.white,
  minimumSize: const Size(48, 48),
);

/// Blocos cinza pulsando enquanto a primeira carga não termina.
class ProgressSkeleton extends StatefulWidget {
  const ProgressSkeleton({super.key});

  @override
  State<ProgressSkeleton> createState() => _ProgressSkeletonState();
}

class _ProgressSkeletonState extends State<ProgressSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulso.value = 1;
    } else if (!_pulso.isAnimating) {
      _pulso.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: FadeTransition(
        opacity: _pulso,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              for (final altura in [88.0, 260.0, 120.0, 140.0])
                Container(
                  height: altura,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ProgressStyle.border,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso de que a atualização falhou e os dados na tela são os anteriores.
class ProgressErrorBanner extends StatelessWidget {
  final String text;

  const ProgressErrorBanner({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: ProgressStyle.red,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$text Puxe para atualizar.',
              style: ProgressStyle.text(13, ProgressStyle.dark),
            ),
          ),
        ],
      ),
    );
  }
}
