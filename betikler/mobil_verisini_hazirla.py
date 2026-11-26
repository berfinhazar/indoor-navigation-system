"""Mobil varlık kopyasına isteğe bağlı yerel kişi takma adlarını ekle."""
import argparse
import json
from pathlib import Path

try:
    from .kisi_etiketlerini_ayir import json_yaz
except ImportError:
    from kisi_etiketlerini_ayir import json_yaz


def varligi_yaz(veri, kisi_dosyasi, cikti):
    if veri.resolve() == cikti.resolve():
        raise ValueError('Girdi ve mobil çıktı ayrı dosyalar olmalı.')
    model = json.loads(veri.read_text(encoding='utf-8'))
    if kisi_dosyasi is not None:
        kisiler = json.loads(kisi_dosyasi.read_text(encoding='utf-8'))
        if not isinstance(kisiler, dict) or any(
            not isinstance(adlar, list) or not all(isinstance(ad, str) for ad in adlar)
            for adlar in kisiler.values()
        ):
            raise ValueError('Kişi dosyası oda kimliği → ad listesi biçiminde olmalı.')
        for oda in [*model['rooms'], *model['targets']]:
            if adlar := kisiler.get(oda['id']):
                oda['aliases'] = list(dict.fromkeys([*oda.get('aliases', []), *adlar]))
    json_yaz(cikti, model)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('veri', type=Path)
    parser.add_argument('cikti', type=Path)
    parser.add_argument('--kisiler', type=Path)
    args = parser.parse_args()
    varligi_yaz(args.veri, args.kisiler, args.cikti)
