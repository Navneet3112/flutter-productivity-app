import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final habits = ref.watch(habitsProvider);

    final total = tasks.length;
    final completed = tasks.where((t) => t.isCompleted).length;
    final rate = total == 0 ? 0.0 : completed / total;
    final overdue = tasks.where((t) => t.isOverdue).length;

    // Last 7 days completion
    final today = DateTime.now();
    final days = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    final daily = days.map((d) => tasks.where((t) =>
        t.completedAt != null &&
        t.completedAt!.year == d.year &&
        t.completedAt!.month == d.month &&
        t.completedAt!.day == d.day).length).toList();

    // Category distribution
    final byCat = <String, int>{};
    for (final t in tasks) {
      final k = t.categoryId ?? 'None';
      byCat[k] = (byCat[k] ?? 0) + 1;
    }
    final categories = ref.watch(categoriesProvider);
    String catName(String id) =>
        categories.where((c) => c.id == id).firstOrNull?.name ?? id;

    // Best hour / day
    final hourCounts = List.filled(24, 0);
    final weekdayCounts = List.filled(7, 0);
    for (final t in tasks.where((t) => t.isCompleted && t.completedAt != null)) {
      hourCounts[t.completedAt!.hour]++;
      weekdayCounts[(t.completedAt!.weekday - 1) % 7]++;
    }
    int bestHour = 0, bestWeekday = 0, hMax = 0, wMax = 0;
    for (var i = 0; i < 24; i++) {
      if (hourCounts[i] > hMax) { hMax = hourCounts[i]; bestHour = i; }
    }
    for (var i = 0; i < 7; i++) {
      if (weekdayCounts[i] > wMax) { wMax = weekdayCounts[i]; bestWeekday = i; }
    }
    const weekdayNames = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    final longestStreak = habits.fold<int>(0, (m, h) => h.longestStreak > m ? h.longestStreak : m);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
        children: [
          const Text('Statistics',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Completion', value: '${(rate * 100).round()}%',
                  color: AppColors.success, icon: Icons.check_circle_rounded)),
              const SizedBox(width: 12),
              Expanded(child: _Stat(label: 'Completed', value: '$completed',
                  color: AppColors.primary, icon: Icons.task_alt_rounded)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Overdue', value: '$overdue',
                  color: AppColors.danger, icon: Icons.error_outline_rounded)),
              const SizedBox(width: 12),
              Expanded(child: _Stat(label: 'Longest streak', value: '$longestStreak',
                  color: AppColors.warning, icon: Icons.local_fire_department_rounded)),
            ],
          ),
          const SizedBox(height: 24),
          _ChartCard(title: 'Completed last 7 days',
              child: SizedBox(height: 180, child: _WeekBars(days: days, values: daily))),
          const SizedBox(height: 16),
          _ChartCard(title: 'Best time',
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(child: _Metric(label: 'Most productive hour',
                        value: hMax > 0 ? '${bestHour.toString().padLeft(2, '0')}:00' : '—')),
                    Expanded(child: _Metric(label: 'Most productive day',
                        value: wMax > 0 ? weekdayNames[bestWeekday] : '—')),
                  ],
                ),
              ),
          ),
          const SizedBox(height: 16),
          if (byCat.isNotEmpty)
            _ChartCard(title: 'By category',
              child: SizedBox(height: 180, child: PieChart(PieChartData(
                sections: byCat.entries.take(6).map((e) {
                  const palette = [AppColors.primary, AppColors.secondary, AppColors.glow,
                      AppColors.warning, AppColors.success, AppColors.danger];
                  final idx = byCat.keys.toList().indexOf(e.key) % palette.length;
                  return PieChartSectionData(
                    value: e.value.toDouble(),
                    title: '${e.value}',
                    color: palette[idx],
                    radius: 60,
                    titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  );
                }).toList(),
                sectionsSpace: 3, centerSpaceRadius: 30,
              ))),
            ),
          const SizedBox(height: 16),
          _ChartCard(title: 'Legend', child: Wrap(
            spacing: 8, runSpacing: 8,
            children: byCat.keys.take(6).map((k) => Chip(label: Text(catName(k)))).toList(),
          )),
        ],
      ),
    );
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _Stat({required this.label, required this.value, required this.color, required this.icon});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartCard({required this.title, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label, value;
  const _Metric({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ],
    );
  }
}

class _WeekBars extends StatelessWidget {
  final List<DateTime> days;
  final List<int> values;
  const _WeekBars({required this.days, required this.values});
  @override
  Widget build(BuildContext context) {
    final maxV = (values.reduce((a, b) => a > b ? a : b)).clamp(1, 999);
    return BarChart(BarChartData(
      alignment: BarChartAlignment.spaceAround,
      maxY: maxV.toDouble() + 1,
      titlesData: FlTitlesData(
        show: true,
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(
          showTitles: true, reservedSize: 26,
          getTitlesWidget: (v, meta) {
            final i = v.toInt();
            if (i < 0 || i >= days.length) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(DateFormat('E').format(days[i]),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
            );
          },
        )),
      ),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      barGroups: [
        for (var i = 0; i < days.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: values[i].toDouble(),
              color: AppColors.primary,
              width: 16,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ]),
      ],
    ));
  }
}
