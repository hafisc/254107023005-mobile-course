import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../../domain/usecases/redact_for_logs.dart';
import 'telemetry.dart';
import 'telemetry_event.dart';

/// Kirim telemetry dari build debug hanya bila diminta eksplisit:
/// `--dart-define=TELEMETRY_IN_DEBUG=true`.
const _telemetryInDebug = bool.fromEnvironment('TELEMETRY_IN_DEBUG');

class FirebaseTelemetry extends Telemetry {
  FirebaseTelemetry(this._crashlytics, this._analytics);

  final FirebaseCrashlytics _crashlytics;
  final FirebaseAnalytics _analytics;

  @override
  bool get isActive => true;

  @override
  String get backendName => 'Firebase Crashlytics + Analytics';

  @override
  Future<void> logEvent(TelemetryEvent event) =>
      _analytics.logEvent(name: event.name, parameters: event.parameters);

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) => _crashlytics.recordError(
    RedactedError(error),
    stack,
    reason: reason == null ? null : redactForLogs(reason),
    fatal: fatal,
  );

  @override
  void testCrash() => _crashlytics.crash();
}

/// Menginisialisasi Firebase. Bila konfigurasi tidak ada (google-services.json
/// belum diunduh) atau platform tidak didukung, kembalikan [NoopTelemetry]
/// supaya aplikasi tetap berjalan.
Future<Telemetry> initTelemetry({
  required String appVersion,
  required String buildNumber,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return const NoopTelemetry();
  }
  try {
    // Tanpa `options`: di Android nilai dibaca dari google-services.json
    // yang diproses plugin Gradle com.google.gms.google-services.
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase tidak dikonfigurasi, telemetry nonaktif: $e');
    return const NoopTelemetry();
  }

  final collect = !kDebugMode || _telemetryInDebug;
  final crashlytics = FirebaseCrashlytics.instance;
  final analytics = FirebaseAnalytics.instance;

  await crashlytics.setCrashlyticsCollectionEnabled(collect);
  await analytics.setAnalyticsCollectionEnabled(collect);
  // Konteks build, bukan identitas pengguna. setUserIdentifier sengaja
  // TIDAK dipanggil.
  await crashlytics.setCustomKey('release_channel', releaseChannel);
  await crashlytics.setCustomKey('build_number', buildNumber);
  await analytics.setDefaultEventParameters({
    'release_channel': releaseChannel,
  });
  debugPrint(
    'Telemetry aktif ($appVersion+$buildNumber, kanal $releaseChannel, '
    'koleksi ${collect ? 'on' : 'off'})',
  );
  return FirebaseTelemetry(crashlytics, analytics);
}
