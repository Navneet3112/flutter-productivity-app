import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

/// Full task list with search, filter chips and sort.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});
  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

enum _Filter { all, today, tomorrow, week, completed, overdue, favorites, pinned, archived }
enum _Sort { deadline, priority, alpha, created }

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.deadline;
  String _query = '';

  bool _match(TaskModel t) {
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      if (!t.title.toLowerCase().contains(q) &&
          !(t.description ?? '').toLowerCase().contains(q) &&
          !t.tags.any((tag) => tag.toLowerCase().contains(q))) return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final weekEnd = today.add(const Duration(days: 7));
    switch (_filter) {
      case _Filter.all: return !t.isArchived;
      case _Filter.today:
        return t.dueDate != null &&
            !t.dueDate!.isBefore(today) && t.dueDate!.isBefore(tomorrow);
      case _Filter.tomorrow:
        return t.dueDate != null &&
            !t.dueDate!.isBefore(tomorrow) &&
            t.dueDate!.isBefore(tomorrow.add(const Duration(days: 1)));
      case _Filter.week:
        return t.dueDate != null &&
            !t.dueDate!.isBefore(today) && t.dueDate!.isBefore(weekEnd);
      case _Filter.completed: return t.isCompleted;
      case _Filter.overdue: return t.isOverdue;
      case _Filter.favorites: return t.isFavorite;
      case _Filter.pinned: return t.isPinned;
      case _Filter.archived: return t.isArchived;
    }
  }

  List<TaskModel> _sorted(List<TaskModel> list) {
    final l = [...list];
    switch (_sort) {
      case _Sort.deadline:
        l.sort((a, b) {
          if (a.dueDate == null && b.dueDate == null) return 0;
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);
        });
        break;
      case _Sort.priority:
        int rank(Priority p) => p == Priority.high ? 0 : p == Priority.medium ? 1 : 2;
        l.sort((a, b) => rank(a.priority).compareTo(rank(b.priority)));
        break;
      case _Sort.alpha:
        l.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case _Sort.created:
        l.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
    }
    // Pinned always on top
    l.sort((a, b) => (b.isPinned ? 1 : 0).compareTo(a.isPinned ? 1 : 0));
    return l;
  }

  static const _chips = [
    (_Filter.all, 'All'), (_Filter.today, 'Today'), (_Filter.tomorrow, 'Tomorrow'),
    (_Filter.week, 'This week'), (_Filter.overdue, 'Overdue'),
    (_Filter.completed, 'Completed'), (_Filter.favorites, 'Favorites'),
    (_Filter.pinned, 'Pinned'), (_Filter.archived, 'Archived'),
  ];

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    final filtered = _sorted(tasks.where(_match).toList());

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                const Expanded(child: Text('Tasks',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
                PopupMenuButton<_Sort>(
                  icon: const Icon(Icons.sort_rounded),
                  onSelected: (s) => setState(() => _sort = s),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: _Sort.deadline, child: Text('By deadline')),
                    PopupMenuItem(value: _Sort.priority, child: Text('By priority')),
                    PopupMenuItem(value: _Sort.alpha, child: Text('Alphabetical')),
                    PopupMenuItem(value: _Sort.created, child: Text('Newest')),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search title, tag or notes', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _chips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = _chips[i];
                final selected = _filter == c.$1;
                return ChoiceChip(
                  label: Text(c.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _filter = c.$1),
                  showCheckmark: false,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No tasks match your filter',
                    style: TextStyle(color: AppColors.textSecondary)))
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () => ref.read(tasksProvider.notifier).refresh(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _TaskRow(task: filtered[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends ConsumerWidget {
  final TaskModel task;
  const _TaskRow({required this.task});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = task.priority == Priority.high
        ? AppColors.danger
        : task.priority == Priority.medium ? AppColors.warning : AppColors.textSecondary;
    return Dismissible(
      key: ValueKey(task.id),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(18)),
        child: const Icon(Icons.check, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(18)),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          await ref.read(tasksProvider.notifier).toggle(task.id);
          return false;
        }
        return true;
      },
      onDismissed: (_) => ref.read(tasksProvider.notifier).remove(task.id),
      child: Container(
        decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(18)),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          onTap: () => context.push('/task/${task.id}'),
          leading: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => ref.read(tasksProvider.notifier).toggle(task.id),
            child: Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
                color: task.isCompleted ? color : Colors.transparent,
              ),
              child: task.isCompleted
                  ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
            ),
          ),
          title: Text(task.title,
              style: TextStyle(
                decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                fontWeight: FontWeight.w600,
                color: task.isCompleted ? AppColors.textSecondary : Colors.white)),
          subtitle: Wrap(
            spacing: 6, runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (task.dueDate != null)
                Text('${task.isOverdue ? "OVERDUE • " : ""}'
                    '${DateFormat('MMM d').format(task.dueDate!)}'
                    '${task.dueTime != null ? ' ${task.dueTime}' : ''}',
                    style: TextStyle(color: task.isOverdue ? AppColors.danger : AppColors.textSecondary,
                        fontSize: 12)),
              ...task.tags.take(3).map((t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999)),
                    child: Text('#$t', style: const TextStyle(fontSize: 11, color: AppColors.glow)),
                  )),
            ],
          ),
          trailing: IconButton(
            icon: Icon(task.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: task.isFavorite ? AppColors.warning : AppColors.textSecondary),
            onPressed: () {
              task.isFavorite = !task.isFavorite;
              ref.read(tasksProvider.notifier).upsert(task);
            },
          ),
        ),
      ),
    );
  }
}
