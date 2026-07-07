import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/models.dart';
import '../../data/repositories/task_repository.dart';
import '../../data/repositories/habit_repository.dart';

/// Central providers.

final tasksProvider =
    StateNotifierProvider<TasksNotifier, List<TaskModel>>((ref) {
  return TasksNotifier(ref.watch(taskRepositoryProvider));
});

class TasksNotifier extends StateNotifier<List<TaskModel>> {
  final TaskRepository repo;
  TasksNotifier(this.repo) : super(repo.all()) {
    refresh();
  }

  Future<void> refresh() async {
    await repo.pullAll();
    state = repo.all();
  }

  Future<void> upsert(TaskModel t) async {
    await repo.upsert(t);
    state = repo.all();
  }

  Future<void> toggle(String id) async {
    await repo.toggle(id);
    state = repo.all();
  }

  Future<void> remove(String id) async {
    await repo.delete(id);
    state = repo.all();
  }
}

final habitsProvider =
    StateNotifierProvider<HabitsNotifier, List<HabitModel>>((ref) {
  return HabitsNotifier(ref.watch(habitRepositoryProvider));
});

class HabitsNotifier extends StateNotifier<List<HabitModel>> {
  final HabitRepository repo;
  HabitsNotifier(this.repo) : super(repo.all()) {
    refresh();
  }

  Future<void> refresh() async {
    await repo.pullAll();
    state = repo.all();
  }

  Future<void> upsert(HabitModel h) async {
    await repo.upsert(h);
    state = repo.all();
  }

  Future<void> logToday(String id) async {
    await repo.logToday(id);
    state = repo.all();
  }

  Future<void> remove(String id) async {
    await repo.delete(id);
    state = repo.all();
  }
}

final categoriesProvider =
    StateNotifierProvider<CategoriesNotifier, List<CategoryModel>>((ref) {
  return CategoriesNotifier(ref.watch(categoryRepositoryProvider));
});

class CategoriesNotifier extends StateNotifier<List<CategoryModel>> {
  final CategoryRepository repo;
  CategoriesNotifier(this.repo) : super(repo.all()) {
    refresh();
  }

  Future<void> refresh() async {
    await repo.pullAll();
    state = repo.all();
  }

  Future<void> create(String name, String color, String icon) async {
    await repo.create(name, color, icon);
    state = repo.all();
  }
}

/// Derived selectors
final todayTasksProvider = Provider<List<TaskModel>>((ref) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day);
  final end = start.add(const Duration(days: 1));
  return ref.watch(tasksProvider).where((t) {
    if (t.status == TaskStatus.completed && t.completedAt != null) {
      return t.completedAt!.isAfter(start) && t.completedAt!.isBefore(end);
    }
    if (t.dueDate == null) return false;
    return t.dueDate!.isAfter(start.subtract(const Duration(seconds: 1))) &&
        t.dueDate!.isBefore(end);
  }).toList();
});

final overdueTasksProvider = Provider<List<TaskModel>>((ref) {
  return ref.watch(tasksProvider).where((t) => t.isOverdue).toList();
});
