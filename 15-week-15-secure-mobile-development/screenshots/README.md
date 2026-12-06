# Bukti (screenshots)

Folder ini sengaja belum berisi gambar: bukti dinamis hanya sah bila benar-benar dijalankan. Isi dengan tangkapan layar yang sudah disamarkan (tanpa token, key, atau data pribadi):

| Berkas yang disarankan | Isi |
|---|---|
| `sec001-before.png` | `run-as ... cat shared_prefs/...` dengan `flutter.ai_cache` (nilai disamarkan) |
| `sec001-after.png` | perintah yang sama, tanpa `ai_cache` |
| `sec002-dumpsys.png` | `dumpsys package` sebelum/sesudah (`ALLOW_BACKUP`) |
| `sec003-build-fail.png` | build release tanpa key dan tanpa flag (gagal) |
| `flutter-test.png` | `flutter test` lulus setelah patch |
| `security-scan.png` | keluaran `tool/security_scan.sh` |
