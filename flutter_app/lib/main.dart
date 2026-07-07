// Entry point for Flow productivity app.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:home_widget/home_widget.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/storage/local_store.dart';
import 'core/notifications/notification_service.dart';
import 'core/widgets/widget_sync.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
  ));

  await Hive.initFlutter();
  await LocalStore.instance.init();
  await NotificationService.instance.init();

  // Advertise the widget provider package to home_widget.
  await HomeWidget.setAppGroupId('group.com.flow.productivity');

  runApp(const ProviderScope(child: FlowApp()));
}

class FlowApp extends ConsumerStatefulWidget {
  const FlowApp({super.key});
  @override
  ConsumerState<FlowApp> createState() => _FlowAppState();
}

class _FlowAppState extends ConsumerState<FlowApp> {
  ProviderSubscription? _tasksSub;
  ProviderSubscription? _habitsSub;

  @override
  void initState() {
    super.initState();
    // Push data to the Android home widget whenever tasks or habits change.
    _tasksSub = ref.listenManual(tasksProvider, (_, __) => WidgetSyncService.push(ref));
    _habitsSub = ref.listenManual(habitsProvider, (_, __) => WidgetSyncService.push(ref));
  }

  @override
  void dispose() {
    _tasksSub?.close();
    _habitsSub?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return DynamicColorBuilder(
      builder: (light, dark) {
        return MaterialApp.router(
          title: 'Flow',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(light),
          darkTheme: AppTheme.dark(dark),
          themeMode: ThemeMode.dark, // Flow is dark-first
          routerConfig: router,
        );
      },
    );
  }
}
