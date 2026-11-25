import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'progress_style.dart';

/// Barra de navegação flutuante: cápsula translúcida acima da borda inferior.
/// Use com `Scaffold(extendBody: true)`.
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _itens = [
    (Icons.home_outlined, Icons.home_rounded, 'Início'),
    (Icons.extension_outlined, Icons.extension_rounded, 'Problemas'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final semAnimacao = MediaQuery.disableAnimationsOf(context);
    final raio = BorderRadius.circular(32);

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: raio,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x220F172A),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: raio,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.82),
                    borderRadius: raio,
                    border: Border.all(color: const Color(0x99E2E8F0)),
                  ),
                  child: Stack(
                    children: [
                      // Pílula que desliza atrás da aba selecionada
                      AnimatedAlign(
                        alignment: Alignment(currentIndex - 1.0, 0),
                        duration: Duration(milliseconds: semAnimacao ? 0 : 320),
                        curve: Curves.easeOutCubic,
                        child: FractionallySizedBox(
                          widthFactor: 1 / _itens.length,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ProgressStyle.softBlue,
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (i, item) in _itens.indexed)
                            Expanded(
                              child: NavItem(
                                icon: item.$1,
                                selectedIcon: item.$2,
                                label: item.$3,
                                isSelected: i == currentIndex,
                                onTap: () => onTap(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma aba da barra: ícone com "pulinho" ao tocar e rótulo quando selecionada.
class NavItem extends StatefulWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const NavItem({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<NavItem> with SingleTickerProviderStateMixin {
  late final _pulo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  void _tocar() {
    HapticFeedback.selectionClick(); // sem efeito fora do celular
    if (!MediaQuery.disableAnimationsOf(context)) _pulo.forward(from: 0);
    widget.onTap();
  }

  @override
  void dispose() {
    _pulo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = MediaQuery.disableAnimationsOf(context);
    final duracao = Duration(milliseconds: semAnimacao ? 0 : 220);
    final selecionada = widget.isSelected;
    final cor = selecionada ? ProgressStyle.blue : ProgressStyle.muted;

    return Semantics(
      button: true,
      selected: selecionada,
      label: widget.label,
      onTap: _tocar,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tocar,
        child: AnimatedBuilder(
          animation: _pulo,
          builder: (_, child) => Transform.scale(
            scale: 1 + 0.12 * math.sin(math.pi * _pulo.value),
            child: child,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: duracao,
                child: Icon(
                  selecionada ? widget.selectedIcon : widget.icon,
                  key: ValueKey(selecionada),
                  size: 24,
                  color: cor,
                ),
              ),
              // O rótulo abre espaço e clareia quando a aba é escolhida
              AnimatedAlign(
                alignment: Alignment.topCenter,
                heightFactor: selecionada ? 1 : 0,
                duration: duracao,
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  opacity: selecionada ? 1 : 0,
                  duration: duracao,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    // A cápsula tem altura fixa: o texto não cresce além dela
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    style: ProgressStyle.strong(11, cor),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
