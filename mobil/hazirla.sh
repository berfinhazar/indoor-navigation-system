#!/bin/bash
set -euo pipefail

mobil="$(cd "$(dirname "$0")" && pwd)"
kok="$(dirname "$mobil")"
veri="$kok/veriler/pilot/ek_bina.json"
kisiler=()
while (($#)); do
    case "$1" in
        --veri|--kisiler)
            if (($# < 2)); then echo "$1 için dosya yolu gerekli." >&2; exit 2; fi
            if [[ "$1" == --veri ]]; then veri="$2"; else kisiler=(--kisiler "$2"); fi
            shift 2
            ;;
        -h|--help)
            echo "Kullanım: bash mobil/hazirla.sh [--veri JSON] [--kisiler JSON]"
            exit 0
            ;;
        *) echo "Geçersiz seçenek: $1" >&2; exit 2 ;;
    esac
done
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
info["CFBundleDisplayName"] = "MediNav"
info["CFBundleName"] = "MediNav"
info["NSCameraUsageDescription"] = "Kat ve başlangıç noktasını belirleyen QR kodu okumak için kamera kullanılır."
info["NSMicrophoneUsageDescription"] = "Oda numarasını veya hedef adını söyleyerek aramak için mikrofon kullanılır."
info["NSSpeechRecognitionUsageDescription"] = "Söylediğiniz hedefi cihaz üzerinde Türkçe metne dönüştürmek için konuşma tanıma kullanılır."
info["NSMotionUsageDescription"] = "Kat planında konum tahmini için adım sayısı ve telefon yönü, adım uzunluğunu kalibre etmek için ölçülen yürüyüşün adım sayısı kullanılır."
info["UISupportedInterfaceOrientations"] = ["UIInterfaceOrientationPortrait"]
info["UISupportedInterfaceOrientations~ipad"] = ["UIInterfaceOrientationPortrait"]
path.write_bytes(plistlib.dumps(info, sort_keys=False))
PY

ikon_katalogu="$mobil/ios/Runner/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ikon_katalogu"
cp "$mobil/ios_kaynak/medinav_ikon.png" "$ikon_katalogu/MediNav.png"
cat > "$ikon_katalogu/Contents.json" <<'JSON'
{
  "images": [
    {
      "filename": "MediNav.png",
      "idiom": "universal",
      "platform": "ios",
      "size": "1024x1024"
    }
  ],
  "info": {
    "author": "xcode",
    "version": 1
  }
}
JSON

mkdir -p "$mobil/varliklar"
if (("${#kisiler[@]}")); then
    python3 "$kok/betikler/mobil_verisini_hazirla.py" "$veri" "$mobil/varliklar/ek_bina.json" "${kisiler[@]}"
else
    cp "$veri" "$mobil/varliklar/ek_bina.json"
fi
for kat in zemin_kat kat_1 kat_2 kat_3; do
    cp "$kok/veriler/kaynak_kat_planlari/$kat.png" "$mobil/varliklar/"
done
