import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'reservation_screen.dart';
import 'search_screen.dart';

/// Tab indexes for [RestaurantTabShell], so screens can switch tabs by name.
abstract final class AppTab {
  static const int home = 0;
  static const int menu = 1;
  static const int reserve = 2;
  static const int profile = 3;
}

/// Lets any screen inside the shell switch tabs instead of pushing a
/// duplicate copy of a screen that already lives in a tab.
class TabShellScope extends InheritedWidget {
  const TabShellScope({
    super.key,
    required this.selectTab,
    required super.child,
  });

  final ValueChanged<int> selectTab;

  static TabShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabShellScope>();

  @override
  bool updateShouldNotify(TabShellScope oldWidget) => false;
}

/// Switches to [tab] when inside the shell, otherwise pushes [fallbackRoute].
void openTabOrRoute(BuildContext context, int tab, String fallbackRoute) {
  final scope = TabShellScope.maybeOf(context);
  if (scope != null) {
    scope.selectTab(tab);
  } else {
    Navigator.of(context).pushNamed(fallbackRoute);
  }
}

class RestaurantTabShell extends StatefulWidget {
  const RestaurantTabShell({super.key});

  @override
  State<RestaurantTabShell> createState() => _RestaurantTabShellState();
}

class _RestaurantTabShellState extends State<RestaurantTabShell> {
  int _selectedIndex = AppTab.home;

  late final List<Widget> _tabs = const [
    HomeScreen(),
    SearchScreen(),
    ReservationScreen(),
    ProfileScreen(),
  ];

  void _select(int index) {
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return TabShellScope(
      selectTab: _select,
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var index = 0; index < _tabs.length; index++)
              HeroMode(
                enabled: index == _selectedIndex,
                child: TickerMode(
                  enabled: index == _selectedIndex,
                  child: _tabs[index],
                ),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.outline)),
          ),
          child: NavigationBar(
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            selectedIndex: _selectedIndex,
            onDestinationSelected: _select,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home_rounded),
                label: context.l10n.text('Home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.restaurant_menu_outlined),
                selectedIcon: const Icon(Icons.restaurant_menu_rounded),
                label: context.l10n.text('Menu'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.event_outlined),
                selectedIcon: const Icon(Icons.event_available_rounded),
                label: context.l10n.text('Reserve'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline_rounded),
                selectedIcon: const Icon(Icons.person_rounded),
                label: context.l10n.text('Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
