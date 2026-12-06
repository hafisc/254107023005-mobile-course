# Threat Model - Catatan Beta (Week 15)

**Objek**: aplikasi Flutter *Catatan Beta* `1.2.0+3` (`id.hafis.catatanbeta`), kode dari `14-week-14-deployment-monitoring`.
**Tanggal**: 6 Desember 2026 · **Metode**: review statis kode dan konfigurasi. Tidak ada pengujian pada backend atau layanan pihak lain.

## 1. Gambaran sistem

```
Pengguna ──> Aplikasi Flutter ──HTTPS──> api.groq.com        (chat AI, key milik pengguna)
                 │          └──HTTPS──> jsonplaceholder.typicode.com (data publik demo)
                 ├── SQLite  offline_notes.db   (catatan, cache posts)
                 ├── SharedPreferences          (tema, waktu buka, kuota AI)
                 ├── Secure storage             (API key Groq, cache jawaban AI*)
                 └── Firebase Crashlytics/Analytics (jika google-services.json ada)

Pengembang ──> repo Git ──> GitHub Actions (environment beta-release) ──> AAB ──> Play Internal testing
```
\* sebelum Week 15 cache jawaban AI ada di SharedPreferences (SEC-001).

Aplikasi **tidak punya backend sendiri** dan tidak ada login. Karena itu otorisasi server, IDOR, dan siklus hidup token (M3) tidak berlaku sekarang. Satu-satunya kredensial di perangkat adalah API key Groq milik pengguna.

## 2. Aset, ancaman, kontrol

| # | Aset | Klasifikasi | Ancaman (siapa → bagaimana) | Kontrol yang sudah ada | Risiko awal |
|---|---|---|---|---|---|
| A1 | API key Groq pengguna | Terbatas | Penyerang dengan akses fisik/root membaca penyimpanan; malware membaca log/clipboard; kebocoran lewat Crashlytics | `flutter_secure_storage` (`ApiKeyStore`), field `obscureText`, `redactForLogs` menyamarkan `gsk_…`/Bearer sebelum ke Crashlytics, tidak ada key di kode | **Rendah** |
| A2 | Isi catatan (`notes.title/body`) | Konfidensial | Backup (`adb backup`/cloud) mengeluarkan `offline_notes.db`; perangkat di-root | App sandbox Android; ***backup belum dimatikan*** | **Tinggi** (SEC-002) |
| A3 | Cache jawaban AI (pertanyaan + judul catatan + jawaban) | Konfidensial | Dibaca dari `shared_prefs/*.xml` pada perangkat di-root atau lewat backup | `redactPii` pada pertanyaan; ***tersimpan polos di SharedPreferences, tanpa batas retensi*** | **Tinggi** (SEC-001) |
| A4 | Lalu lintas jaringan (pertanyaan AI, header Authorization) | Terbatas | MITM pada Wi-Fi publik; downgrade ke HTTP | HTTPS pada semua endpoint, validasi sertifikat bawaan; ***cleartext belum dilarang di manifest*** | **Sedang** (SEC-002) |
| A5 | Upload keystore, `key.properties`, `google-services.json`, secrets CI | Terbatas | Ter-commit ke Git; bocor di log CI; AAB uji terunggah dengan debug key | `.gitignore` memuat keystore/properties/google-services; secret hanya di environment `beta-release`; `REQUIRE_RELEASE_SIGNING` di CI; ***lokal diam-diam jatuh ke debug key*** | **Sedang** (SEC-003) |
| A6 | Biner rilis (AAB/APK) | Internal | Dibongkar untuk membaca logika, endpoint, string | Tidak ada obfuscation ***(belum)*** | **Sedang** (SEC-004) |
| A7 | Data telemetry (Crashlytics/Analytics) | Internal | Data pribadi ikut terkirim lewat pesan error atau parameter event | `RedactedError`, parameter event hanya enum, deskripsi umpan balik tidak dikirim, test untuk itu | **Rendah** |
| A8 | Rantai pasok (paket pub.dev, GitHub Actions) | Internal | Paket usang/berbahaya; action dibajak | Action di-*pin* ke SHA commit, `pubspec.lock` ada, `permissions: contents: read`; ***audit dependensi belum dilakukan*** | **Sedang** (SEC-010) |

## 3. Pemetaan OWASP Mobile Top 10 (2024)

| Kode | Relevan? | Catatan untuk aplikasi ini | Temuan |
|---|---|---|---|
| M1 Improper Credential Usage | Ya | Key di secure storage; tidak ada hardcoded key. Perlu dijaga lewat test regresi. | - (kontrol OK) |
| M2 Supply Chain | Ya | Audit dependensi belum dijalankan; AAB bisa ditandatangani debug key | SEC-003, SEC-010 |
| M3 Insecure Auth/Authz | Tidak (belum) | Tidak ada backend/login | - |
| M4 Input/Output Validation | Sebagian | Validasi judul/pertanyaan di klien (cukup untuk app lokal); respons API di-parse defensif | SEC-007 |
| M5 Insecure Communication | Ya | HTTPS, tetapi cleartext belum dilarang; tanpa pinning ke pihak ketiga | SEC-002, SEC-006 |
| M6 Inadequate Privacy Controls | Ya | Judul catatan dikirim ke Groq; error mentah ke UI | SEC-007, SEC-008 |
| M7 Insufficient Binary Protections | Ya | Tanpa obfuscation | SEC-004 |
| M8 Security Misconfiguration | Ya | `allowBackup` default aktif | SEC-002, SEC-009 |
| M9 Insecure Data Storage | Ya | Cache AI polos; SQLite polos | SEC-001, SEC-005 |
| M10 Insufficient Cryptography | Tidak | Tidak ada kriptografi buatan sendiri | - |

## 4. Penilaian risiko

Skala: Likelihood dan Impact masing-masing Rendah/Sedang/Tinggi; Risiko = kombinasi keduanya.

| Risiko | Likelihood | Impact | Level awal | Penanganan |
|---|---|---|---|---|
| Cache AI terbaca dari penyimpanan | Sedang (butuh root/backup) | Tinggi (judul catatan pribadi) | **Tinggi** | Diperbaiki: SEC-001 |
| Backup mengeluarkan DB catatan | Sedang | Tinggi | **Tinggi** | Diperbaiki: SEC-002 |
| AAB debug-signed terunggah | Rendah (CI sudah menjaga) | Tinggi | **Sedang** | Diperbaiki: SEC-003 |
| Biner mudah dianalisis | Tinggi | Rendah (tidak ada rahasia di biner) | **Sedang** | Diperbaiki sebagian: SEC-004 |
| DB catatan polos di perangkat di-root | Rendah | Sedang | **Sedang** | Diterima: SEC-005 |

## 5. Batas model ini

- Perangkat yang sudah di-root dengan penyerang berpengalaman dianggap di luar kemampuan pertahanan klien. Tujuannya mempersulit dan mengurangi dampak, bukan menjamin.
- Jika nanti ada backend dan login, threat model ini harus diperbarui (M3, siklus hidup token, pinning ke domain sendiri).
