#!/bin/bash
set -euo pipefail

mobil="$(cd "$(dirname "$0")" && pwd)"
kok="$(dirname "$mobil")"
if ! command -v flutter >/dev/null; then
    echo "Flutter 3.41 veya üstü gerekli. Bu betik kurulum yapmaz." >&2
    exit 1
fi

sablon="$(mktemp -d)"
trap 'rm -rf "$sablon"' EXIT
if [[ ! -d "$mobil/ios" || ! -d "$mobil/web" ]]; then
    flutter create --no-pub --platforms=ios,web --project-name kapali_alan "$sablon"
fi
for platform in ios web; do
    if [[ ! -d "$mobil/$platform" ]]; then
        cp -R "$sablon/$platform" "$mobil/$platform"
    fi
done

cp "$mobil/ios_kaynak/AppDelegate.swift" "$mobil/ios/Runner/AppDelegate.swift"
python3 - "$mobil/ios/Runner/Info.plist" <<'PY'
import plistlib
import sys
from pathlib import Path

path = Path(sys.argv[1])
info = plistlib.loads(path.read_bytes())
info["NSCameraUsageDescription"] = "Kat ve başlangıç noktasını belirleyen QR kodu okumak için kamera kullanılır."
info["NSMicrophoneUsageDescription"] = "Oda numarasını veya hedef adını söyleyerek aramak için mikrofon kullanılır."
info["NSSpeechRecognitionUsageDescription"] = "Söylediğiniz hedefi cihaz üzerinde Türkçe metne dönüştürmek için konuşma tanıma kullanılır."
info["NSMotionUsageDescription"] = "Kat planında konum tahmini için adım sayısı ve telefon yönü, adım uzunluğunu kalibre etmek için ölçülen yürüyüşün adım sayısı kullanılır."
info["UISupportedInterfaceOrientations"] = ["UIInterfaceOrientationPortrait"]
info["UISupportedInterfaceOrientations~ipad"] = ["UIInterfaceOrientationPortrait"]
path.write_bytes(plistlib.dumps(info, sort_keys=False))
PY

mkdir -p "$mobil/varliklar"
cp "$kok/veriler/pilot/ek_bina.json" "$mobil/varliklar/"
for kat in zemin_kat kat_1 kat_2 kat_3; do
    cp "$kok/veriler/kaynak_kat_planlari/$kat.png" "$mobil/varliklar/"
done
