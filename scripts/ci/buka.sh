#!/usr/bin/env bash
# Memasang APK rilis di emulator, membukanya, dan memastikan tidak berhenti.
set -euo pipefail
paket=id.rextra.student
mkdir -p layar
adb install -r "$1"
adb logcat -c
adb shell monkey -p "$paket" -c android.intent.category.LAUNCHER 1 > /dev/null

for detik in 10 30; do
  sleep $((detik == 10 ? 10 : 20))
  adb exec-out screencap -p > "layar/$detik-detik.png"
done
adb logcat -d > layar/logcat.txt

adb shell pidof "$paket" || { echo "Aplikasi berhenti." >&2; exit 1; }
if grep -E "FATAL EXCEPTION|Fatal signal|E flutter|I flutter *: Uncaught error|ANR in $paket" layar/logcat.txt; then
  echo "Ada error saat aplikasi dibuka." >&2
  exit 1
fi
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$paket" ||
  { echo "Aplikasi tidak ada di layar depan." >&2; exit 1; }
