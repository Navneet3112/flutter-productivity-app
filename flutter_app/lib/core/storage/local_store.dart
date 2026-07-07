import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Central offline-first storage. Hive boxes hold tasks/habits/etc as JSON maps;
/// secure storage holds JWT tokens.
class LocalStore {
  LocalStore._();
  static final LocalStore instance = LocalStore._();

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  late Box tasks;
  late Box habits;
  late Box habitLogs;
  late Box categories;
  late Box pomodoros;
  late Box meta;              // sync cursor, settings, user profile

  Future<void> init() async {
    tasks = await Hive.openBox('tasks');
    habits = await Hive.openBox('habits');
    habitLogs = await Hive.openBox('habit_logs');
    categories = await Hive.openBox('categories');
    pomodoros = await Hive.openBox('pomodoros');
    meta = await Hive.openBox('meta');
  }

  // ---- Tokens ----
  Future<void> saveTokens(String access, String refresh) async {
    await _secure.write(key: 'access', value: access);
    await _secure.write(key: 'refresh', value: refresh);
  }

  Future<String?> get accessToken async => _secure.read(key: 'access');
  Future<String?> get refreshToken async => _secure.read(key: 'refresh');

  Future<void> clearTokens() async {
    await _secure.delete(key: 'access');
    await _secure.delete(key: 'refresh');
  }

  Future<void> wipe() async {
    await tasks.clear();
    await habits.clear();
    await habitLogs.clear();
    await categories.clear();
    await pomodoros.clear();
    await meta.clear();
    await clearTokens();
  }
}
