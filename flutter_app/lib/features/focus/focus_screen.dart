import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/task_repository.dart';

class FocusScreen extends ConsumerStatefulWidget {
  final String taskId;
  const FocusScreen({super.key, required this.taskId});
  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  int _elapsed = 0;
  bool _running = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_running) setState(() => _elapsed++);
    });
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final task = ref.watch(taskRepositoryProvider).byId(widget.taskId);
    if (task == null) {
      return Scaffold(body: Center(
        child: TextButton(onPressed: () => context.pop(), child: const Text('Task not found — back')),
      ));
    }
    final m = (_elapsed ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsed % 60).toString().padLeft(2, '0');
    final donePct = task.completionPercent;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(children: [
                IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.close)),
                const Spacer(),
                Text('$m:$s', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                IconButton(
                  onPressed: () => setState(() => _running = !_running),
                  icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                ),
              ]),
              const Spacer(),
              CircularPercentIndicator(
                radius: 90, lineWidth: 10,
                percent: donePct.clamp(0.0, 1.0),
                progressColor: AppColors.primary,
                backgroundColor: AppColors.cardDark,
                circularStrokeCap: CircularStrokeCap.round,
                center: Text('${(donePct * 100).round()}%',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 24),
              Text(task.title, textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              if (task.description != null && task.description!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(task.description!, textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 24),
              Expanded(
                child: ListView(
                  children: [
                    for (final s in task.subtasks)
                      CheckboxListTile(
                        value: s.completed,
                        title: Text(s.title),
                        onChanged: (v) async {
                          s.completed = v ?? false;
                          await ref.read(tasksProvider.notifier).upsert(task);
                        },
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (task.status == TaskStatus.completed) {
                    task.status = TaskStatus.pending;
                  } else {
                    task.status = TaskStatus.completed;
                    task.progress = 100;
                    task.completedAt = DateTime.now().toUtc();
                  }
                  await ref.read(tasksProvider.notifier).upsert(task);
                  if (!mounted) return;
                  context.pop();
                },
                icon: const Icon(Icons.check),
                label: Text(task.isCompleted ? 'Mark uncompleted' : 'Complete task'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
