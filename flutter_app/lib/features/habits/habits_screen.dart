import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/habit_repository.dart';

class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  Future<void> _addHabit(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceDark,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('New habit',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(controller: ctrl, autofocus: true,
                decoration: const InputDecoration(hintText: 'e.g. Meditate for 10 minutes')),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, ctrl.text.trim()),
              child: const Text('Create habit'),
            ),
          ],
        ),
      ),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(habitsProvider.notifier).upsert(HabitModel(name: name));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = ref.watch(habitsProvider);

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                const Expanded(child: Text('Habits',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
                FilledButton.icon(
                  onPressed: () => _addHabit(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Expanded(
            child: habits.isEmpty
                ? const Center(child: Text('Add your first habit to start a streak',
                    style: TextStyle(color: AppColors.textSecondary)))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                    itemCount: habits.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _HabitCard(habit: habits[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HabitCard extends ConsumerWidget {
  final HabitModel habit;
  const _HabitCard({required this.habit});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.read(habitRepositoryProvider).loggedToday(habit.id);
    final logs = ref.read(habitRepositoryProvider).logs(habit.id);
    // Build 5-week heatmap
    final today = DateTime.now();
    final startDate = today.subtract(const Duration(days: 34));
    final loggedDates = logs.map((l) => l.date).toSet();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.check_circle_outline, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('${habit.currentStreak} day streak • Longest ${habit.longestStreak}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                    color: done ? AppColors.success : AppColors.textSecondary, size: 32),
                onPressed: () => ref.read(habitsProvider.notifier).logToday(habit.id),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.textSecondary),
                onPressed: () => ref.read(habitsProvider.notifier).remove(habit.id),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Heatmap
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1,
            children: List.generate(35, (i) {
              final d = startDate.add(Duration(days: i));
              final iso = '${d.year.toString().padLeft(4, '0')}-'
                  '${d.month.toString().padLeft(2, '0')}-'
                  '${d.day.toString().padLeft(2, '0')}';
              final has = loggedDates.contains(iso);
              return Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: has ? AppColors.primary : Colors.white.withValues(alpha: 0.05),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
