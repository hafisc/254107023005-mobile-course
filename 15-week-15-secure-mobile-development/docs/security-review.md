# Security Review - Catatan Beta (Week 15)

**Tanggal**: 6 Desember 2026 · **Cakupan**: kode `lib/`, `android/` (manifest, Gradle), `tool/`, workflow CI Week 14, dependensi di `pubspec.yaml`.
**Metode**: inventaris → review statis → perbaikan → test regresi. Pengujian dinamis di perangkat belum dijalankan; statusnya per temuan ada di kolom **Verifikasi**.

> **Status verifikasi.** Lingkungan tempat perbaikan ini ditulis tidak memiliki Flutter/Dart, sehingga `flutter analyze` dan `flutter test` **belum dijalankan** terhadap perubahan ini. Semua klaim "diperbaiki" di bawah berdasar pembacaan kode. Langkah menjalankan test dan bukti dinamis ada di `README.md` bagian *Yang harus Anda jalankan*, dan baris bertanda ⬜ harus diisi setelah dijalankan.

## 1. Ringkasan

| ID | Temuan | OWASP | Severity | Status |
|---|---|---|---|---|
| SEC-001 | Cache jawaban AI tersimpan polos di SharedPreferences tanpa batas retensi | M9, M6 | **Tinggi** | ✅ Diperbaiki (kode + test; ⬜ bukti dinamis) |
| SEC-002 | Backup aktif, cleartext tidak dilarang, tanpa network security config | M8, M5 | **Tinggi** | ✅ Diperbaiki (konfigurasi + test; ⬜ bukti dinamis) |
| SEC-003 | Build release lokal diam-diam ditandatangani debug key | M2, M8 | Sedang | ✅ Diperbaiki (Gradle + `ci_local.sh`; ⬜ dijalankan) |
| SEC-004 | Build rilis tanpa obfuscation | M7 | Sedang | 🟡 Sebagian (`ci_local.sh`; workflow CI belum) |
| SEC-005 | SQLite catatan tidak terenkripsi | M9 | Sedang | 🟢 Diterima (lihat risk register R-01) |
| SEC-006 | Tanpa certificate pinning ke `api.groq.com` dan `jsonplaceholder` | M5 | Rendah | 🟢 Diterima (R-02) |
| SEC-007 | Pesan error mentah tampil di UI | M6, M4 | Rendah | 🔴 Terbuka |
| SEC-008 | Judul catatan dikirim ke Groq; `redactPii` terbatas | M6 | Sedang | 🟡 Terbuka sebagian (R-03) |
| SEC-009 | `namespace` Android masih `com.example.week5_offline_notes` | M8 | Rendah | 🔴 Terbuka |
| SEC-010 | Audit dependensi belum dilakukan | M2 | Sedang | ⬜ Belum dijalankan |

Kontrol yang diperiksa dan **sudah benar** ada di bagian 3.

---

## 2. Temuan

### SEC-001: Cache jawaban AI tersimpan polos

