import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_store.dart';

/// Change this to your backend endpoint. In production use `--dart-define`:
///   flutter run --dart-define=API_BASE=https://api.your-domain.com
const kApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'http://10.0.2.2:8001', // Android emulator -> host localhost
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    baseUrl: '$kApiBase/api',
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    contentType: 'application/json',
  ));

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      final token = await LocalStore.instance.accessToken;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    },
    onError: (err, handler) async {
      // Attempt refresh on 401
      if (err.response?.statusCode == 401) {
        final refresh = await LocalStore.instance.refreshToken;
        if (refresh != null && refresh.isNotEmpty) {
          try {
            final fresh = Dio(BaseOptions(baseUrl: '$kApiBase/api'));
            final r = await fresh.post('/auth/refresh',
                data: {'refresh_token': refresh});
            final access = r.data['access_token'] as String;
            final newRefresh = r.data['refresh_token'] as String;
            await LocalStore.instance.saveTokens(access, newRefresh);
            final req = err.requestOptions;
            req.headers['Authorization'] = 'Bearer $access';
            final retry = await dio.fetch(req);
            return handler.resolve(retry);
          } catch (_) {
            await LocalStore.instance.clearTokens();
          }
        }
      }
      handler.next(err);
    },
  ));
  return dio;
});
