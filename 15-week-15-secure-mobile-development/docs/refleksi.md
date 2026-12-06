# Refleksi - Week 15: Secure Mobile Development

> **Draf.** Jawaban di bawah disusun dari temuan review. Baca, ubah dengan kata-kata Anda, dan hapus yang tidak Anda setujui sebelum dikumpulkan.

### 1. Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?

Penyimpanan data pengguna di perangkat (M9). Aplikasi ini tidak punya backend, sehingga seluruh nilainya ada di perangkat: catatan di SQLite dan riwayat chat AI. Temuan terbesar adalah cache jawaban AI yang tersimpan polos di SharedPreferences dan memuat judul catatan pengguna (SEC-001), ditambah backup Android yang aktif karena `allowBackup` tidak pernah diatur (SEC-002). Keduanya mudah terlewat karena aplikasi tampak berfungsi normal, dan keduanya bukan bug kode melainkan keputusan yang tidak pernah diambil.

### 2. Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?

Yang belum ada: pengaturan backup, larangan cleartext, guard signing lokal, obfuscation di CI, dan audit dependensi. Prioritas memakai kombinasi likelihood dan impact. SEC-001 dan SEC-002 didahulukan karena menyangkut data pribadi dan mudah direproduksi dengan alat standar. SEC-003 menyusul karena sudah pernah terjadi (debug key pada AAB lokal Week 14). Yang berdampak rendah, seperti pesan error mentah dan namespace, dijadwalkan.

### 3. Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?

Tiga hipotesis ditolak atau dikoreksi (rincian di `ai-review.md`): (a) "API key di SharedPreferences": salah, sudah di secure storage. (b) "Pasang pinning Dio": tidak cocok, karena Groq memakai `http`, bukan Dio, dan domain pihak ketiga tidak boleh di-pin. (c) "Network security config melindungi klien Dart": hanya sebagian benar, `dart:io` memakai trust store sendiri, jadi konfigurasi itu hanya defense in depth. Pelajarannya: rekomendasi AI yang masuk akal secara umum perlu dicocokkan dengan paket yang benar-benar dipakai.

### 4. Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?

SQLite tanpa enkripsi (R-01), tanpa certificate pinning ke pihak ketiga (R-02), dan hilangnya catatan saat ganti perangkat karena backup dimatikan (R-04). Justifikasinya: data adalah catatan teks tanpa akun/kredensial, domain bukan milik kita, dan kerahasiaan dipilih di atas kenyamanan pemulihan. Setiap keputusan punya pemicu tinjau ulang di `risk-register.md`.

### Catatan proses

Perbaikan ditulis tanpa dapat menjalankan Flutter di lingkungan kerja AI, sehingga test dan analisis statis harus dijalankan sendiri. Hasilnya belum ada dan tidak boleh diklaim sebelum dijalankan.
