import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'reservation_screen.dart';
import 'search_screen.dart';

class RestaurantTabShell extends StatefulWidget {
  const RestaurantTabShell({super.key});

  @override
  State<RestaurantTabShell> createState() => _RestaurantTabShellState();
}

class _RestaurantTabShellState extends State<RestaurantTabShell> {
  int _selectedIndex = 0;

  late final List<Widget> _tabs = const [
    HomeScreen(showBottomNavigationBar: false),
    SearchScreen(),
    ReservationScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (var index = 0; index < _tabs.length; index++)
            HeroMode(enabled: index == _selectedIndex, child: _tabs[index]),
        ],
      ),
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.8)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: NavigationBar(
                height: 80,
                backgroundColor: Colors.transparent,
                elevation: 0,
                indicatorColor: AppColors.primary.withValues(alpha: 0.12),
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) {
                  HapticFeedback.lightImpact();
                  setState(() => _selectedIndex = index);
                },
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
        ),
      ),
    );
  }
}
