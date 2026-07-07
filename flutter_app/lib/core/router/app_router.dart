import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../storage/local_store.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/tasks/task_editor_screen.dart';
import '../../features/habits/habits_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/focus/focus_screen.dart';
import '../../features/stats/stats_screen.dart';
import '../../features/eisenhower/eisenhower_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../widgets/main_scaffold.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),

      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const DashboardScreen()),
          GoRoute(path: '/tasks', builder: (_, __) => const TasksScreen()),
          GoRoute(path: '/calendar', builder: (_, __) => const CalendarScreen()),
          GoRoute(path: '/habits', builder: (_, __) => const HabitsScreen()),
          GoRoute(path: '/stats', builder: (_, __) => const StatsScreen()),
        ],
      ),
      GoRoute(path: '/task/new', builder: (_, __) => const TaskEditorScreen()),
      GoRoute(
        path: '/task/:id',
        builder: (_, s) => TaskEditorScreen(taskId: s.pathParameters['id']),
      ),
      GoRoute(path: '/pomodoro', builder: (_, __) => const PomodoroScreen()),
      GoRoute(path: '/focus/:id', builder: (_, s) =>
          FocusScreen(taskId: s.pathParameters['id']!)),
      GoRoute(path: '/eisenhower', builder: (_, __) => const EisenhowerScreen()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
    ],
    redirect: (context, state) async {
      final loggingIn = ['/login', '/register', '/splash'].contains(state.matchedLocation);
      final token = await LocalStore.instance.accessToken;
      final isAuthed = token != null && token.isNotEmpty;
      if (!isAuthed && !loggingIn) return '/login';
      return null;
    },
  );
});
