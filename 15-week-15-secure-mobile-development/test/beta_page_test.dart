import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week14_deployment_monitoring/core/app_info.dart';
import 'package:week14_deployment_monitoring/core/telemetry/telemetry.dart';
import 'package:week14_deployment_monitoring/core/telemetry/telemetry_event.dart';
import 'package:week14_deployment_monitoring/pages/beta_page.dart';

import 'fakes/fake_telemetry.dart';

const _info = AppInfo(
  version: '1.2.0',
  buildNumber: '3',
  platform: 'android 14',
  channel: 'internal-beta',
);

void main() {
  late FakeTelemetry telemetry;
  String? clipboard;

  setUp(() {
    telemetry = FakeTelemetry();
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
  });

  Future<void> pumpPage(WidgetTester tester, {bool diagnostics = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          telemetryProvider.overrideWithValue(telemetry),
          appInfoProvider.overrideWithValue(_info),
        ],
        child: MaterialApp(home: BetaPage(showDiagnostics: diagnostics)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan versi/build dan kanal', (tester) async {
    await pumpPage(tester);
    expect(find.text('1.2.0+3 · kanal internal-beta'), findsOneWidget);
  });

  testWidgets(
    'kirim umpan balik: event hanya berisi layar+kategori, deskripsi tidak',
    (tester) async {
      await pumpPage(tester);
      await tester.tap(find.text('Tampilan'));
      await tester.pump();
      await tester.enterText(
        find.byKey(BetaPage.descriptionFieldKey),
        'Tombol simpan tertutup keyboard. Kontak saya budi@mail.com',
      );
      await tester.tap(find.byKey(BetaPage.sendButtonKey));
      await tester.pumpAndSettle();

      expect(telemetry.events, hasLength(1));
      final e = telemetry.events.single;
      expect(e.name, 'beta_feedback_sent');
      expect(e.parameters, {'screen_name': 'home', 'category': 'ui'});
      expect(e.parameters.values.join(), isNot(contains('Tombol')));

      // Laporan di clipboard memuat versi, tapi email disamarkan.
      expect(clipboard, contains('1.2.0+3 (internal-beta)'));
      expect(clipboard, contains('Tombol simpan tertutup keyboard'));
      expect(clipboard, contains('[EMAIL]'));
      expect(clipboard, isNot(contains('budi@mail.com')));
      expect(find.textContaining('Laporan disalin'), findsOneWidget);
    },
  );

  testWidgets('deskripsi kosong: tidak ada event', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(BetaPage.sendButtonKey));
    await tester.pumpAndSettle();
    expect(telemetry.events, isEmpty);
    expect(clipboard, isNull);
    expect(find.textContaining('Tulis langkah'), findsOneWidget);
  });

  testWidgets('tombol diagnostik tersembunyi di build biasa', (tester) async {
    await pumpPage(tester);
    expect(find.byKey(BetaPage.nonFatalButtonKey), findsNothing);
    expect(find.byKey(BetaPage.crashButtonKey), findsNothing);
  });

  testWidgets('diagnostik: non-fatal uji dan crash butuh konfirmasi', (
    tester,
  ) async {
    await pumpPage(tester, diagnostics: true);

    // ListView lazy: tombol di bawah belum di-build. TextField juga punya
    // Scrollable, jadi tunjuk Scrollable milik ListView (yang terluar).
    await tester.scrollUntilVisible(
      find.byKey(BetaPage.crashButtonKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(BetaPage.nonFatalButtonKey));
    await tester.pumpAndSettle();
    expect(telemetry.errors, hasLength(1));
    expect(telemetry.errors.single.error, isA<TelemetryTestException>());
    expect(telemetry.errors.single.fatal, isFalse);
    // Tunggu SnackBar hilang: ia menutupi tombol crash di bawah layar.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(BetaPage.crashButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(telemetry.crashes, 0, reason: 'batal tidak boleh crash');

    await tester.tap(find.byKey(BetaPage.crashButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crash sekarang'));
    await tester.pumpAndSettle();
    expect(telemetry.crashes, 1);
  });

  test('buildReport memakai label yang bisa dibaca', () {
    final r = BetaPage.buildReport(
      info: _info,
      screen: FeedbackScreen.chat,
      category: FeedbackCategory.bug,
      description: '  pesan error mentah gsk_SECRET123  ',
    );
    expect(r, startsWith('[Laporan Beta] Bug - Asisten AI'));
    expect(r, contains('[API_KEY]'));
    expect(r, isNot(contains('gsk_SECRET123')));
  });
}
