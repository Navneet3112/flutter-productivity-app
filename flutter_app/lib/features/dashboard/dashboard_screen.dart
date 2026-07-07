import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static const _quotes = [
    'Small steps every day.',
    "Discipline is choosing between what you want now and what you want most.",
    "Your future is created by what you do today.",
    'Consistency beats intensity.',
    'One task at a time, one day at a time.',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayTasksProvider);
    final overdue = ref.watch(overdueTasksProvider);
    final allTasks = ref.watch(tasksProvider);
    final habits = ref.watch(habitsProvider);
    final done = today.where((t) => t.isCompleted).length;
    final total = today.length;
    final progress = total == 0 ? 0.0 : done / total;
    final quote = _quotes[DateTime.now().day % _quotes.length];
    final streak = habits.fold<int>(0, (m, h) => h.currentStreak > m ? h.currentStreak : m);

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await ref.read(tasksProvider.notifier).refresh();
          await ref.read(habitsProvider.notifier).refresh();
          await ref.read(categoriesProvider.notifier).refresh();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting(),
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(DateFormat('EEEE, MMM d').format(DateTime.now()),
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ],
                ),
                IconButton.filled(
                  onPressed: () => context.push('/settings'),
                  style: IconButton.styleFrom(backgroundColor: AppColors.cardDark),
                  icon: const Icon(Icons.settings_rounded, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _ProgressCard(done: done, total: total, progress: progress, streak: streak),
            const SizedBox(height: 16),
            _QuickActions(),
            const SizedBox(height: 20),
            _Section(title: "Today's tasks", trailing: TextButton(
                onPressed: () => context.go('/tasks'), child: const Text('See all'))),
            if (today.isEmpty)
              _EmptyState(icon: Icons.check_circle_outline, text: 'No tasks for today. Add one!')
            else
              ...today.take(6).map((t) => _TaskTile(task: t)),
            if (overdue.isNotEmpty) ...[
              const SizedBox(height: 16),
              _Section(title: 'Overdue', badge: overdue.length),
              ...overdue.take(4).map((t) => _TaskTile(task: t)),
            ],
            const SizedBox(height: 20),
            _Section(title: "Today's habits"),
            if (habits.isEmpty)
              _EmptyState(icon: Icons.local_fire_department_outlined, text: 'Add a habit to start a streak')
            else
              ...habits.take(5).map((h) => _HabitTile(habit: h)),
            const SizedBox(height: 24),
            _QuoteCard(quote: quote),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => context.push('/pomodoro'),
                  icon: const Icon(Icons.timer_rounded),
                  label: const Text('Pomodoro'),
                )),
                const SizedBox(width: 12),
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => context.push('/eisenhower'),
                  icon: const Icon(Icons.grid_view_rounded),
                  label: const Text('Matrix'),
                )),
              ],
            ),
            const SizedBox(height: 8),
            Text('Total tasks tracked: ${allTasks.length}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final int done, total, streak;
  final double progress;
  const _ProgressCard({required this.done, required this.total, required this.progress, required this.streak});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.secondary],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 46,
            lineWidth: 10,
            percent: progress.clamp(0.0, 1.0),
            animation: true,
            backgroundColor: Colors.white24,
            progressColor: Colors.white,
            circularStrokeCap: CircularStrokeCap.round,
            center: Text('${(progress * 100).round()}%',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Today's progress",
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 4),
                Text('$done of $total done',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 4),
                    Text('$streak day streak',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, end: 0);
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.add_task_rounded, 'New task', () => context.push('/task/new')),
      (Icons.timer_rounded, 'Focus', () => context.push('/pomodoro')),
      (Icons.local_fire_department_rounded, 'Habits', () => context.go('/habits')),
      (Icons.grid_view_rounded, 'Matrix', () => context.push('/eisenhower')),
    ];
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final it = items[i];
          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: it.$3,
            child: Container(
              width: 110,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: AppColors.cardDark,
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(it.$1, color: AppColors.glow, size: 24),
                  Text(it.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final int? badge;
  const _Section({required this.title, this.trailing, this.badge});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.danger,
                  borderRadius: BorderRadius.circular(999)),
              child: Text('$badge', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ],
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _TaskTile extends ConsumerWidget {
  final TaskModel task;
  const _TaskTile({required this.task});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final priorityColor = task.priority == Priority.high
        ? AppColors.danger
        : task.priority == Priority.medium ? AppColors.warning : AppColors.textSecondary;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18), color: AppColors.cardDark,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: InkWell(
          onTap: () => ref.read(tasksProvider.notifier).toggle(task.id),
          borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: priorityColor, width: 2),
              color: task.isCompleted ? priorityColor : Colors.transparent,
            ),
            child: task.isCompleted
                ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
          ),
        ),
        title: Text(task.title,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(
              decoration: task.isCompleted ? TextDecoration.lineThrough : null,
              color: task.isCompleted ? AppColors.textSecondary : Colors.white,
              fontWeight: FontWeight.w600,
            )),
        subtitle: task.dueDate != null
            ? Text('${task.isOverdue ? "OVERDUE • " : ""}'
                '${DateFormat('EEE, MMM d').format(task.dueDate!)}'
                '${task.dueTime != null ? ' • ${task.dueTime}' : ''}',
                style: TextStyle(color: task.isOverdue ? AppColors.danger : AppColors.textSecondary, fontSize: 12))
            : null,
        trailing: IconButton(
          icon: Icon(task.isPinned ? Icons.push_pin : Icons.chevron_right,
              color: AppColors.textSecondary),
          onPressed: () => context.push('/task/${task.id}'),
        ),
        onTap: () => context.push('/task/${task.id}'),
      ),
    );
  }
}

class _HabitTile extends ConsumerWidget {
  final HabitModel habit;
  const _HabitTile({required this.habit});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.read(habitRepositoryProvider).loggedToday(habit.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.check_circle_outline, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(habit.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${habit.currentStreak} day streak',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          IconButton(
            icon: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                color: done ? AppColors.success : AppColors.textSecondary),
            onPressed: () => ref.read(habitsProvider.notifier).logToday(habit.id),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const _EmptyState({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24), alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.textSecondary),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  final String quote;
  const _QuoteCard({required this.quote});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          const Icon(Icons.format_quote_rounded, color: AppColors.glow),
          const SizedBox(width: 12),
          Expanded(child: Text(quote,
              style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}
