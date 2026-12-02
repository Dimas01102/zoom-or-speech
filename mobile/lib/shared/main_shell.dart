import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/history/pages/history_list_page.dart';
import '../features/output/pages/home_page.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/tutorial/pages/tutorial_list_page.dart';
import 'feature_tour.dart';
import 'main_nav_bar.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _pages = [
    HomePage(),
    HistoryListPage(),
    TutorialListPage(),
    SettingsPage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FeatureTour.maybeShow(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(mainTabProvider);

    return Scaffold(
      body: IndexedStack(index: index, children: _pages),
      floatingActionButton: const MainScanFab(useTourKey: true),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: MainBottomBar(
        selectedIndex: index,
        useTourKeys: true,
        onSelect: (i) => selectMainTab(context, ref, i),
      ),
    );
  }
}