import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/device_feedback_service.dart';
import 'progress_style.dart';

/// Floating bottom navigation bar: clean capsule above the bottom edge.
/// Use with `Scaffold(extendBody: true)`.
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Início'),
    (Icons.extension_outlined, Icons.extension_rounded, 'Problemas'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final borderRadius = BorderRadius.circular(34);

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: ProgressStyle.dark.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: Container(
                height: 66,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  borderRadius: borderRadius,
                  border: Border.all(color: ProgressStyle.border, width: 1.5),
                ),
                child: Stack(
                  children: [
                    // Sliding highlight pill behind the active tab
                    AnimatedAlign(
                      alignment: Alignment(currentIndex - 1.0, 0),
                      duration: Duration(
                        milliseconds: disableAnimations ? 0 : 320,
                      ),
                      curve: Curves.easeOutCubic,
                      child: FractionallySizedBox(
                        widthFactor: 1 / _items.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: ProgressStyle.softBlue,
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, item) in _items.indexed)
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
    );
  }
}

/// Single navigation tab item: icon bounces lightly on tap and shows label
/// when selected.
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
  late final _bounceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  void _handleTap() {
    DeviceFeedbackService.instance.selection();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _bounceController.forward(from: 0);
    }
    widget.onTap();
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = Duration(milliseconds: disableAnimations ? 0 : 220);
    final selected = widget.isSelected;
    final color = selected ? ProgressStyle.blue : ProgressStyle.muted;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      onTap: _handleTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: AnimatedBuilder(
          animation: _bounceController,
          builder: (_, child) => Transform.scale(
            scale: 1 + 0.12 * math.sin(math.pi * _bounceController.value),
            child: child,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: duration,
                child: Icon(
                  selected ? widget.selectedIcon : widget.icon,
                  key: ValueKey(selected),
                  size: 22,
                  color: color,
                ),
              ),
              AnimatedAlign(
                alignment: Alignment.topCenter,
                heightFactor: selected ? 1 : 0,
                duration: duration,
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: duration,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.3),
                        style: ProgressStyle.strong(11, color),
                      ),
                    ),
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
