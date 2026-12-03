import 'package:flutter/material.dart';

import '../components/bottom_nav_bar.dart';
import '../controllers/progress_controller.dart';
import 'home_screen.dart';
import 'problems_screen.dart';
import 'profile_screen.dart';

/// Root shell: hosts the three main tabs and floating navigation bar.
/// This is the initial app route, so quiz "return to home" actions pop here.
class MainScreen extends StatefulWidget {
  /// Override with a [ProgressServiceMock] controller to run without login.
  final ProgressController? controller;

  /// Optional problems loader override passed to [ProblemsScreen] in tests.
  final Future<List<Map<String, dynamic>>> Function()? loadProblems;

  const MainScreen({super.key, this.controller, this.loadProblems});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late final _progressController = widget.controller ?? ProgressController();
  final _scrollToCatalogSignal = ValueNotifier<int>(0);
  int _currentTab = 0;

  // Each tab is lazily instantiated on first visit and preserves its state
  final _visitedTabs = {0};

  late final _screens = [
    HomeScreen(
      progressController: _progressController,
      onOpenProblems: _openProblemsCatalog,
    ),
    ProblemsScreen(
      loadProblems: widget.loadProblems,
      scrollToCatalogSignal: _scrollToCatalogSignal,
    ),
    ProfileScreen(controller: _progressController),
  ];

  @override
  void dispose() {
    _scrollToCatalogSignal.dispose();
    if (widget.controller == null) _progressController.dispose();
    super.dispose();
  }

  void _selectTab(int index) => setState(() {
    _currentTab = index;
    _visitedTabs.add(index);
  });

  void _openProblemsCatalog() {
    _selectTab(1);
    _scrollToCatalogSignal.value++;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: IndexedStack(
        index: _currentTab,
        sizing: StackFit.expand,
        children: [
          for (final (i, screen) in _screens.indexed)
            // Pause animations inside hidden tabs until they become visible
            TickerMode(
              enabled: i == _currentTab,
              child: _visitedTabs.contains(i) ? screen : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _currentTab,
        onTap: _selectTab,
      ),
    );
  }
}
