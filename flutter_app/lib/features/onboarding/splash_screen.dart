import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/storage/local_store.dart';
import '../../data/repositories/auth_repository.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrap);
  }

  Future<void> _bootstrap() async {
    final token = await LocalStore.instance.accessToken;
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      context.go('/login');
      return;
    }
    // Try to fetch me (also warms cache); ignore errors so app works offline.
    try {
      await ref.read(authRepositoryProvider).me();
    } catch (_) {}
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.waves_rounded, size: 72, color: Color(0xFF14B8C4)),
            SizedBox(height: 16),
            Text('Flow',
                style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 2)),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Color(0xFF14B8C4)),
          ],
        ),
      ),
    );
  }
}
