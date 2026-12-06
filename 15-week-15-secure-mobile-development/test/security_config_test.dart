import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regresi konfigurasi keamanan (Week 15). Test ini membaca berkas proyek,
/// jadi menjalankannya dari root proyek: `flutter test test/security_config_test.dart`.
String read(String path) => File(path).readAsStringSync();

Iterable<File> dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  group('AndroidManifest (release)', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');

    test('backup dimatikan (SEC-002)', () {
      expect(manifest, contains('android:allowBackup="false"'));
    });

    test('cleartext HTTP ditolak dan network security config terpasang', () {
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(
        manifest,
        contains(
          'android:networkSecurityConfig="@xml/network_security_config"',
        ),
      );
    });

    test('tidak ada debuggable dan hanya satu komponen exported', () {
      expect(manifest, isNot(contains('android:debuggable')));
      expect('android:exported="true"'.allMatches(manifest).length, 1);
    });

    test('izin hanya INTERNET', () {
      final perms = RegExp(r'<uses-permission android:name="([^"]+)"')
          .allMatches(manifest)
          .map((m) => m.group(1))
          .toList();
      expect(perms, ['android.permission.INTERNET']);
    });
  });

  test('network_security_config: tanpa cleartext dan tanpa CA pengguna', () {
    final cfg = read(
      'android/app/src/main/res/xml/network_security_config.xml',
    );
    expect(cfg, contains('cleartextTrafficPermitted="false"'));
    expect(cfg, isNot(contains('cleartextTrafficPermitted="true"')));
    expect(cfg, isNot(contains('src="user"')));
  });

  test('signing release tidak jatuh ke debug key tanpa opt-in (SEC-003)', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('ALLOW_DEBUG_SIGNING'));
    expect(gradle, contains('GradleException'));
  });

  group('kode Dart', () {
    test('tidak ada URL http:// (cleartext) di lib/', () {
      final bad = <String>[];
      for (final f in dartFiles('lib')) {
        if (RegExp(r'''["']http://''').hasMatch(f.readAsStringSync())) {
          bad.add(f.path);
        }
      }
      expect(bad, isEmpty);
    });

    test('tidak ada API key/token tertanam di lib/ dan test/', () {
      final pattern = RegExp(
        r'gsk_[A-Za-z0-9]{20,}|eyJ[\w-]{20,}\.[\w-]{20,}\.[\w-]{20,}',
      );
      final bad = <String>[];
      for (final dir in ['lib', 'test']) {
        for (final f in dartFiles(dir)) {
          if (pattern.hasMatch(f.readAsStringSync())) bad.add(f.path);
        }
      }
      expect(bad, isEmpty);
    });

    test('token/API key tidak disimpan di SharedPreferences (SEC-001)', () {
      final offenders = <String>[];
      for (final f in dartFiles('lib')) {
        final src = f.readAsStringSync();
        final usesPrefs = src.contains('SharedPreferences');
        final touchesSecret = RegExp(
          r'api[_-]?key|access[_-]?token|refresh[_-]?token|password',
          caseSensitive: false,
        ).hasMatch(src.replaceAll(RegExp(r'//.*'), ''));
        if (usesPrefs && touchesSecret) offenders.add(f.path);
      }
      // ai_local_stores.dart memuat ApiKeyStore (secure storage) dan kuota
      // (SharedPreferences) di berkas yang sama: dikecualikan, dan dijaga oleh
      // secure_response_cache_test.dart.
      expect(
        offenders.where((p) => !p.endsWith('ai_local_stores.dart')),
        isEmpty,
      );
    });
  });
}
