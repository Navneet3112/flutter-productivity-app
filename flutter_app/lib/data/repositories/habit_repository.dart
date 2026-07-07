import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/storage/local_store.dart';
import '../models/models.dart';

class HabitRepository {
  final Dio dio;
  HabitRepository(this.dio);
  final _store = LocalStore.instance;

  List<HabitModel> all() => _store.habits.values
      .whereType<Map>()
      .map((m) => HabitModel.fromJson(Map<String, dynamic>.from(m)))
      .where((h) => !h.deleted)
      .toList();

  List<HabitLogModel> logs(String habitId) => _store.habitLogs.values
      .whereType<Map>()
      .map((m) => HabitLogModel.fromJson(Map<String, dynamic>.from(m)))
      .where((l) => l.habitId == habitId)
      .toList();

  bool loggedToday(String habitId) {
    final d = _today();
    return logs(habitId).any((l) => l.date == d);
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  Future<HabitModel> upsert(HabitModel h) async {
    h.updatedAt = DateTime.now().toUtc();
    await _store.habits.put(h.id, h.toJson());
    try {
      final api = {
        'name': h.name, 'icon': h.icon, 'color': h.color,
        'frequency': h.frequency.name, 'target_per_period': h.targetPerPeriod,
        'reminder_time': h.reminderTime, 'category_id': h.categoryId, 'notes': h.notes,
      };
      final r = await dio.post('/habits', data: api);
      final fresh = HabitModel.fromJson(Map<String, dynamic>.from(r.data));
      await _store.habits.delete(h.id);
      await _store.habits.put(fresh.id, fresh.toJson());
      return fresh;
    } catch (_) {}
    return h;
  }

  Future<void> logToday(String habitId) async {
    final d = _today();
    final entry = HabitLogModel(habitId: habitId, date: d);
    await _store.habitLogs.put('${habitId}_$d', entry.toJson());
    // Recompute streak locally
    final dates = logs(habitId).map((l) => l.date).toSet();
    var streak = 0;
    var cur = DateTime.now();
    while (dates.contains(_iso(cur))) {
      streak++;
      cur = cur.subtract(const Duration(days: 1));
    }
    final h = all().firstWhere((h) => h.id == habitId,
        orElse: () => HabitModel(name: ''));
    if (h.name.isNotEmpty) {
      h.currentStreak = streak;
      if (streak > h.longestStreak) h.longestStreak = streak;
      await _store.habits.put(h.id, h.toJson());
    }
    try {
      await dio.post('/habits/$habitId/log');
    } catch (_) {}
  }

  String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> delete(String id) async {
    await _store.habits.delete(id);
    try {
      await dio.delete('/habits/$id');
    } catch (_) {}
  }

  Future<void> pullAll() async {
    try {
      final r = await dio.get('/habits');
      await _store.habits.clear();
      for (final e in (r.data as List)) {
        final h = HabitModel.fromJson(Map<String, dynamic>.from(e));
        await _store.habits.put(h.id, h.toJson());
        // pull logs
        try {
          final rl = await dio.get('/habits/${h.id}/logs');
          for (final l in (rl.data as List)) {
            final log = HabitLogModel.fromJson(Map<String, dynamic>.from(l));
            await _store.habitLogs.put('${log.habitId}_${log.date}', log.toJson());
          }
        } catch (_) {}
      }
    } catch (_) {}
  }
}

class CategoryRepository {
  final Dio dio;
  CategoryRepository(this.dio);
  final _store = LocalStore.instance;

  List<CategoryModel> all() => _store.categories.values
      .whereType<Map>()
      .map((m) => CategoryModel.fromJson(Map<String, dynamic>.from(m)))
      .where((c) => !c.deleted)
      .toList();

  CategoryModel? byId(String? id) {
    if (id == null) return null;
    return all().where((c) => c.id == id).firstOrNull;
  }

  Future<void> pullAll() async {
    try {
      final r = await dio.get('/categories');
      await _store.categories.clear();
      for (final e in (r.data as List)) {
        final c = CategoryModel.fromJson(Map<String, dynamic>.from(e));
        await _store.categories.put(c.id, c.toJson());
      }
    } catch (_) {}
  }

  Future<CategoryModel> create(String name, String color, String icon) async {
    final r = await dio.post('/categories',
        data: {'name': name, 'color': color, 'icon': icon});
    final c = CategoryModel.fromJson(Map<String, dynamic>.from(r.data));
    await _store.categories.put(c.id, c.toJson());
    return c;
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository(ref.watch(dioProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(dioProvider));
});
