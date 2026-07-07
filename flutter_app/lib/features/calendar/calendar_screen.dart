import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

enum _View { month, week, day, agenda }

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = DateTime.now();
  _View _view = _View.month;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                const Expanded(child: Text('Calendar',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
                DropdownButton<_View>(
                  value: _view,
                  underline: const SizedBox.shrink(),
                  onChanged: (v) => setState(() => _view = v!),
                  items: const [
                    DropdownMenuItem(value: _View.month, child: Text('Month')),
                    DropdownMenuItem(value: _View.week, child: Text('Week')),
                    DropdownMenuItem(value: _View.day, child: Text('Day')),
                    DropdownMenuItem(value: _View.agenda, child: Text('Agenda')),
                  ],
                ),
              ],
            ),
          ),
          if (_view != _View.agenda) _MonthHeader(
            month: _month,
            onPrev: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
            onNext: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
          ),
          if (_view == _View.month)
            _MonthGrid(
              month: _month, selected: _selected, tasks: tasks,
              onSelect: (d) => setState(() => _selected = d),
            ),
          if (_view == _View.week) _WeekStrip(
              selected: _selected, tasks: tasks,
              onSelect: (d) => setState(() => _selected = d)),
          Expanded(
            child: _view == _View.agenda
                ? _AgendaList(tasks: tasks)
                : _DayTaskList(day: _selected, tasks: tasks),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final DateTime month;
  final VoidCallback onPrev, onNext;
  const _MonthHeader({required this.month, required this.onPrev, required this.onNext});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        children: [
          IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
          Expanded(child: Center(
            child: Text(DateFormat('MMMM yyyy').format(month),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          )),
          IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final List<TaskModel> tasks;
  final ValueChanged<DateTime> onSelect;
  const _MonthGrid({required this.month, required this.selected,
      required this.tasks, required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final startOffset = first.weekday % 7; // Sunday-start
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cells = <Widget>[];
    for (final w in const ['S', 'M', 'T', 'W', 'T', 'F', 'S']) {
      cells.add(Center(child: Text(w,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12))));
    }
    for (var i = 0; i < startOffset; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var d = 1; d <= daysInMonth; d++) {
      final date = DateTime(month.year, month.month, d);
      final has = tasks.any((t) => t.dueDate != null &&
          t.dueDate!.year == date.year && t.dueDate!.month == date.month && t.dueDate!.day == date.day);
      final isSel = selected.year == date.year && selected.month == date.month && selected.day == date.day;
      final isToday = DateTime.now().year == date.year &&
          DateTime.now().month == date.month && DateTime.now().day == date.day;
      cells.add(InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(date),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isSel ? AppColors.primary : Colors.transparent,
            border: isToday && !isSel ? Border.all(color: AppColors.primary) : null,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$d', style: TextStyle(
                  color: isSel ? Colors.white : AppColors.textPrimary,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500)),
              if (has) Container(width: 5, height: 5,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: isSel ? Colors.white : AppColors.glow)),
            ],
          ),
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 0.9,
        children: cells,
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  final DateTime selected;
  final List<TaskModel> tasks;
  final ValueChanged<DateTime> onSelect;
  const _WeekStrip({required this.selected, required this.tasks, required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final weekStart = selected.subtract(Duration(days: selected.weekday % 7));
    return SizedBox(
      height: 80,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: 14,
        itemBuilder: (_, i) {
          final d = weekStart.add(Duration(days: i));
          final isSel = selected.year == d.year && selected.month == d.month && selected.day == d.day;
          return InkWell(
            onTap: () => onSelect(d),
            child: Container(
              width: 60,
              margin: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isSel ? AppColors.primary : AppColors.cardDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(DateFormat('EEE').format(d),
                      style: TextStyle(color: isSel ? Colors.white70 : AppColors.textSecondary, fontSize: 12)),
                  Text('${d.day}',
                      style: TextStyle(color: isSel ? Colors.white : AppColors.textPrimary,
                          fontSize: 20, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DayTaskList extends StatelessWidget {
  final DateTime day;
  final List<TaskModel> tasks;
  const _DayTaskList({required this.day, required this.tasks});
  @override
  Widget build(BuildContext context) {
    final list = tasks.where((t) =>
        t.dueDate != null &&
        t.dueDate!.year == day.year &&
        t.dueDate!.month == day.month &&
        t.dueDate!.day == day.day).toList();
    if (list.isEmpty) {
      return Center(child: Text('No tasks on ${DateFormat('MMM d').format(day)}',
          style: const TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final t = list[i];
        return Container(
          decoration: BoxDecoration(color: AppColors.cardDark,
              borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            onTap: () => context.push('/task/${t.id}'),
            title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(t.dueTime ?? 'All day',
                style: const TextStyle(color: AppColors.textSecondary)),
            trailing: Icon(t.isCompleted ? Icons.check_circle_rounded : Icons.chevron_right,
                color: t.isCompleted ? AppColors.success : AppColors.textSecondary),
          ),
        );
      },
    );
  }
}

class _AgendaList extends StatelessWidget {
  final List<TaskModel> tasks;
  const _AgendaList({required this.tasks});
  @override
  Widget build(BuildContext context) {
    final sorted = [...tasks.where((t) => t.dueDate != null)]
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
      itemCount: sorted.length,
      itemBuilder: (_, i) {
        final t = sorted[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(DateFormat('MMM').format(t.dueDate!),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              Text('${t.dueDate!.day}',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ],
          ),
          title: Text(t.title),
          subtitle: Text(t.dueTime ?? '', style: const TextStyle(color: AppColors.textSecondary)),
          onTap: () => context.push('/task/${t.id}'),
        );
      },
    );
  }
}
