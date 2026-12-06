import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/usecases/redact_for_logs.dart';
import 'telemetry_event.dart';

/// Kanal rilis, diisi saat build: `--dart-define=RELEASE_CHANNEL=internal-beta`.
const releaseChannel = String.fromEnvironment(
  'RELEASE_CHANNEL',
  defaultValue: 'dev',
);

/// Tombol uji Crashlytics hanya muncul di build uji:
/// `--dart-define=BETA_TOOLS=true`. Jangan aktifkan di rilis produksi.
const betaToolsEnabled = bool.fromEnvironment('BETA_TOOLS');

/// Abstraksi monitoring. UI dan test tidak bergantung langsung pada Firebase.
abstract class Telemetry {
  const Telemetry();

  /// `true` bila laporan benar-benar dikirim ke layanan monitoring.
  bool get isActive;

  /// Nama layanan untuk ditampilkan di halaman Beta.
  String get backendName;

  Future<void> logEvent(TelemetryEvent event);

  /// Mencatat error. Pesan error disamarkan dulu dengan [redactForLogs].
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  });

  /// Handler untuk `FlutterError.onError`.
  Future<void> recordFlutterError(FlutterErrorDetails details) => recordError(
    details.exception,
    details.stack,
    reason: details.context?.toDescription(),
    fatal: true,
  );

  /// Crash fatal buatan, hanya untuk perangkat uji.
  void testCrash();
}

/// Dipakai saat Firebase belum dikonfigurasi (tanpa google-services.json),
/// di test, dan di platform selain Android. Error tetap tampil di konsol.
class NoopTelemetry extends Telemetry {
  const NoopTelemetry();

  @override
  bool get isActive => false;

  @override
  String get backendName => 'nonaktif (Firebase belum dikonfigurasi)';

  @override
  Future<void> logEvent(TelemetryEvent event) async {
    debugPrint('[telemetry:noop] ${event.name} ${event.parameters}');
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    debugPrint(
      '[telemetry:noop] ${fatal ? 'FATAL' : 'non-fatal'} '
      '${redactForLogs(error.toString())}',
    );
  }

  @override
  void testCrash() {
    throw StateError('Crash uji: telemetry nonaktif, laporan tidak terkirim.');
  }
}

/// Error yang pesannya sudah disamarkan. Tipe asli tetap dicatat agar issue
/// di Crashlytics masih bisa dikelompokkan dan dibaca.
class RedactedError implements Exception {
  RedactedError(Object original)
    : originalType = original.runtimeType.toString(),
      message = redactForLogs(original.toString());

  final String originalType;
  final String message;

  @override
  String toString() => '$originalType: $message';
}

/// Exception buatan untuk memverifikasi Crashlytics menerima laporan.
class TelemetryTestException implements Exception {
  const TelemetryTestException(this.kind);
  final String kind;

  @override
  String toString() =>
      'TelemetryTestException($kind) - error buatan dari halaman Beta';
}

final telemetryProvider = Provider<Telemetry>((ref) => const NoopTelemetry());
