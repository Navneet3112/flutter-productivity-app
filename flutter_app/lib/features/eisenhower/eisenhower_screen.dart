import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

/// Eisenhower Matrix: Urgent x Important quadrants.
/// Long-press a task and drop it in the target quadrant.
class EisenhowerScreen extends ConsumerWidget {
  const EisenhowerScreen({super.key});

  bool _isUrgent(TaskModel t) {
    if (t.dueDate == null) return false;
    final diff = t.dueDate!.difference(DateTime.now()).inHours;
    return diff <= 48;
  }
  bool _isImportant(TaskModel t) => t.priority == Priority.high;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider).where((t) => !t.isCompleted && !t.isArchived).toList();
    final q1 = tasks.where((t) => _isUrgent(t) && _isImportant(t)).toList();
    final q2 = tasks.where((t) => !_isUrgent(t) && _isImportant(t)).toList();
    final q3 = tasks.where((t) => _isUrgent(t) && !_isImportant(t)).toList();
    final q4 = tasks.where((t) => !_isUrgent(t) && !_isImportant(t)).toList();

    Widget quad(String label, String subtitle, Color color, List<TaskModel> list,
        {required void Function(TaskModel) onDrop}) {
      return DragTarget<TaskModel>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (d) => onDrop(d.data),
        builder: (context, cand, rej) => Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cand.isNotEmpty ? color.withValues(alpha: 0.2) : AppColors.cardDark,
            border: Border.all(color: color, width: 1.5),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
              Text(subtitle,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: list.map((t) => LongPressDraggable<TaskModel>(
                        data: t,
                        feedback: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: color,
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(t.title, style: const TextStyle(color: Colors.white)),
                          ),
                        ),
                        childWhenDragging: Opacity(opacity: 0.3,
                            child: _tile(context, t)),
                        child: _tile(context, t),
                      )).toList(),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Eisenhower Matrix')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(child: Row(
                children: [
                  Expanded(child: quad('Urgent & Important', 'Do first',
                      AppColors.danger, q1, onDrop: (t) {
                        t.priority = Priority.high;
                        t.dueDate = DateTime.now().add(const Duration(hours: 24));
                        ref.read(tasksProvider.notifier).upsert(t);
                      })),
                  Expanded(child: quad('Important, Not Urgent', 'Schedule',
                      AppColors.primary, q2, onDrop: (t) {
                        t.priority = Priority.high;
                        t.dueDate = DateTime.now().add(const Duration(days: 7));
                        ref.read(tasksProvider.notifier).upsert(t);
                      })),
                ],
              )),
              Expanded(child: Row(
                children: [
                  Expanded(child: quad('Urgent, Not Important', 'Delegate',
                      AppColors.warning, q3, onDrop: (t) {
                        t.priority = Priority.medium;
                        t.dueDate = DateTime.now().add(const Duration(hours: 24));
                        ref.read(tasksProvider.notifier).upsert(t);
                      })),
                  Expanded(child: quad('Neither', 'Eliminate',
                      AppColors.textSecondary, q4, onDrop: (t) {
                        t.priority = Priority.low;
                        t.dueDate = null;
                        ref.read(tasksProvider.notifier).upsert(t);
                      })),
                ],
              )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, TaskModel t) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onTap: () => context.push('/task/${t.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10)),
          child: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
