import 'package:flutter/material.dart';

import '../components/bottom_nav_bar.dart';
import '../controllers/progress_controller.dart';
import 'home_screen.dart';
import 'problems_screen.dart';
import 'profile_screen.dart';

/// Tela raiz: as três abas e a barra de navegação flutuante. É a primeira rota
/// do app, então o "voltar ao início" do quiz volta para cá.
class MainScreen extends StatefulWidget {
  /// Troque por um controller com ProgressServiceMock para usar sem login.
  final ProgressController? controller;

  const MainScreen({super.key, this.controller});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late final _progresso = widget.controller ?? ProgressController();
  int _aba = 0;

  // Cada aba só é criada na primeira visita e depois mantém seu estado
  final _visitadas = {0};

  late final _telas = [
    HomeScreen(progressController: _progresso),
    const ProblemsScreen(),
    ProfileScreen(controller: _progresso),
  ];

  @override
  void dispose() {
    if (widget.controller == null) _progresso.dispose();
    super.dispose();
  }

  void _trocarAba(int aba) => setState(() {
    _aba = aba;
    _visitadas.add(aba);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: IndexedStack(
        index: _aba,
        sizing: StackFit.expand,
        children: [
          for (final (i, tela) in _telas.indexed)
            // Animações de abas escondidas esperam a aba aparecer
            TickerMode(
              enabled: i == _aba,
              child: _visitadas.contains(i) ? tela : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _aba,
        onTap: _trocarAba,
      ),
    );
  }
}
