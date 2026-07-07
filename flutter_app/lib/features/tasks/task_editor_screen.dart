import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/notifications/notification_service.dart';
import '../../data/models/models.dart';
import '../../data/repositories/task_repository.dart';

class TaskEditorScreen extends ConsumerStatefulWidget {
  final String? taskId;
  const TaskEditorScreen({super.key, this.taskId});
  @override
  ConsumerState<TaskEditorScreen> createState() => _TaskEditorScreenState();
}

class _TaskEditorScreenState extends ConsumerState<TaskEditorScreen> {
  late TaskModel _task;
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _nlpCtrl = TextEditingController();
  bool _aiBusy = false;

  @override
  void initState() {
    super.initState();
    if (widget.taskId != null) {
      final existing = ref.read(taskRepositoryProvider).byId(widget.taskId!);
      _task = existing ?? TaskModel(title: '');
    } else {
      _task = TaskModel(title: '');
    }
    _titleCtrl.text = _task.title;
    _descCtrl.text = _task.description ?? '';
    _notesCtrl.text = _task.notes ?? '';
  }

  Future<void> _pickDate() async {
    final res = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _task.dueDate ?? DateTime.now(),
    );
    if (res != null) setState(() => _task.dueDate = res);
  }

  Future<void> _pickTime() async {
    final res = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (res != null) {
      setState(() => _task.dueTime =
          '${res.hour.toString().padLeft(2, '0')}:${res.minute.toString().padLeft(2, '0')}');
    }
  }

  Future<void> _runNlp() async {
    if (_nlpCtrl.text.trim().isEmpty) return;
    setState(() => _aiBusy = true);
    try {
      final res = await ref.read(taskRepositoryProvider).parseNlp(_nlpCtrl.text.trim());
      if (!mounted) return;
      setState(() {
        _titleCtrl.text = res['title'] ?? _nlpCtrl.text;
        _task.title = _titleCtrl.text;
        _task.priority = priorityFromStr(res['priority']);
        _task.tags = List<String>.from(res['tags'] ?? []);
        if (res['due_date'] != null) _task.dueDate = DateTime.tryParse(res['due_date']);
        _task.dueTime = res['due_time'];
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('AI parse failed — try again when online')));
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _aiBreakdown() async {
    setState(() => _aiBusy = true);
    try {
      final subs = await ref.read(taskRepositoryProvider)
          .breakdown(_titleCtrl.text.trim(), _descCtrl.text.trim());
      if (!mounted) return;
      setState(() {
        _task.subtasks = [
          for (var i = 0; i < subs.length; i++) Subtask(title: subs[i], order: i)
        ];
      });
    } catch (_) {} finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a title')));
      return;
    }
    _task.title = _titleCtrl.text.trim();
    _task.description = _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim();
    _task.notes = _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim();
    await ref.read(tasksProvider.notifier).upsert(_task);
    if (_task.reminderAt != null) {
      await NotificationService.instance.scheduleTaskReminder(
        id: _task.id.hashCode & 0x7fffffff,
        title: 'Reminder', body: _task.title,
        when: _task.reminderAt!,
      );
    }
    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.taskId != null ? 'Edit task' : 'New task'),
        actions: [
          if (widget.taskId != null)
            IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(tasksProvider.notifier).remove(_task.id);
                  if (!mounted) return;
                  context.pop();
                }),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                Row(children: const [
                  Icon(Icons.auto_awesome, color: AppColors.glow, size: 18),
                  SizedBox(width: 8),
                  Text('Ask AI', style: TextStyle(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: _nlpCtrl,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Finish resume tomorrow 7 PM high priority #placement'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _aiBusy ? null : _runNlp,
                        icon: _aiBusy
                            ? const SizedBox(width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.magic_button_outlined),
                        label: const Text('Parse'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _aiBusy || _titleCtrl.text.trim().isEmpty ? null : _aiBreakdown,
                        icon: const Icon(Icons.list_alt_rounded),
                        label: const Text('Break down'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(controller: _titleCtrl,
              decoration: const InputDecoration(hintText: 'Title')),
          const SizedBox(height: 12),
          TextField(controller: _descCtrl, maxLines: 2,
              decoration: const InputDecoration(hintText: 'Description')),
          const SizedBox(height: 12),
          TextField(controller: _notesCtrl, maxLines: 4,
              decoration: const InputDecoration(hintText: 'Notes (supports **markdown**)')),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event_rounded),
                label: Text(_task.dueDate == null
                    ? 'Set date' : DateFormat('EEE, MMM d').format(_task.dueDate!)),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule_rounded),
                label: Text(_task.dueTime ?? 'Set time'),
              )),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Priority', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final p in Priority.values)
              ChoiceChip(
                label: Text(p.name),
                selected: _task.priority == p,
                onSelected: (_) => setState(() => _task.priority = p),
                showCheckmark: false,
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Category', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categories)
              ChoiceChip(
                label: Text(c.name),
                selected: _task.categoryId == c.id,
                onSelected: (_) => setState(() =>
                    _task.categoryId = _task.categoryId == c.id ? null : c.id),
                showCheckmark: false,
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Tags', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ..._task.tags.map((t) => InputChip(
                  label: Text('#$t'),
                  onDeleted: () => setState(() => _task.tags.remove(t)),
                )),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: const Text('Add tag'),
              onPressed: () async {
                final ctrl = TextEditingController();
                final tag = await showDialog<String>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('New tag'),
                    content: TextField(controller: ctrl, autofocus: true,
                        decoration: const InputDecoration(hintText: 'tag')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                      ElevatedButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()),
                          child: const Text('Add')),
                    ],
                  ),
                );
                if (tag != null && tag.isNotEmpty) {
                  setState(() => _task.tags.add(tag.replaceAll('#', '')));
                }
              },
            ),
          ]),
          const SizedBox(height: 20),
          const Text('Subtasks', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ..._task.subtasks.map((s) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: s.completed,
                title: Text(s.title),
                onChanged: (v) => setState(() => s.completed = v ?? false),
                secondary: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _task.subtasks.remove(s)),
                ),
              )),
          TextButton.icon(
            onPressed: () async {
              final ctrl = TextEditingController();
              final title = await showDialog<String>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('New subtask'),
                  content: TextField(controller: ctrl, autofocus: true),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                    ElevatedButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()),
                        child: const Text('Add')),
                  ],
                ),
              );
              if (title != null && title.isNotEmpty) {
                setState(() => _task.subtasks.add(Subtask(title: title)));
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Add subtask'),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pin to top'),
            value: _task.isPinned,
            onChanged: (v) => setState(() => _task.isPinned = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Favorite'),
            value: _task.isFavorite,
            onChanged: (v) => setState(() => _task.isFavorite = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Archive'),
            value: _task.isArchived,
            onChanged: (v) => setState(() => _task.isArchived = v),
          ),
          const SizedBox(height: 8),
          if (widget.taskId != null)
            OutlinedButton.icon(
              onPressed: () => context.push('/focus/${_task.id}'),
              icon: const Icon(Icons.center_focus_strong_rounded),
              label: const Text('Enter focus mode'),
            ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
