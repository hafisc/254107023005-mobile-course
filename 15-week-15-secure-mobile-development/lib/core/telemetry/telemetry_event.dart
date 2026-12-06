/// Week 14: event Analytics yang BOLEH dikirim.
///
/// Semua nilai parameter berasal dari enum, sehingga isi formulir, judul
/// catatan, email, atau token tidak mungkin ikut terkirim. Menambah event
/// baru = menambah subclass di sini + mendokumentasikannya di README.
sealed class TelemetryEvent {
  const TelemetryEvent();

  /// Nama event Analytics: huruf kecil, angka, underscore, maks 40 karakter.
  String get name;

  /// Parameter event. Nilai hanya string pendek dari daftar tetap.
  Map<String, String> get parameters;
}

/// Layar asal umpan balik tester.
enum FeedbackScreen {
  home('home', 'Daftar catatan'),
  addNote('add_note', 'Tambah catatan'),
  noteDetail('note_detail', 'Detail catatan'),
  chat('chat', 'Asisten AI'),
  posts('posts', 'Cached posts'),
  settings('settings', 'Pengaturan');

  const FeedbackScreen(this.value, this.label);
  final String value;
  final String label;
}

/// Jenis umpan balik tester.
enum FeedbackCategory {
  bug('bug', 'Bug'),
  ui('ui', 'Tampilan'),
  suggestion('suggestion', 'Saran');

  const FeedbackCategory(this.value, this.label);
  final String value;
  final String label;
}

/// Tester menekan "Kirim umpan balik" di halaman Beta.
///
/// | parameter     | arti                         | contoh  |
/// |---------------|------------------------------|---------|
/// | `screen_name` | layar yang dilaporkan        | `home`  |
/// | `category`    | jenis laporan                | `bug`   |
///
/// Isi deskripsi umpan balik TIDAK dikirim; teks itu hanya disalin ke
/// clipboard tester dan dikirim lewat kanal tester yang disepakati.
final class BetaFeedbackSent extends TelemetryEvent {
  const BetaFeedbackSent({required this.screen, required this.category});

  final FeedbackScreen screen;
  final FeedbackCategory category;

  @override
  String get name => 'beta_feedback_sent';

  @override
  Map<String, String> get parameters => {
    'screen_name': screen.value,
    'category': category.value,
  };
}
