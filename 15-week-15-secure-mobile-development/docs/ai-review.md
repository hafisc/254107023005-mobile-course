# AI Review - Catatan Beta (Week 15)

Dokumen ini mencatat review keamanan berbantuan AI sesuai kebijakan AI Challenge: prompt, konteks yang disamarkan, hipotesis AI, **koreksi setelah verifikasi**, dan keputusan akhir.

> **Catatan kejujuran.** Review ini dikerjakan oleh asisten AI (Claude) yang membaca langsung berkas proyek, bukan dari potongan yang Anda tempel ke chat terpisah. Karena itu tidak ada "prompt mentah" yang pernah dikirim; prompt di bawah adalah rumusan tugas yang dikerjakan, dan dapat Anda pakai ulang. Bagian refleksi pribadi di dokumen `refleksi.md` perlu Anda baca, ubah, dan setujui sendiri.

## 1. Prompt yang dipakai

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter (catatan offline + chat AI via Groq), SQLite, SharedPreferences,
flutter_secure_storage, Dio dan http, Firebase Crashlytics. Tidak ada login/backend sendiri.
Tugas: petakan kode dan konfigurasi berikut ke OWASP Mobile Top 10 (2024).
Untuk tiap temuan: kategori, alasan, dampak, bukti yang perlu diperiksa, langkah verifikasi.
Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.
Kode: ai_local_stores.dart, groq_ai_repository.dart, posts_repository.dart, prefs.dart,
AndroidManifest.xml, build.gradle.kts, redact_for_logs.dart, telemetry.dart, tool/ci_local.sh,
week14-beta-release.yml (tanpa google-services.json, keystore, dan nilai secret).
```

Konteks yang tidak diberikan: nilai API key, keystore, `google-services.json`, isi catatan nyata.

## 2. Hipotesis AI dan hasil verifikasi

| # | Hipotesis | Hasil verifikasi pada kode | Keputusan |
|---|---|---|---|
| H1 | "API key Groq kemungkinan disimpan di SharedPreferences (M9/M1)" | **Ditolak.** `ApiKeyStore` memakai `FlutterSecureStorage`. | Dicatat sebagai kontrol baik, tanpa perbaikan. |
| H2 | "Cache jawaban AI berpotensi memuat data pengguna dan disimpan di prefs" | **Dikonfirmasi.** `PrefsResponseCache` menulis `ai_cache` polos; kunci cache memuat judul catatan. | SEC-001, diperbaiki. |
| H3 | "Manifest tidak menonaktifkan backup" | **Dikonfirmasi** dengan membaca manifest: atribut tidak ada, nilai bawaan `true`. | SEC-002, diperbaiki. |
| H4 | "Tambahkan network security config dan cleartext=false, maka klien Dio/http terlindungi dari HTTP" | **Sebagian ditolak.** `dart:io` tidak memakai Android network security config. Konfigurasi hanya melindungi stack native. Perlindungan untuk `http`/`dio` bertumpu pada HTTPS-only di kode. | Konfigurasi tetap dipasang sebagai defense in depth, batasnya ditulis di SEC-002, dan ditambah test "tidak ada `http://` di `lib/`". |
| H5 | "Terapkan certificate pinning dengan Dio seperti contoh modul" | **Ditolak untuk app ini.** Groq memakai paket `http`, bukan Dio; Dio hanya untuk `jsonplaceholder`, domain pihak ketiga. Modul sendiri melarang pin domain yang tidak dikendalikan. | Diterima sebagai risiko R-02. |
| H6 | "Authorization header mungkin bocor ke log/Crashlytics" | **Ditolak.** Tidak ada logging header; `redactForLogs` menyamarkan Bearer/JWT/`gsk_`; ada test. | Tanpa perbaikan. |
| H7 | "Pesan error tampil mentah ke pengguna" | **Dikonfirmasi** di `settings_page.dart` (`err.toString()`). Dampaknya rendah. | SEC-007, terbuka. |
| H8 | "Release jatuh ke debug key" | **Dikonfirmasi** di `build.gradle.kts` dan di release report Week 14. CI sudah terlindungi, lokal belum. | SEC-003, diperbaiki. |
| H9 | "Tidak ada Firebase config di repo" | **Benar**, dan baik: `google-services.json` di `.gitignore`. Bukan temuan. | - |

## 3. Yang AI mungkin lewatkan (false negative yang dicek)

- Riwayat Git belum diperiksa untuk secret lama: ⬜ jalankan `git log -p -S "gsk_" --all` dan `git log --all -- '*.jks' key.properties google-services.json`. Bila ada hasil, anggap bocor dan rotasi.
- Folder `build/` dan `coverage/` ada di disk; `.gitignore` mengecualikan keduanya. Tidak diperiksa isinya.
- iOS (`Info.plist`, Keychain accessibility) tidak ditinjau karena target rilis adalah Android.

## 4. Refactoring Challenge

**Temuan dipilih**: SEC-001 (prioritas tertinggi bersama SEC-002).
**Perubahan**: `PrefsResponseCache` → `SecureResponseCache` di belakang antarmuka `SecretKeyValueStore` agar dapat dites tanpa plugin.
**Bukti**: `test/secure_response_cache_test.dart`. ⬜ hasil eksekusi belum ada.
**Alasan keputusan akhir**: antarmuka domain `AiResponseCache` tidak berubah, sehingga `SendChatMessageUseCase` dan test-nya tidak tersentuh; kebijakan retensi 7 hari ditambahkan karena data tidak perlu disimpan lebih lama daripada manfaat cache.

## 5. Checklist verifikasi AI

- [x] Temuan merujuk kode yang benar-benar ada (dibaca langsung dari berkas)
- [x] False positive dicatat (H1, H5, H6)
- [ ] False negative: riwayat Git dan dependensi belum dicek
- [ ] Rekomendasi cocok untuk versi paket: opsi platform `flutter_secure_storage` 10.x **tidak diubah** karena belum diperiksa pada dokumentasi versi tersebut
- [x] Risiko dari perbaikan dicatat per temuan
- [ ] Test sudah dijalankan: belum
