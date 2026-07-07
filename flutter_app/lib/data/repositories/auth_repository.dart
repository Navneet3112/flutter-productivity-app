import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_store.dart';

/// Auth repository — handles login/register/refresh/me and persists tokens.
class AuthRepository {
  final Dio dio;
  AuthRepository(this.dio);

  Future<Map<String, dynamic>> register(String email, String password, String name) async {
    final r = await dio.post('/auth/register', data: {
      'email': email, 'password': password, 'name': name,
    });
    await LocalStore.instance.saveTokens(
        r.data['access_token'], r.data['refresh_token']);
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final r = await dio.post('/auth/login', data: {
      'email': email, 'password': password,
    });
    await LocalStore.instance.saveTokens(
        r.data['access_token'], r.data['refresh_token']);
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>?> me() async {
    try {
      final r = await dio.get('/auth/me');
      LocalStore.instance.meta.put('user', r.data);
      return r.data as Map<String, dynamic>;
    } on DioException {
      final cached = LocalStore.instance.meta.get('user');
      return cached is Map ? Map<String, dynamic>.from(cached) : null;
    }
  }

  Future<void> logout() async {
    await LocalStore.instance.wipe();
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(dioProvider));
});
