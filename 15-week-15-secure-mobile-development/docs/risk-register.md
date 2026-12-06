# Risk Register - Catatan Beta (Week 15)

**Diperbarui**: 6 Desember 2026 · **Pemilik**: pengembang aplikasi · **Tinjau ulang**: setiap rilis, dan segera bila aplikasi mendapat backend, login, atau jenis data baru.

Level = kombinasi Likelihood (K) dan Impact (D). R = Rendah, S = Sedang, T = Tinggi.

## 1. Risiko sisa

| ID | Risiko | Temuan | K | D | Level sisa | Keputusan | Pemicu tinjau ulang |
|---|---|---|---|---|---|---|---|
| R-01 | Catatan di SQLite tidak terenkripsi; terbaca pada perangkat di-root | SEC-005 | R | S | **Rendah-Sedang** | **Diterima** | Aplikasi menyimpan data kesehatan/akademik/kredensial, atau ada permintaan enkripsi dari pengguna |
| R-02 | Tanpa certificate pinning; MITM dengan CA yang dipasang pengguna/penyerang pada Dart `http`/`dio` | SEC-006 | R | S | **Rendah** | **Diterima** | Ada backend sendiri (pin domain sendiri + rencana rotasi) |
| R-03 | Judul catatan (setelah redaksi terbatas) dikirim ke Groq; nama/alamat bisa lolos | SEC-008 | S | S | **Sedang** | **Dimitigasi sebagian**, sisanya ditangani sprint berikut | Sebelum distribusi di luar tester internal |
| R-04 | Backup dimatikan: catatan hilang saat ganti perangkat | SEC-002 | S | R | **Rendah** | **Diterima** (trade-off disengaja) | Sinkronisasi server tersedia |
| R-05 | Error mentah tampil di UI | SEC-007 | S | R | **Rendah** | Terbuka, dijadwalkan | Sprint berikut |
| R-06 | Build tanpa obfuscation di workflow CI; simbol belum diunggah | SEC-004 | T | R | **Rendah** | Terbuka, dijadwalkan | Sebelum rilis produksi |
| R-07 | Kerentanan di dependensi yang belum diaudit | SEC-010 | S | S | **Sedang** | Terbuka: jalankan audit | Sebelum rilis beta berikutnya |
| R-08 | Perangkat di-root + penyerang memodifikasi/menyadap aplikasi | (di luar kontrol klien) | R | S | **Rendah** | **Diterima** | Bila ada aksi bernilai tinggi di server, deteksi root/Play Integrity |

## 2. Alasan menerima risiko

- **R-01**: data adalah catatan teks pribadi, tanpa akun dan tanpa kredensial. Sandbox Android melindungi dari aplikasi lain, dan backup sudah ditutup (SEC-002). Enkripsi basis data menambah dependensi native, manajemen kunci, dan risiko kehilangan data saat kunci hilang. Biaya melebihi manfaat pada tahap ini.
- **R-02**: kedua endpoint dikendalikan pihak lain. Pinning ke domain yang tidak kita miliki dapat memutus semua pengguna saat mereka merotasi sertifikat, tanpa kita diberi tahu. TLS biasa dengan validasi bawaan tetap aktif.
- **R-04**: tanpa backend, tidak ada jalur pemulihan lain, tetapi membiarkan `allowBackup` aktif membuka kebocoran data pribadi lewat backup. Untuk app catatan pribadi, kerahasiaan dipilih di atas kenyamanan pemulihan; pengguna perlu diberi tahu di catatan rilis.
- **R-08**: klien tidak dapat dipercaya sepenuhnya. Karena tidak ada aksi bernilai di server, upaya deteksi root tidak sebanding.

## 3. Rencana tindak lanjut

| Prioritas | Tindakan | Risiko |
|---|---|---|
| 1 | Jalankan `flutter pub outdated`, catat keputusan per paket | R-07 |
| 2 | Teks pemberitahuan data ke pihak ketiga + opsi mematikan konteks judul | R-03 |
| 3 | `friendlyError()` dan penggantian `err.toString()` di UI | R-05 |
| 4 | Tambah `--obfuscate --split-debug-info` ke workflow rilis dan unggah simbol ke Crashlytics | R-06 |
