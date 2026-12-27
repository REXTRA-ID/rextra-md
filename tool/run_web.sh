#!/usr/bin/env sh
# Jalankan aplikasi di browser dari keadaan bersih.
#
# flutter run -d chrome memakai ulang profil browser di .dart_tool/chrome-device,
# jadi cache HTTP, localStorage (sesi login, persona terakhir), dan service
# worker dari run sebelumnya ikut terbawa. Skrip ini menghapus profil itu dulu.
#
# Pakai:
#   tool/run_web.sh                      # backend default (lib/core/env)
#   API_BASE_URL=http://localhost:8090/api/v1 tool/run_web.sh
#   CHROME_EXECUTABLE=/usr/bin/brave tool/run_web.sh
# Argumen tambahan diteruskan ke flutter run, mis. tool/run_web.sh --release
set -eu
cd "$(dirname "$0")/.."

rm -rf .dart_tool/chrome-device

set -- -d chrome --web-port="${WEB_PORT:-5001}" "$@"
if [ -n "${API_BASE_URL:-}" ]; then
  set -- "$@" --dart-define=API_BASE_URL="$API_BASE_URL"
fi
exec flutter run "$@"
