import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'core/app_info.dart';
import 'core/telemetry/firebase_telemetry.dart';
import 'core/telemetry/telemetry.dart';
import 'router/app_router.dart';
import 'data/prefs.dart';
import 'pages/settings_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final package = await PackageInfo.fromPlatform();
  final appInfo = AppInfo(
    version: package.version,
    buildNumber: package.buildNumber,
    platform: AppInfo.describePlatform(
      kIsWeb ? '' : Platform.operatingSystemVersion,
    ),
  );

  // Week 14: Firebase.initializeApp() lebih dulu, baru pasang handler error.
  final telemetry = await initTelemetry(
    appVersion: appInfo.version,
    buildNumber: appInfo.buildNumber,
  );

  // Setara FirebaseCrashlytics.instance.recordFlutterFatalError, tetapi
  // pesan error disamarkan dulu (lihat FirebaseTelemetry.recordError).
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    telemetry.recordFlutterError(details);
  };
  // Error async di luar framework Flutter.
  PlatformDispatcher.instance.onError = (error, stack) {
    telemetry.recordError(error, stack, fatal: true);
    return true;
  };

  final prefs = PrefsRepository();
  await prefs.markOpenedNow();
  runApp(
    ProviderScope(
      overrides: [
        telemetryProvider.overrideWithValue(telemetry),
        appInfoProvider.overrideWithValue(appInfo),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final isDark = ref.watch(darkModeProvider).value ?? false;

    return MaterialApp.router(
      title: 'Catatan Beta',
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
    );
  }
}
