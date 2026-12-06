import 'redact_pii.dart';

// API key Groq (Week 10) dan pola token umum.
final _groqKey = RegExp(r'gsk_[A-Za-z0-9]{4,}');
final _bearer = RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false);
final _jwt = RegExp(r'eyJ[\w-]+\.[\w-]+\.[\w-]+');
// Query string URL sering berisi token/ID: simpan host+path, buang sisanya.
final _urlQuery = RegExp(r'(https?://[^\s?#]+)[?#][^\s]*');

/// Batas panjang teks yang dikirim ke Crashlytics/AI.
const maxLogTextLength = 500;

/// Menyamarkan teks sebelum masuk ke layanan monitoring (Crashlytics) atau
/// dikirim ke AI untuk dianalisis: data pribadi (Week 10) + rahasia/token.
/// Rahasia lebih dulu, supaya token panjang tidak terbaca sebagai nomor HP/NIK.
String redactForLogs(String input) {
  final redacted = redactPii(
    input
        .replaceAll(_bearer, 'Bearer [TOKEN]')
        .replaceAll(_jwt, '[TOKEN]')
        .replaceAll(_groqKey, '[API_KEY]')
        .replaceAllMapped(_urlQuery, (m) => '${m[1]}?[DIHAPUS]'),
  );
  return redacted.length <= maxLogTextLength
      ? redacted
      : '${redacted.substring(0, maxLogTextLength)}…';
}
