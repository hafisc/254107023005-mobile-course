#!/usr/bin/env bash
# Week 15: pemeriksaan keamanan statis sederhana. Hasil adalah BAHAN TINJAUAN
# manual, bukan vonis: setiap temuan harus dicek pada konteks kodenya.
#
#   bash tool/security_scan.sh            # dari root proyek
set -uo pipefail
cd "$(dirname "$0")/.."

section() { printf '\n==> %s\n' "$*"; }

section "1. Kandidat secret di lib/ test/ (nama variabel & dokumentasi = false positive)"
grep -RInE --include='*.dart' '(api[_-]?key|secret|password|token)' lib test || echo "(tidak ada)"

section "2. Pola kunci/token nyata di seluruh pohon kerja (di luar build, .git)"
grep -RInE --exclude-dir=build --exclude-dir=.dart_tool --exclude-dir=.git --exclude-dir=coverage \
  -e 'gsk_[A-Za-z0-9]{20,}' -e 'AIza[0-9A-Za-z_-]{35}' -e 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' \
  -e '-----BEGIN (RSA |EC )?PRIVATE KEY-----' . || echo "(tidak ada)"

section "3. URL http:// (cleartext) di lib/"
grep -RIn --include='*.dart' "http://" lib || echo "(tidak ada)"

section "4. File rahasia yang ter-track Git"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files | grep -E '(key\.properties$|\.jks$|\.keystore$|google-services\.json$|\.env$)' \
    | grep -v '\.example$' || echo "(tidak ada)"
else
  echo "(bukan repositori Git, dilewati)"
fi

section "5. Konfigurasi Android"
grep -nE 'allowBackup|usesCleartextTraffic|networkSecurityConfig|debuggable|exported' \
  android/app/src/main/AndroidManifest.xml

section "6. Dependensi usang (tinjau manual)"
flutter pub outdated 2>/dev/null | head -40 || echo "(flutter tidak tersedia)"
