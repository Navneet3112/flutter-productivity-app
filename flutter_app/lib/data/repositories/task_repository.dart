import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/storage/local_store.dart';
import '../models/models.dart';

/// Offline-first task repository.
/// Reads always come from Hive; writes go to Hive immediately and then queue
/// a background sync attempt to the server.
class TaskRepository {
  final Dio dio;
  TaskRepository(this.dio);

  final _store = LocalStore.instance;

  List<TaskModel> all() {
    return _store.tasks.values
        .whereType<Map>()
        .map((m) => TaskModel.fromJson(Map<String, dynamic>.from(m)))
        .where((t) => !t.deleted)
        .toList();
  }

  TaskModel? byId(String id) {
    final v = _store.tasks.get(id);
    if (v is Map) return TaskModel.fromJson(Map<String, dynamic>.from(v));
    return null;
  }

  Future<TaskModel> upsert(TaskModel t) async {
    t.updatedAt = DateTime.now().toUtc();
    t.dirty = true;
    if (t.status == TaskStatus.completed && t.completedAt == null) {
      t.completedAt = DateTime.now().toUtc();
      t.progress = 100;
    }
    await _store.tasks.put(t.id, t.toJson());
    _pushBackground(t);
    return t;
  }

  Future<void> delete(String id) async {
    final v = _store.tasks.get(id);
    if (v is Map) {
      final m = Map<String, dynamic>.from(v);
      m['deleted'] = true;
      m['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await _store.tasks.put(id, m);
    }
    try {
      await dio.delete('/tasks/$id');
    } catch (_) {}
  }

  Future<TaskModel> toggle(String id) async {
    final t = byId(id);
    if (t == null) throw StateError('task missing');
    if (t.status == TaskStatus.completed) {
      t.status = TaskStatus.pending;
      t.progress = 0;
      t.completedAt = null;
    } else {
      t.status = TaskStatus.completed;
      t.progress = 100;
      t.completedAt = DateTime.now().toUtc();
    }
    return upsert(t);
  }

  Future<void> _pushBackground(TaskModel t) async {
    try {
      if (t.userId == null) {
        // Try create
        final r = await dio.post('/tasks', data: t.toApi());
        final fresh = TaskModel.fromJson(Map<String, dynamic>.from(r.data));
        await _store.tasks.put(fresh.id, fresh.toJson());
      } else {
        await dio.put('/tasks/${t.id}', data: t.toApi());
      }
      t.dirty = false;
      await _store.tasks.put(t.id, t.toJson());
    } catch (_) {
      // stays dirty for next sync
    }
  }

  /// Full refresh from server (called on startup + pull-to-refresh).
  Future<void> pullAll() async {
    try {
      final r = await dio.get('/tasks');
      final list = (r.data as List)
          .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      // Replace snapshot but keep any local dirty writes newer than server.
      final Map<String, TaskModel> byIdMap = {for (final t in list) t.id: t};
      for (final t in all().where((t) => t.dirty)) {
        byIdMap[t.id] = t;
      }
      await _store.tasks.clear();
      for (final t in byIdMap.values) {
        await _store.tasks.put(t.id, t.toJson());
      }
    } catch (_) {
      // offline — ignore
    }
  }

  Future<Map<String, dynamic>> parseNlp(String text) async {
    final r = await dio.post('/ai/parse', data: {'text': text});
    return Map<String, dynamic>.from(r.data);
  }

  Future<List<String>> breakdown(String title, String? desc) async {
    final r = await dio.post('/ai/breakdown', data: {'title': title, 'description': desc});
    return List<String>.from(r.data['subtasks'] ?? []);
  }
}

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(ref.watch(dioProvider));
});
