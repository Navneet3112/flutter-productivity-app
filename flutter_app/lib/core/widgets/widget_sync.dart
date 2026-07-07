import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import '../../data/models/models.dart';
import '../providers.dart';

/// Pushes the freshest Flow data to the Android home widget.
/// Keys mirror what FlowWidgetProvider.kt reads from SharedPreferences.
class WidgetSyncService {
  static const _quotes = [
    'Small steps every day.',
    'Discipline > motivation.',
    'One task at a time.',
    'Consistency compounds.',
    'Do the hard thing first.',
  ];

  static Future<void> push(WidgetRef ref) async {
    final tasks = ref.read(tasksProvider);
    final habits = ref.read(habitsProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfDay = today.add(const Duration(days: 1));

    final todayTasks = tasks.where((t) {
      if (t.dueDate == null) return false;
      return !t.dueDate!.isBefore(today) && t.dueDate!.isBefore(endOfDay);
    }).toList();

    final done = todayTasks.where((t) => t.isCompleted).length;
    final remaining = todayTasks.length - done;
    final next = todayTasks
        .where((t) => !t.isCompleted)
        .fold<TaskModel?>(null, (best, t) {
          if (best == null) return t;
          if (t.dueDate!.isBefore(best.dueDate!)) return t;
          return best;
        });

    final streak = habits.fold<int>(0,
        (m, h) => h.currentStreak > m ? h.currentStreak : m);

    await HomeWidget.saveWidgetData<int>('today_done', done);
    await HomeWidget.saveWidgetData<int>('today_remaining', remaining);
    await HomeWidget.saveWidgetData<int>('current_streak', streak);
    await HomeWidget.saveWidgetData<String>(
        'next_task', next?.title ?? 'No tasks for today');
    await HomeWidget.saveWidgetData<String>(
        'quote', _quotes[DateTime.now().day % _quotes.length]);
    await HomeWidget.updateWidget(
      name: 'FlowWidgetProvider',
      androidName: 'FlowWidgetProvider',
    );
  }
}