| Field | Isi |
|---|---|
| **Bukti (sebelum)** | `lib/data/ai/ai_local_stores.dart`, kelas `PrefsResponseCache`: `prefs.setString('ai_cache', jsonEncode(map))`. Kunci map adalah `"[Konteks] Judul catatan pengguna: …\n\n<pertanyaan>"` (dari `SendChatMessageUseCase._cacheKey`) dan nilainya jawaban AI. Maksimal 30 entri, tidak pernah kedaluwarsa. |
| **Langkah reproduksi** | Pada build debug milik sendiri: ajukan satu pertanyaan di chat, lalu `adb shell run-as id.hafis.catatanbeta cat shared_prefs/FlutterSharedPreferences.xml`. Nilai `flutter.ai_cache` terbaca sebagai teks biasa. ⬜ belum dijalankan |
| **Dampak** | Judul catatan pribadi dan isi percakapan terbaca dari perangkat di-root, dari backup, atau oleh aplikasi lain dengan akses file pada perangkat rusak. Judul catatan adalah data milik pengguna, sedangkan modul mengklasifikasikan data seperti ini minimal *konfidensial*. |
| **Kemungkinan** | Sedang (butuh akses fisik/root atau backup yang bocor) |
| **Severity** | Tinggi |
| **Mitigasi** | `SecureResponseCache`: simpan di secure storage; entri kedaluwarsa 7 hari; hapus sisa `ai_cache` lama di SharedPreferences saat pertama dipakai; data rusak jadi cache kosong. `aiResponseCacheProvider` diganti. |
| **Verifikasi** | `test/secure_response_cache_test.dart` (7 test: round trip, **tidak menulis ke SharedPreferences**, purge cache lama tanpa menyentuh pref lain, TTL, eviksi, data rusak, clear). ⬜ dijalankan. Dinamis: ulangi perintah `run-as` di atas, `flutter.ai_cache` harus hilang. ⬜ |
| **Risiko baru dari perbaikan** | (a) Cache lama tidak dimigrasi, hanya dibuang: aman karena hanya cache. (b) Secure storage lebih lambat dari prefs: satu baca JSON ≤ 30 entri per pertanyaan, dapat diterima. (c) Nilai besar di Keychain/Keystore: 30 jawaban ≤ 512 token ≈ puluhan KB, di bawah batas praktis. (d) Cache di secure storage tetap dapat dibaca proses aplikasi sendiri di memori. |
| **Status** | Diperbaiki (kode), bukti dinamis menunggu |

### SEC-002: Backup aktif dan cleartext tidak dilarang

| Field | Isi |
|---|---|
| **Bukti (sebelum)** | `android/app/src/main/AndroidManifest.xml`: tag `<application>` hanya berisi `label`, `name`, `icon`. Atribut `allowBackup` tidak ada, sehingga nilai bawaan Android `true` berlaku. Tidak ada `usesCleartextTraffic` maupun `networkSecurityConfig`. |
| **Langkah reproduksi** | `adb shell dumpsys package id.hafis.catatanbeta` memuat `ALLOW_BACKUP` pada `flags`. ⬜ belum dijalankan |
| **Dampak** | `offline_notes.db` (seluruh catatan) dan SharedPreferences ikut ke backup perangkat/cloud. Pada API < 28, cleartext masih diizinkan oleh default platform untuk komponen native. |
| **Kemungkinan** | Sedang |
| **Severity** | Tinggi |
| **Mitigasi** | `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `res/xml/network_security_config.xml` (`cleartextTrafficPermitted="false"`, hanya CA sistem). |
| **Batas yang harus dipahami** | Network security config **tidak mengatur klien HTTP Dart** (`dart:io` → paket `http` dan `dio`), karena Dart memakai trust store sendiri. Perlindungan untuk `http`/`dio` tetap datang dari HTTPS-only di kode (test memastikan tidak ada `http://` di `lib/`). Konfigurasi ini melindungi plugin native (mis. Firebase SDK) dan WebView. |
| **Verifikasi** | `test/security_config_test.dart` (manifest: backup off, cleartext off, NSC terpasang, tanpa `debuggable`, satu komponen exported, izin hanya INTERNET; NSC: tanpa cleartext dan tanpa CA pengguna). ⬜ dijalankan. Dinamis: `apkanalyzer manifest print app-release.apk` harus memuat `allowBackup=false`. ⬜ |
| **Risiko baru** | Pengguna tidak dapat memulihkan catatan lewat backup Android setelah ganti perangkat. Ini trade-off yang disengaja karena belum ada sinkronisasi server; dicatat di R-04. |
| **Status** | Diperbaiki (konfigurasi) |

### SEC-003: Release lokal ditandatangani debug key tanpa disengaja

