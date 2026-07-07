import 'package:uuid/uuid.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

enum Priority { low, medium, high }
enum TaskStatus { pending, inProgress, completed, cancelled, archived }
enum Recurrence { none, daily, weekly, monthly, yearly, weekdays, custom }
enum HabitFrequency { daily, weekly, monthly }

String priorityToStr(Priority p) => p.name.replaceAll('inProgress', 'in_progress');
Priority priorityFromStr(String? s) =>
    Priority.values.firstWhere((p) => p.name == (s ?? 'medium'), orElse: () => Priority.medium);

String statusToStr(TaskStatus s) =>
    s == TaskStatus.inProgress ? 'in_progress' : s.name;
TaskStatus statusFromStr(String? s) {
  switch (s) {
    case 'in_progress': return TaskStatus.inProgress;
    case 'completed':   return TaskStatus.completed;
    case 'cancelled':   return TaskStatus.cancelled;
    case 'archived':    return TaskStatus.archived;
    default:            return TaskStatus.pending;
  }
}

class Subtask {
  final String id;
  String title;
  bool completed;
  int order;
  Subtask({String? id, required this.title, this.completed = false, this.order = 0})
      : id = id ?? newId();
  factory Subtask.fromJson(Map j) => Subtask(
      id: j['id'], title: j['title'] ?? '',
      completed: j['completed'] ?? false, order: (j['order'] ?? 0) as int);
  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'completed': completed, 'order': order};
}

class TaskModel {
  String id;
  String? userId;
  String title;
  String? description;
  String? notes;
  String? categoryId;
  Priority priority;
  List<String> tags;
  DateTime? dueDate;
  String? dueTime;
  DateTime? reminderAt;
  Recurrence recurrence;
  int? estimatedMinutes;
  int? actualMinutes;
  int progress;
  List<Subtask> subtasks;
  List<Subtask> checklist;
  TaskStatus status;
  bool isFavorite;
  bool isPinned;
  bool isArchived;
  String? colorLabel;
  DateTime? completedAt;
  DateTime createdAt;
  DateTime updatedAt;
  bool deleted;
  bool dirty; // pending sync

  TaskModel({
    String? id,
    this.userId,
    required this.title,
    this.description,
    this.notes,
    this.categoryId,
    this.priority = Priority.medium,
    List<String>? tags,
    this.dueDate,
    this.dueTime,
    this.reminderAt,
    this.recurrence = Recurrence.none,
    this.estimatedMinutes,
    this.actualMinutes,
    this.progress = 0,
    List<Subtask>? subtasks,
    List<Subtask>? checklist,
    this.status = TaskStatus.pending,
    this.isFavorite = false,
    this.isPinned = false,
    this.isArchived = false,
    this.colorLabel,
    this.completedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deleted = false,
    this.dirty = false,
  })  : id = id ?? newId(),
        tags = tags ?? [],
        subtasks = subtasks ?? [],
        checklist = checklist ?? [],
        createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  bool get isCompleted => status == TaskStatus.completed;
  bool get isOverdue =>
      !isCompleted && dueDate != null && dueDate!.isBefore(DateTime.now());
  double get completionPercent {
    if (subtasks.isEmpty) return isCompleted ? 1.0 : progress / 100.0;
    final done = subtasks.where((s) => s.completed).length;
    return done / subtasks.length;
  }

  factory TaskModel.fromJson(Map j) => TaskModel(
        id: j['id'],
        userId: j['user_id'],
        title: j['title'] ?? '',
        description: j['description'],
        notes: j['notes'],
        categoryId: j['category_id'],
        priority: priorityFromStr(j['priority']),
        tags: List<String>.from(j['tags'] ?? []),
        dueDate: j['due_date'] != null ? DateTime.tryParse(j['due_date'].toString()) : null,
        dueTime: j['due_time'],
        reminderAt: j['reminder_at'] != null ? DateTime.tryParse(j['reminder_at'].toString()) : null,
        recurrence: Recurrence.values.firstWhere(
            (r) => r.name == (j['recurrence'] ?? 'none'),
            orElse: () => Recurrence.none),
        estimatedMinutes: j['estimated_minutes'],
        actualMinutes: j['actual_minutes'],
        progress: (j['progress'] ?? 0) as int,
        subtasks: (j['subtasks'] as List? ?? []).map((e) => Subtask.fromJson(e)).toList(),
        checklist: (j['checklist'] as List? ?? []).map((e) => Subtask.fromJson(e)).toList(),
        status: statusFromStr(j['status']),
        isFavorite: j['is_favorite'] ?? false,
        isPinned: j['is_pinned'] ?? false,
        isArchived: j['is_archived'] ?? false,
        colorLabel: j['color_label'],
        completedAt: j['completed_at'] != null ? DateTime.tryParse(j['completed_at'].toString()) : null,
        createdAt: DateTime.tryParse((j['created_at'] ?? '').toString()) ?? DateTime.now().toUtc(),
        updatedAt: DateTime.tryParse((j['updated_at'] ?? '').toString()) ?? DateTime.now().toUtc(),
        deleted: j['deleted'] ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'description': description,
        'notes': notes,
        'category_id': categoryId,
        'priority': priorityToStr(priority),
        'tags': tags,
        'due_date': dueDate?.toIso8601String(),
        'due_time': dueTime,
        'reminder_at': reminderAt?.toIso8601String(),
        'recurrence': recurrence.name,
        'estimated_minutes': estimatedMinutes,
        'actual_minutes': actualMinutes,
        'progress': progress,
        'subtasks': subtasks.map((s) => s.toJson()).toList(),
        'checklist': checklist.map((s) => s.toJson()).toList(),
        'status': statusToStr(status),
        'is_favorite': isFavorite,
        'is_pinned': isPinned,
        'is_archived': isArchived,
        'color_label': colorLabel,
        'completed_at': completedAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted': deleted,
      };

