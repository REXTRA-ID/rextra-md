#!/usr/bin/env bash
# Membangun versi rilis dengan kunci sekali pakai dan konfigurasi Firebase
# tiruan. Hasilnya hanya untuk uji, tidak bisa diunggah ke Google Play.
# Menolak berjalan bila kunci atau konfigurasi asli ada di folder ini.
set -euo pipefail
cd "$(dirname "$0")/../.."
export REXTRA_BUILD_UJI=1

if [ -e android/key.properties ] || [ -e android/app/google-services.json ]; then
  echo "Berkas rilis asli ada di android/. Skrip ini hanya untuk CI." >&2
  exit 1
fi
kunci=$(mktemp -d)
trap 'rm -rf "$kunci" android/key.properties android/app/google-services.json' EXIT

cp scripts/ci/google-services.uji.json android/app/google-services.json
bangun() { flutter build "$@" --no-pub --release; }
server=--dart-define=API_BASE_URL=https://uji.invalid/api/v1

# Pagar rilis harus benar-benar menolak, dengan alasan yang tepat.
tolak() {
  local alasan=$1; shift
  if bangun apk --target-platform android-x64 "$@" > "$kunci/log" 2>&1; then
    echo "Versi rilis seharusnya ditolak: $alasan" >&2; exit 1
  fi
  grep -q "$alasan" "$kunci/log" || { cat "$kunci/log" >&2; exit 1; }
  echo "ditolak dengan benar: $alasan"
}
tolak "butuh alamat server https" --dart-define=API_BASE_URL=http://uji.invalid/api/v1
tolak "butuh kunci tanda tangan" "$server"

sandi=$(head -c 24 /dev/urandom | base64 | tr -dc a-zA-Z0-9)
keytool -genkeypair -keystore "$kunci/uji.jks" -storetype PKCS12 -alias uji \
  -keyalg RSA -keysize 2048 -validity 2 -dname "CN=uji" \
  -storepass "$sandi" -keypass "$sandi" 2> /dev/null
printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=uji\nkeyPassword=%s\n' \
  "$kunci/uji.jks" "$sandi" "$sandi" > android/key.properties

bangun appbundle "$server"
bangun apk --target-platform android-x64 "$server"
