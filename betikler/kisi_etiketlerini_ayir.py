"""Etiketteki unvanlı kişi adlarını yerel oda dizinine taşı."""
import argparse
import json
from pathlib import Path
import re
from tempfile import NamedTemporaryFile

UNVAN = re.compile(
    r'(?<!\w)(?:Prof(?:esör)?\.?|Doç(?:ent)?\.?|Dr\.|Arş\.\s*Gör\.|Araştırma\s+Görevlisi)\s+',
    re.IGNORECASE,
)


def kisileri_ayir(etiket, kat):
    kisiler = {}
    for oda in etiket['regions']:
        if oda['type'] != 'room_candidate':
            continue
        ad = oda.get('name', '')
        eslesme = UNVAN.search(ad)
        if not eslesme:
            continue
        kimlik = f"etiket:{kat}:{oda['id']}"
        kisiler[kimlik] = [ad[eslesme.start():].strip()]
        oda_adi = ad[:eslesme.start()].strip(' :-·')
        if oda_adi.endswith('Bölüm Başkanı'):
            oda_adi = oda_adi.removesuffix('Bölüm Başkanı') + 'Bölüm Başkanlığı'
        oda['name'] = oda_adi
    return kisiler


def json_yaz(dosya, veri):
    dosya.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(mode='w', encoding='utf-8', dir=dosya.parent, delete=False) as gecici:
        yol = Path(gecici.name)
        try:
            json.dump(veri, gecici, ensure_ascii=False, indent=2)
            gecici.write('\n')
            gecici.flush()
            yol.replace(dosya)
        finally:
            yol.unlink(missing_ok=True)


def yerel_kisileri_guncelle(dosya, kisiler):
    if not kisiler:
        return
    mevcut = json.loads(dosya.read_text(encoding='utf-8')) if dosya.is_file() else {}
    for oda, adlar in kisiler.items():
        mevcut[oda] = list(dict.fromkeys([*mevcut.get(oda, []), *adlar]))
    json_yaz(dosya, mevcut)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--kat', default='kat_3')
    parser.add_argument('--veri', type=Path, default=Path(__file__).resolve().parents[1] / 'veriler')
    args = parser.parse_args()
    if not re.fullmatch(r'kat_\d+|zemin_kat', args.kat):
        parser.error('Geçersiz kat kimliği.')
    dosya = args.veri / 'pilot' / f'etiketler_{args.kat}.json'
    etiket = json.loads(dosya.read_text(encoding='utf-8'))
    kisiler = kisileri_ayir(etiket, args.kat)
    if kisiler:
        yerel_kisileri_guncelle(args.veri / 'yerel' / f'kisiler_{args.kat}.json', kisiler)
        json_yaz(dosya, etiket)
    print(f'{len(kisiler)} oda için kişi kaydı yerel dizine ayrıldı.')


if __name__ == '__main__':
    main()
