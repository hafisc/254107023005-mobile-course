import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:week14_deployment_monitoring/data/ai/ai_local_stores.dart';

class FakeSecretStore implements SecretKeyValueStore {
  final map = <String, String>{};

  @override
  Future<String?> read(String key) async => map[key];

  @override
  Future<void> write(String key, String value) async => map[key] = value;

  @override
  Future<void> delete(String key) async => map.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSecretStore store;
  late DateTime clock;

  SecureResponseCache build({int maxEntries = 30}) => SecureResponseCache(
    store: store,
    now: () => clock,
    maxEntries: maxEntries,
    ttl: const Duration(days: 7),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = FakeSecretStore();
    clock = DateTime(2026, 12, 6, 10);
  });

  test('put lalu get mengembalikan jawaban', () async {
    final cache = build();
    await cache.put('q1', 'jawaban 1');
    expect(await cache.get('q1'), 'jawaban 1');
    expect(await cache.get('tidak-ada'), isNull);
  });

  test('cache TIDAK menulis apa pun ke SharedPreferences', () async {
    final cache = build();
    await cache.put('judul catatan rahasia', 'jawaban');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
    expect(store.map.keys, [SecureResponseCache.storageKey]);
  });

  test('sisa cache lama (plaintext) di SharedPreferences dihapus', () async {
    SharedPreferences.setMockInitialValues({
      SecureResponseCache.legacyPrefsKey: '{"q":"jawaban lama"}',
      'dark_mode': true,
    });
    final cache = build();
    expect(await cache.get('q'), isNull, reason: 'tidak dimigrasi');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(SecureResponseCache.legacyPrefsKey), isFalse);
    expect(prefs.getBool('dark_mode'), isTrue, reason: 'pref lain utuh');
  });

  test('entri kedaluwarsa setelah TTL', () async {
    final cache = build();
    await cache.put('q', 'a');
    clock = clock.add(const Duration(days: 6, hours: 23));
    expect(await cache.get('q'), 'a');
    clock = clock.add(const Duration(hours: 2));
    expect(await cache.get('q'), isNull);
  });

  test('entri tertua dibuang saat melebihi maxEntries', () async {
    final cache = build(maxEntries: 2);
    await cache.put('a', '1');
    await cache.put('b', '2');
    await cache.put('c', '3');
    expect(await cache.get('a'), isNull);
    expect(await cache.get('b'), '2');
    expect(await cache.get('c'), '3');
  });

  test('data rusak diperlakukan sebagai cache kosong dan dihapus', () async {
    store.map[SecureResponseCache.storageKey] = '{bukan json';
    final cache = build();
    expect(await cache.get('q'), isNull);
    expect(store.map.containsKey(SecureResponseCache.storageKey), isFalse);
    await cache.put('q', 'a');
    expect(await cache.get('q'), 'a');
  });

  test('clear menghapus semua entri', () async {
    final cache = build();
    await cache.put('q', 'a');
    await cache.clear();
    expect(await cache.get('q'), isNull);
  });
}
