import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_info.dart';
import '../core/telemetry/telemetry.dart';
import '../core/telemetry/telemetry_event.dart';
import '../domain/usecases/redact_for_logs.dart';

/// Week 14: halaman untuk tester beta.
///
/// - Info build (versi/build/kanal) untuk dicantumkan di setiap laporan.
/// - Form umpan balik: teks laporan disalin ke clipboard; ke Analytics hanya
///   dikirim event `beta_feedback_sent` dengan layar + kategori.
/// - Diagnostik Crashlytics (hanya build `--dart-define=BETA_TOOLS=true`).
class BetaPage extends ConsumerStatefulWidget {
  const BetaPage({super.key, this.showDiagnostics = betaToolsEnabled});

  final bool showDiagnostics;

  static const descriptionFieldKey = Key('beta-description');
  static const sendButtonKey = Key('beta-send');
  static const nonFatalButtonKey = Key('beta-nonfatal');
  static const crashButtonKey = Key('beta-crash');

  /// Menyusun laporan tester. Deskripsi disamarkan agar email/nomor HP/token
  /// yang tidak sengaja diketik tester tidak ikut tersebar.
  static String buildReport({
    required AppInfo info,
    required FeedbackScreen screen,
    required FeedbackCategory category,
    required String description,
  }) {
    return [
      '[Laporan Beta] ${category.label} - ${screen.label}',
      'Versi/build : ${info.fullVersion} (${info.channel})',
      'Platform    : ${info.platform}',
      'Perangkat   : <isi model HP>',
      '',
      'Langkah / hasil aktual:',
      redactForLogs(description.trim()),
      '',
      'Hasil yang diharapkan: <isi>',
    ].join('\n');
  }

  @override
  ConsumerState<BetaPage> createState() => _BetaPageState();
}

class _BetaPageState extends ConsumerState<BetaPage> {
  final _description = TextEditingController();
  FeedbackScreen _screen = FeedbackScreen.home;
  FeedbackCategory _category = FeedbackCategory.bug;
  bool _sending = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    if (_description.text.trim().isEmpty) {
      _snack('Tulis langkah dan hasil yang terjadi dulu.');
      return;
    }
    setState(() => _sending = true);
    final report = BetaPage.buildReport(
      info: ref.read(appInfoProvider),
      screen: _screen,
      category: _category,
      description: _description.text,
    );
    await Clipboard.setData(ClipboardData(text: report));
    await ref
        .read(telemetryProvider)
        .logEvent(BetaFeedbackSent(screen: _screen, category: _category));
    if (!mounted) return;
    setState(() => _sending = false);
    _description.clear();
    _snack('Laporan disalin. Tempel ke kanal tester (bukan ke publik).');
  }

  Future<void> _sendNonFatal() async {
    await ref
        .read(telemetryProvider)
        .recordError(
          const TelemetryTestException('non-fatal'),
          StackTrace.current,
          reason: 'beta_diagnostic',
        );
    if (!mounted) return;
    _snack(
      ref.read(telemetryProvider).isActive
          ? 'Error non-fatal dikirim. Cek Crashlytics setelah aplikasi dibuka ulang.'
          : 'Telemetry nonaktif: tidak ada yang dikirim.',
    );
  }

  Future<void> _confirmCrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Crash uji?'),
        content: const Text(
          'Aplikasi akan langsung tertutup. Laporan dikirim ke Crashlytics '
          'saat aplikasi dibuka kembali. Lakukan hanya di perangkat uji.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Crash sekarang'),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(telemetryProvider).testCrash();
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(appInfoProvider);
    final telemetry = ref.watch(telemetryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Beta & Umpan Balik')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Versi'),
                  subtitle: Text('${info.fullVersion} · kanal ${info.channel}'),
                ),
                ListTile(
                  leading: Icon(
                    telemetry.isActive
                        ? Icons.monitor_heart_outlined
                        : Icons.cloud_off_outlined,
                  ),
                  title: const Text('Monitoring'),
                  subtitle: Text(telemetry.backendName),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Kirim umpan balik',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<FeedbackCategory>(
            segments: [
              for (final c in FeedbackCategory.values)
                ButtonSegment(value: c, label: Text(c.label)),
            ],
            selected: {_category},
            onSelectionChanged: (s) => setState(() => _category = s.first),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<FeedbackScreen>(
            initialValue: _screen,
            decoration: const InputDecoration(
              labelText: 'Layar',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final s in FeedbackScreen.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (s) => setState(() => _screen = s ?? _screen),
          ),
          const SizedBox(height: 12),
          TextField(
            key: BetaPage.descriptionFieldKey,
            controller: _description,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Langkah reproduksi & hasil aktual',
              helperText:
                  'Jangan tulis password, API key, email, atau data pribadi.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: BetaPage.sendButtonKey,
            onPressed: _sending ? null : _send,
            icon: const Icon(Icons.copy_all_outlined),
            label: const Text('Salin laporan & catat umpan balik'),
          ),
          if (widget.showDiagnostics) ...[
            const Divider(height: 32),
            Text(
              'Diagnostik Crashlytics (build uji)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: BetaPage.nonFatalButtonKey,
              onPressed: _sendNonFatal,
              icon: const Icon(Icons.bug_report_outlined),
              label: const Text('Kirim error non-fatal uji'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: BetaPage.crashButtonKey,
              onPressed: _confirmCrash,
              icon: const Icon(Icons.warning_amber_outlined),
              label: const Text('Crash fatal uji'),
            ),
          ],
        ],
      ),
    );
  }
}
