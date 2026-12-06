# Week 15: Secure Mobile Development

Security review dan hardening untuk **Catatan Beta** (`id.hafis.catatanbeta`, versi `1.2.0+3`), kode sumber dari `14-week-14-deployment-monitoring`.

## Ruang lingkup

Review statis kode, konfigurasi Android, skrip build, dan workflow CI; threat model; empat perbaikan nyata; test regresi; risk register. Tidak ada backend atau layanan pihak lain yang diuji, dan tidak ada data pribadi atau kredensial di dokumen ini.

## Ringkasan hasil

| Temuan | Severity | Status |
|---|---|---|
| SEC-001 Cache jawaban AI polos di SharedPreferences | Tinggi | Diperbaiki: `SecureResponseCache` (secure storage, TTL 7 hari, purge cache lama) |
| SEC-002 Backup aktif, cleartext tidak dilarang | Tinggi | Diperbaiki: `allowBackup=false`, `usesCleartextTraffic=false`, `network_security_config.xml` |
| SEC-003 Release lokal diam-diam debug-signed | Sedang | Diperbaiki: butuh `ALLOW_DEBUG_SIGNING=true` secara eksplisit |
| SEC-004 Tanpa obfuscation | Sedang | Sebagian: `ci_local.sh` memakai `--obfuscate --split-debug-info` (workflow CI belum) |
| SEC-005, 006 SQLite polos, tanpa pinning | Sedang, Rendah | Diterima dengan alasan (risk register) |
| SEC-007 s.d. 010 | Rendah-Sedang | Terbuka, dijadwalkan |

Rincian: [`docs/security-review.md`](docs/security-review.md) · [`docs/threat-model.md`](docs/threat-model.md) · [`docs/risk-register.md`](docs/risk-register.md) · [`docs/ai-review.md`](docs/ai-review.md) · [`docs/refleksi.md`](docs/refleksi.md)

## Struktur

```
15-week-15-secure-mobile-development/   (proyek Flutter langsung di root, seperti minggu lain)
├── README.md
├── docs/          threat-model, security-review, risk-register, ai-review, refleksi
├── screenshots/   bukti (diisi setelah verifikasi dinamis, lihat README di dalamnya)
├── lib/ test/ android/ tool/ ...   salinan Week 14 + hardening
└── _to_delete/    sisa salinan lama, boleh dihapus manual
```

## Status verifikasi (baca ini dulu)

Perbaikan ditulis di lingkungan **tanpa Flutter/Dart**. Artinya `flutter analyze`, `dart format`, dan `flutter test` **belum pernah dijalankan** terhadap perubahan ini, dan tidak ada bukti dinamis (perangkat/emulator) yang dibuat. Tidak ada angka hasil test di dokumen manapun karena memang belum ada. Langkah di bawah menutup celah itu.

## Menjalankan proyek hardening

Folder ini adalah salinan proyek Week 14 (tanpa `build/`, `.dart_tool/`, `coverage/`, dan `ephemeral/` yang dibuat ulang otomatis) dengan hardening sudah diterapkan. Proyek Week 14 tidak diubah. Nama paket Dart tetap `week14_deployment_monitoring` agar import test tidak berubah. Jalankan `flutter pub get` sekali; `android/local.properties` dan `key.properties` tidak ikut disalin.

File yang diubah/ditambah dibanding Week 14:

| File | Perubahan |
|---|---|
| `lib/data/ai/ai_local_stores.dart` | `PrefsResponseCache` diganti `SecureResponseCache`, ditambah `SecretKeyValueStore` |
| `lib/data/ai/ai_providers.dart` | provider cache memakai `SecureResponseCache` |
| `android/app/src/main/AndroidManifest.xml` | `allowBackup`, `usesCleartextTraffic`, `networkSecurityConfig` |
| `android/app/src/main/res/xml/network_security_config.xml` | **baru** |
| `android/app/build.gradle.kts` | guard `ALLOW_DEBUG_SIGNING` |
| `tool/ci_local.sh` | obfuscation, guard signing |
| `tool/security_scan.sh` | **baru**, pemeriksaan statis |
| `test/secure_response_cache_test.dart` | **baru**, 7 test |
| `test/security_config_test.dart` | **baru**, test regresi konfigurasi |

## Yang harus Anda jalankan

```bash
dart format .                         # test baru ditulis tangan, format dulu
flutter pub get
flutter analyze --fatal-infos
flutter test                          # semua test lama + 2 berkas baru
bash tool/security_scan.sh            # tinjau hasil secara manual
git log -p -S "gsk_" --all            # cek riwayat Git untuk secret lama
flutter pub outdated                  # SEC-010
```

Bukti dinamis (hanya pada build debug milik sendiri / emulator; ganti `<pkg>` dengan `id.hafis.catatanbeta`):

| Temuan | Sebelum (proyek Week 14) | Sesudah (dengan patch) |
|---|---|---|
| SEC-001 | `adb shell run-as <pkg> cat shared_prefs/FlutterSharedPreferences.xml` memuat `flutter.ai_cache` setelah satu pertanyaan AI | kunci `flutter.ai_cache` tidak ada; hapus data uji setelah demo |
| SEC-002 | `adb shell dumpsys package <pkg> \| grep -i flags` memuat `ALLOW_BACKUP` | tidak memuat `ALLOW_BACKUP`; `apkanalyzer manifest print app-release.apk` memuat `allowBackup=false` |
| SEC-003 | `flutter build apk --release` sukses tanpa key (debug-signed) | gagal dengan pesan keystore; sukses bila `$env:ALLOW_DEBUG_SIGNING="true"` (PowerShell) / `export ALLOW_DEBUG_SIGNING=true` |
| SEC-004 | `unzip -p app-release.apk lib/arm64-v8a/libapp.so \| strings \| grep -c SecureResponseCache` > 0 | sama, dengan `--obfuscate`: 0 |

Simpan tangkapan layar di `screenshots/` (samarkan nilai), lalu ubah tanda ⬜ di `security-review.md` menjadi ✅ atau ❌ sesuai hasil nyata. Jangan menulis hasil yang belum Anda dapatkan.

## Pekerjaan lanjutan

Lihat bagian *Rencana tindak lanjut* di `docs/risk-register.md`. Tantangan opsional *Mini Project / Industry Challenge* tidak dikerjakan di sini.
