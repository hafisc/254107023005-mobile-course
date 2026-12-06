import 'package:flutter_test/flutter_test.dart';
import 'package:week14_deployment_monitoring/core/telemetry/telemetry.dart';
import 'package:week14_deployment_monitoring/domain/usecases/redact_for_logs.dart';

void main() {
  group('redactForLogs', () {
    test('API key Groq disamarkan', () {
      expect(
        redactForLogs('401 untuk key gsk_AbC123xyz789'),
        '401 untuk key [API_KEY]',
      );
    });

    test('header Bearer dan JWT disamarkan', () {
      expect(
        redactForLogs('Authorization: Bearer abc.DEF-123_xyz'),
        'Authorization: Bearer [TOKEN]',
      );
      expect(
        redactForLogs('token=eyJhbGciOiJI.eyJzdWIiOiIx.SflKxwRJ'),
        'token=[TOKEN]',
      );
    });

    test('query string URL dibuang, host dan path tetap', () {
      expect(
        redactForLogs(
          'GET https://api.example.com/v1/notes?user=42&t=abc gagal',
        ),
        'GET https://api.example.com/v1/notes?[DIHAPUS] gagal',
      );
    });

    test('data pribadi dari Week 10 tetap disamarkan', () {
      expect(
        redactForLogs('hubungi budi@mail.com atau 0812-3456-7890'),
        'hubungi [EMAIL] atau [TELEPON]',
      );
    });

    test('teks panjang dipotong', () {
      final out = redactForLogs('a' * 2000);
      expect(out.length, maxLogTextLength + 1);
      expect(out.endsWith('…'), isTrue);
    });

    test('teks tanpa data sensitif tidak berubah', () {
      const msg = 'SqfliteDatabaseException: no such table: notes';
      expect(redactForLogs(msg), msg);
    });
  });

  test('RedactedError menyimpan tipe asli, pesan disamarkan', () {
    final e = RedactedError(StateError('gagal untuk budi@mail.com'));
    expect(e.originalType, 'StateError');
    expect(e.toString(), contains('[EMAIL]'));
    expect(e.toString(), isNot(contains('budi@mail.com')));
  });
}
