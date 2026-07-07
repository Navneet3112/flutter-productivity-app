import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:csv/csv.dart';

import '../../core/providers.dart';
import '../../core/storage/local_store.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/auth_repository.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Map<String, dynamic>? _user;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final u = await ref.read(authRepositoryProvider).me();
      if (mounted) setState(() => _user = u);
    });
  }

  Future<void> _exportJson() async {
    final tasks = LocalStore.instance.tasks.values.toList();
    final habits = LocalStore.instance.habits.values.toList();
    final data = {
      'exported_at': DateTime.now().toIso8601String(),
      'tasks': tasks, 'habits': habits,
    };
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/flow_export.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    await Share.shareXFiles([XFile(file.path)], text: 'Flow backup');
  }

  Future<void> _exportCsv() async {
    final rows = [
      ['id', 'title', 'priority', 'status', 'due_date', 'tags'],
      ...ref.read(tasksProvider).map((t) => [
            t.id, t.title, t.priority.name, statusToStr(t.status),
            t.dueDate?.toIso8601String() ?? '', t.tags.join('|'),
          ]),
    ];
    final csv = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/flow_tasks.csv');
    await file.writeAsString(csv);
    await Share.shareXFiles([XFile(file.path)], text: 'Flow tasks CSV');
  }

  Future<void> _logout() async {
    await ref.read(authRepositoryProvider).logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_user != null) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primary,
                    radius: 26,
                    child: Text(
                      (_user!['name'] as String).substring(0, 1).toUpperCase(),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_user!['name'] ?? '',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(_user!['email'] ?? '',
                            style: const TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            _pill('Level ${_user!['level'] ?? 1}', AppColors.warning),
                            const SizedBox(width: 6),
                            _pill('${_user!['xp'] ?? 0} XP', AppColors.primary),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          _section('Data'),
          _tile(Icons.cloud_sync_rounded, 'Sync now', () async {
            await ref.read(tasksProvider.notifier).refresh();
            await ref.read(habitsProvider.notifier).refresh();
            await ref.read(categoriesProvider.notifier).refresh();
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Synced')));
            }
          }),
          _tile(Icons.file_download_outlined, 'Export JSON backup', _exportJson),
          _tile(Icons.table_chart_outlined, 'Export tasks CSV', _exportCsv),
          const SizedBox(height: 12),
          _section('Account'),
          _tile(Icons.logout_rounded, 'Log out', _logout, danger: true),
          const SizedBox(height: 24),
          const Center(child: Text('Flow • v1.0.0',
              style: TextStyle(color: AppColors.textSecondary))),
        ],
      ),
    );
  }

  Widget _pill(String text, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
    child: Text(text, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
  );

  Widget _section(String s) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(s.toUpperCase(),
        style: const TextStyle(color: AppColors.textSecondary,
            fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
  );

  Widget _tile(IconData icon, String title, VoidCallback onTap, {bool danger = false}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: AppColors.cardDark, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: danger ? AppColors.danger : AppColors.primary),
        title: Text(title, style: TextStyle(color: danger ? AppColors.danger : Colors.white,
            fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      ),
    );
  }
}
