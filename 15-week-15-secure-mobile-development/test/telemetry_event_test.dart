import 'package:flutter_test/flutter_test.dart';
import 'package:week14_deployment_monitoring/core/telemetry/telemetry_event.dart';

// Aturan nama Analytics: diawali huruf, [a-z0-9_], maks 40 karakter.
final _validName = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
const _reservedPrefixes = ['firebase_', 'google_', 'ga_'];

void main() {
  final allFeedbackEvents = [
    for (final s in FeedbackScreen.values)
      for (final c in FeedbackCategory.values)
        BetaFeedbackSent(screen: s, category: c),
  ];

  test('beta_feedback_sent sesuai contoh codelab', () {
    const e = BetaFeedbackSent(
      screen: FeedbackScreen.home,
      category: FeedbackCategory.bug,
    );
    expect(e.name, 'beta_feedback_sent');
    expect(e.parameters, {'screen_name': 'home', 'category': 'bug'});
  });

  test('nama event & parameter memenuhi aturan Analytics', () {
    for (final e in allFeedbackEvents) {
      expect(e.name, matches(_validName));
      for (final key in e.parameters.keys) {
        expect(key, matches(_validName));
        expect(_reservedPrefixes.any(key.startsWith), isFalse, reason: key);
      }
      for (final value in e.parameters.values) {
        expect(value.length, lessThanOrEqualTo(100));
      }
    }
  });

  test('hanya parameter yang terdokumentasi yang dikirim', () {
    for (final e in allFeedbackEvents) {
      expect(e.parameters.keys.toSet(), {'screen_name', 'category'});
      // Nilai berasal dari daftar tetap (enum), bukan teks bebas.
      expect(
        FeedbackScreen.values.map((s) => s.value),
        contains(e.parameters['screen_name']),
      );
      expect(
        FeedbackCategory.values.map((c) => c.value),
        contains(e.parameters['category']),
      );
    }
  });
}
