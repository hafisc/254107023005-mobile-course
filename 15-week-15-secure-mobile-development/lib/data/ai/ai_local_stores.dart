import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/ai_repository.dart';

/// API key disimpan terenkripsi (Keystore/Keychain), tidak pernah di kode.
class ApiKeyStore {
  ApiKeyStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'groq_api_key';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _key);
  Future<void> save(String value) =>
      _storage.write(key: _key, value: value.trim());
  Future<void> delete() => _storage.delete(key: _key);
}

/// Kuota harian di SharedPreferences, reset otomatis saat tanggal berganti.
class PrefsQuotaStore implements AiQuotaStore {
  PrefsQuotaStore({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const _key = 'ai_quota';
  final DateTime Function() _now;

  String get _today => _now().toIso8601String().substring(0, 10);

  @override
  Future<int> usedToday() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || !raw.startsWith('$_today|')) return 0;
    return int.tryParse(raw.split('|').last) ?? 0;
  }

  @override
  Future<void> increment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, '$_today|${await usedToday() + 1}');
  }
}

/// Cache jawaban (maks [maxEntries], entri tertua dibuang lebih dulu).
/// Penyimpanan key-value kecil untuk data rahasia. Implementasi produksi
/// memakai Keystore/Keychain; test memakai fake di memori.
abstract interface class SecretKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements SecretKeyValueStore {
  FlutterSecureKeyValueStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Week 15 (SEC-001): cache jawaban AI.
///
/// Versi Week 14 menyimpan pertanyaan + jawaban (memuat judul catatan
/// pengguna) sebagai teks biasa di SharedPreferences. Sekarang:
/// - disimpan di secure storage (Keystore/Keychain);
/// - setiap entri kedaluwarsa setelah [ttl] (retensi terbatas);
/// - sisa cache lama di SharedPreferences dihapus sekali saat pertama dipakai;
/// - data rusak diperlakukan sebagai cache kosong, bukan crash.
class SecureResponseCache implements AiResponseCache {
  SecureResponseCache({
    SecretKeyValueStore? store,
    DateTime Function()? now,
    this.maxEntries = 30,
    this.ttl = const Duration(days: 7),
  }) : _store = store ?? FlutterSecureKeyValueStore(),
       _now = now ?? DateTime.now;

  static const storageKey = 'ai_cache_v2';
  static const legacyPrefsKey = 'ai_cache';

  final SecretKeyValueStore _store;
  final DateTime Function() _now;
  final int maxEntries;
  final Duration ttl;
  bool _legacyPurged = false;

  Future<void> _purgeLegacy() async {
    if (_legacyPurged) return;
    _legacyPurged = true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(legacyPrefsKey)) await prefs.remove(legacyPrefsKey);
  }

  /// Urutan penyisipan dipertahankan (entri tertua di depan).
  Future<Map<String, Map<String, String>>> _load() async {
    final raw = await _store.read(storageKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, Map<String, String>>{};
      for (final e in decoded.entries) {
        final v = Map<String, String>.from(e.value as Map);
        final at = DateTime.tryParse(v['t'] ?? '');
        if (at == null || v['a'] == null) continue;
        if (_now().difference(at) >= ttl) continue;
        result[e.key] = v;
      }
      return result;
    } on Object {
      await _store.delete(storageKey);
      return {};
    }
  }

  @override
  Future<String?> get(String question) async {
    await _purgeLegacy();
    return (await _load())[question]?['a'];
  }

  @override
  Future<void> put(String question, String answer) async {
    await _purgeLegacy();
    final map = await _load()
      ..remove(question)
      ..[question] = {'a': answer, 't': _now().toIso8601String()};
    while (map.length > maxEntries) {
      map.remove(map.keys.first);
    }
    await _store.write(storageKey, jsonEncode(map));
  }

  /// Hapus seluruh cache (mis. saat API key dihapus).
  Future<void> clear() => _store.delete(storageKey);
}