| Field | Isi |
|---|---|
| **Bukti (sebelum)** | `android/app/build.gradle.kts`: cabang `else` pada `signingConfig` hanya memberi peringatan lalu memakai `signingConfigs.getByName("debug")`. `docs/release-report.md` Week 14 mencatat AAB lokal bertanda `CN=Android Debug`. CI sudah aman karena `REQUIRE_RELEASE_SIGNING=true`, tetapi build lokal tidak. |
| **Dampak** | AAB/APK debug-signed bisa terunggah atau terbagikan sebagai rilis. Debug key dikenal publik, sehingga siapa pun dapat menandatangani APK pengganti dengan identitas yang sama. |
| **Kemungkinan** | Rendah-Sedang (sudah pernah terjadi di build lokal Week 14) |
| **Severity** | Sedang |
| **Mitigasi** | Fallback ke debug key sekarang harus eksplisit: `ALLOW_DEBUG_SIGNING=true`. Tanpa upload key dan tanpa flag, Gradle berhenti dengan pesan jelas. `tool/ci_local.sh` memasang flag itu otomatis dengan peringatan bila upload key tidak ada, dan berhenti bila `REQUIRE_RELEASE_SIGNING=true`. |
| **Verifikasi** | `security_config_test.dart` memeriksa keberadaan guard. Dinamis: ⬜ `flutter build apk --release` tanpa key harus gagal; dengan `ALLOW_DEBUG_SIGNING=true` harus berhasil. |
| **Risiko baru** | `flutter run --release` tanpa key kini gagal kecuali flag diset. Ini perubahan alur kerja yang disengaja. |
| **Status** | Diperbaiki (Gradle/skrip), dijalankan ⬜ |

### SEC-004: Build rilis tanpa obfuscation

| Field | Isi |
|---|---|
| **Bukti** | `docs/release-report.md` Week 14, "Batasan yang diketahui": *Build tidak di-obfuscate*. `ci_local.sh` dan `week14-beta-release.yml` memanggil `flutter build appbundle --release` tanpa `--obfuscate`. |
| **Dampak** | Nama kelas/fungsi terbaca di biner. Tidak ada rahasia yang tertanam, jadi dampaknya terbatas pada kemudahan analisis logika. |
| **Severity** | Sedang |
| **Mitigasi** | `ci_local.sh` memakai `--obfuscate --split-debug-info=build/symbols`. |
| **Yang belum** | Workflow `.github/workflows/week14-beta-release.yml` belum diubah (terikat folder Week 14 dan akun GitHub masih terkunci billing menurut release report). Simbol belum diunggah ke Crashlytics. Obfuscation bukan enkripsi dan bukan kontrol utama. |
| **Verifikasi** | ⬜ Bandingkan `unzip -p app-release.apk lib/arm64-v8a/libapp.so \| strings \| grep -c SecureResponseCache` sebelum (>0) dan sesudah (0). Uji manual build hasil obfuscation: alur tambah/cari/hapus catatan dan chat AI. |
| **Status** | Sebagian |

### SEC-005: SQLite catatan tidak terenkripsi

`lib/data/local/db.dart` membuka `offline_notes.db` dengan `sqflite` tanpa enkripsi. Dalam sandbox Android file ini tidak dapat dibaca aplikasi lain; setelah SEC-002, backup tidak lagi membawanya. Menambah SQLCipher berarti dependensi baru, manajemen kunci (kunci harus disimpan di secure storage), dan migrasi data, untuk data berklasifikasi konfidensial di aplikasi tanpa akun. **Diterima** dengan syarat yang ditulis di R-01: bila aplikasi nanti menyimpan data kesehatan, akademik, atau kredensial, keputusan ini ditinjau ulang.

### SEC-006: Tanpa certificate pinning

Dua endpoint: `api.groq.com` (pihak ketiga, tidak dikendalikan) dan `jsonplaceholder.typicode.com` (data publik demo). Modul menyarankan tidak mem-pin domain yang tidak dikendalikan, karena rotasi sertifikat mereka dapat mematikan aplikasi tanpa peringatan. Diterima (R-02). Pinning menjadi relevan bila ada backend sendiri.

