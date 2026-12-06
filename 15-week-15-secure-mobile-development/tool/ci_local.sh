#!/usr/bin/env bash
# Week 14: pemeriksaan + build kandidat rilis beta, sama dengan
# .github/workflows/week14-beta-release.yml. Berhenti di kegagalan pertama.
#
#   bash tool/ci_local.sh                 # semua langkah + AAB beta
#   SKIP_BUILD=1 bash tool/ci_local.sh    # tanpa build
#   REQUIRE_RELEASE_SIGNING=true bash tool/ci_local.sh   # gagal bila belum ada upload key
set -euo pipefail
cd "$(dirname "$0")/.."

step() { printf '\n==> %s\n' "$*"; }

# Build beta internal: kanal tercatat di Crashlytics/Analytics, tombol uji aktif.
# Untuk rilis produksi: RELEASE_CHANNEL=production BETA_TOOLS=false.
CHANNEL="${RELEASE_CHANNEL:-internal-beta}"
BETA_TOOLS="${BETA_TOOLS:-true}"
DEFINES=(--dart-define="RELEASE_CHANNEL=$CHANNEL" --dart-define="BETA_TOOLS=$BETA_TOOLS")

step "Versi"
flutter --version | head -1
grep '^version:' pubspec.yaml
echo "Commit: $(git rev-parse --short HEAD 2>/dev/null || echo '-')$(git diff --quiet 2>/dev/null || echo ' (+ perubahan belum di-commit)')"
echo "Kanal: $CHANNEL, BETA_TOOLS=$BETA_TOOLS"
[[ -f android/app/google-services.json ]] && echo "Firebase: dikonfigurasi" || echo "Firebase: TIDAK ada google-services.json (telemetry nonaktif)"
[[ -f android/key.properties || -n "${ANDROID_KEYSTORE_PATH:-}" ]] && echo "Signing: upload key" || echo "Signing: DEBUG key (jangan diunggah)"

step "flutter pub get";            flutter pub get
step "dart format";                dart format --output=none --set-exit-if-changed .
step "flutter analyze";            flutter analyze --fatal-infos
step "flutter test --coverage";    flutter test --coverage

if [[ "${SKIP_BUILD:-0}" == "1" ]]; then
  step "Build dilewati (SKIP_BUILD=1)"
  exit 0
fi

# Week 15 (SEC-003): tanpa upload key, build release hanya boleh jalan bila
# fallback ke debug key dipilih sengaja. Artefaknya tidak boleh diunggah.
if [[ ! -f android/key.properties && -z "${ANDROID_KEYSTORE_PATH:-}" ]]; then
  if [[ "${REQUIRE_RELEASE_SIGNING:-}" == "true" ]]; then
    echo "Upload key tidak ada dan REQUIRE_RELEASE_SIGNING=true: berhenti." >&2; exit 1
  fi
  export ALLOW_DEBUG_SIGNING=true
  echo "PERINGATAN: ALLOW_DEBUG_SIGNING=true, artefak ditandatangani DEBUG key."
fi

# Week 15 (M7): obfuscation. Folder simbol HARUS disimpan untuk membaca stack
# trace produksi (dan diunggah ke Crashlytics bila Firebase aktif).
HARDEN=(--obfuscate --split-debug-info=build/symbols)

step "flutter build appbundle";    flutter build appbundle --release "${HARDEN[@]}" "${DEFINES[@]}"
step "flutter build apk";          flutter build apk --release "${HARDEN[@]}" "${DEFINES[@]}"

step "Artefak"
cd build/app/outputs
sha256sum bundle/release/app-release.aab flutter-apk/app-release.apk | tee checksums.txt
ls -la bundle/release/app-release.aab flutter-apk/app-release.apk
