import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_theme.dart';

class MainScaffold extends StatelessWidget {
  final Widget child;
  const MainScaffold({super.key, required this.child});

  static const _tabs = [
    (icon: Icons.dashboard_rounded, label: 'Home', path: '/home'),
    (icon: Icons.check_circle_outline, label: 'Tasks', path: '/tasks'),
    (icon: Icons.calendar_month_rounded, label: 'Calendar', path: '/calendar'),
    (icon: Icons.local_fire_department_rounded, label: 'Habits', path: '/habits'),
    (icon: Icons.insights_rounded, label: 'Stats', path: '/stats'),
  ];

  int _indexOf(String loc) {
    for (var i = 0; i < _tabs.length; i++) {
      if (loc.startsWith(_tabs[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    final idx = _indexOf(loc);
    return Scaffold(
      body: child,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/task/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New task'),
        backgroundColor: AppColors.primary,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => context.go(_tabs[i].path),
        backgroundColor: AppColors.surfaceDark,
        indicatorColor: AppColors.primary.withValues(alpha: 0.25),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: _tabs
            .map((t) => NavigationDestination(
                  icon: Icon(t.icon, color: AppColors.textSecondary),
                  selectedIcon: Icon(t.icon, color: AppColors.primary),
                  label: t.label,
                ))
            .toList(),
      ),
    );
  }
}