### SEC-007: Pesan error mentah tampil di UI

Contoh: `lib/pages/settings_page.dart` menampilkan `Text(err.toString())` dan `Text('Error: $err')`; Week 14 sudah mencatat hal serupa di daftar catatan. Dampak: detail internal (path, nama tabel) terlihat pengguna dan tertangkap tangkapan layar. Belum diperbaiki karena menyentuh banyak halaman dan test widget yang mungkin mencocokkan teks. Usulan: satu fungsi `friendlyError(Object)` yang memetakan tipe error ke pesan umum, memakai `redactForLogs` untuk log.

### SEC-008: Data ke pihak ketiga (Groq)

`SendChatMessageUseCase` mengirim hingga 10 judul catatan (setelah `redactPii`) dan pertanyaan ke Groq. `redactPii` hanya menutup email, NIK 16 digit, dan nomor telepon Indonesia; nama orang, alamat, dan nomor lain lolos. Pengguna sendiri yang memasukkan key dan memulai chat, tetapi belum ada pemberitahuan di UI tentang apa yang dikirim. Usulan: teks penjelasan di dialog API key dan opsi mematikan konteks judul. Dicatat di R-03.

### SEC-009: `namespace` tidak sinkron

`namespace = "com.example.week5_offline_notes"` sementara `applicationId = "id.hafis.catatanbeta"`. Tidak berdampak keamanan langsung, tetapi prefiks `com.example` dan sisa nama Week 5 membingungkan audit. Mengubah namespace berarti memindahkan `MainActivity.kt` dan menyesuaikan Firebase, jadi dipisah dari sprint ini.

### SEC-010: Audit dependensi

Belum dijalankan. `pubspec.yaml` memuat paket berfokus keamanan (`flutter_secure_storage`, `dio`, `http`, Firebase) yang perlu dicek. Jalankan `flutter pub outdated` dan `flutter pub deps --style=compact`, lalu catat keputusan per paket di sini. ⬜

---

## 3. Kontrol yang diperiksa dan sudah baik

| Kontrol | Bukti |
|---|---|
| API key di secure storage, tidak di kode | `ApiKeyStore` memakai `FlutterSecureStorage`; `pattern gsk_…` tidak ditemukan di `lib/` dan `test/` (dijaga `security_config_test.dart`) |
| Input key disembunyikan | `ApiKeyDialog`: `obscureText: true`, `autocorrect: false` |
| Redaksi log dan error | `redactForLogs` (Bearer, JWT, `gsk_`, query URL, PII) + 7 test; `RedactedError`; `recordError` memakai redaksi |
| Telemetry minim data | Parameter event hanya enum; deskripsi umpan balik tidak dikirim (test Week 14) |
| Kuota dan batas input | `dailyRequestLimit = 20`, `maxQuestionLength = 500`, `max_completion_tokens: 512` membatasi biaya penyalahgunaan |
| Permission minimum | Hanya `INTERNET`; satu activity exported (launcher) |
| Rahasia build di luar Git | `.gitignore`: `key.properties`, `*.jks`, `*.keystore`, `google-services.json` |
| CI | Action di-pin ke SHA, `permissions: contents: read`, secret hanya di environment `beta-release`, keystore dihapus di step akhir (`if: always()`) |
| Pesan untuk model | System prompt melarang meminta data pribadi; konteks tidak berisi isi catatan, hanya judul |

## 4. Temuan yang diperlukan untuk laporan (isi sendiri)

- ⬜ Tangkapan layar `run-as` sebelum dan sesudah SEC-001 (samarkan nilai).
- ⬜ Hasil `flutter test` dan `flutter analyze` setelah patch.
- ⬜ Hasil `apkanalyzer manifest print` untuk SEC-002.
- ⬜ Hasil build tanpa/ dengan `ALLOW_DEBUG_SIGNING` untuk SEC-003.