  Map<String, dynamic> toApi() {
    final m = toJson();
    m.remove('user_id');
    m.remove('deleted');
    m.remove('created_at');
    m.remove('updated_at');
    m.remove('completed_at');
    return m;
  }
}

class CategoryModel {
  final String id;
  String name;
  String icon;
  String color;
  bool isDefault;
  bool deleted;
  DateTime updatedAt;

  CategoryModel({
    String? id,
    required this.name,
    this.icon = 'folder',
    this.color = '#14B8C4',
    this.isDefault = false,
    this.deleted = false,
    DateTime? updatedAt,
  })  : id = id ?? newId(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  factory CategoryModel.fromJson(Map j) => CategoryModel(
        id: j['id'],
        name: j['name'] ?? '',
        icon: j['icon'] ?? 'folder',
        color: j['color'] ?? '#14B8C4',
        isDefault: j['is_default'] ?? false,
        deleted: j['deleted'] ?? false,
        updatedAt: DateTime.tryParse((j['updated_at'] ?? '').toString()) ?? DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'is_default': isDefault,
        'deleted': deleted,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class HabitModel {
  final String id;
  String name;
  String icon;
  String color;
  HabitFrequency frequency;
  int targetPerPeriod;
  String? reminderTime;
  String? categoryId;
  String? notes;
  int currentStreak;
  int longestStreak;
  bool deleted;
  DateTime updatedAt;

  HabitModel({
    String? id,
    required this.name,
    this.icon = 'check_circle',
    this.color = '#4FD1C5',
    this.frequency = HabitFrequency.daily,
    this.targetPerPeriod = 1,
    this.reminderTime,
    this.categoryId,
    this.notes,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.deleted = false,
    DateTime? updatedAt,
  })  : id = id ?? newId(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  factory HabitModel.fromJson(Map j) => HabitModel(
        id: j['id'],
        name: j['name'] ?? '',
        icon: j['icon'] ?? 'check_circle',
        color: j['color'] ?? '#4FD1C5',
        frequency: HabitFrequency.values.firstWhere(
            (f) => f.name == (j['frequency'] ?? 'daily'),
            orElse: () => HabitFrequency.daily),
        targetPerPeriod: j['target_per_period'] ?? 1,
        reminderTime: j['reminder_time'],
        categoryId: j['category_id'],
        notes: j['notes'],
        currentStreak: j['current_streak'] ?? 0,
        longestStreak: j['longest_streak'] ?? 0,
        deleted: j['deleted'] ?? false,
        updatedAt: DateTime.tryParse((j['updated_at'] ?? '').toString()) ?? DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'frequency': frequency.name,
        'target_per_period': targetPerPeriod,
        'reminder_time': reminderTime,
        'category_id': categoryId,
        'notes': notes,
        'current_streak': currentStreak,
        'longest_streak': longestStreak,
        'deleted': deleted,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class HabitLogModel {
  final String id;
  final String habitId;
  final String date;
  final int count;
  HabitLogModel({String? id, required this.habitId, required this.date, this.count = 1})
      : id = id ?? newId();
  factory HabitLogModel.fromJson(Map j) => HabitLogModel(
      id: j['id'], habitId: j['habit_id'], date: j['date'], count: j['count'] ?? 1);
  Map<String, dynamic> toJson() =>
      {'id': id, 'habit_id': habitId, 'date': date, 'count': count};
}
