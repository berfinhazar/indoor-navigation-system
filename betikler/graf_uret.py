"""Etiket JSON'larından aday kat grafları ve bağlantı grubu eşleşmeleri üret."""
import argparse
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from sunucu.uygulama.kat_planlari.graf_uretimi import (
    VARSAYILAN_SNAP_PX, graf_uret, kat_gecislerini_uret,
)


def _kat_id(belge):
    kat = str(belge.get('floor', '')).strip()
    if kat.casefold() in ('zemin', 'zemin_kat'):
        return 'zemin_kat'
    eslesme = re.fullmatch(r'(?:kat_)?(-?\d+)(?:\.?\s*kat)?', kat, re.IGNORECASE)
    if eslesme:
        numara = int(eslesme[1])
        return 'zemin_kat' if numara == 0 else f'kat_{numara}'
    raise ValueError('Kat bilgisi tanınmadı. Tek kat için --kat kullanın.')


def _sayisal_alanlar(degerler):
    sonuc = {}
    for deger in degerler:
        anahtar, ayirac, sayi = deger.partition('=')
        if not ayirac or not anahtar or anahtar in sonuc:
            raise ValueError(f'Ayar tekil ANAHTAR=DEĞER biçiminde olmalı: {deger}')
        sonuc[anahtar] = float(sayi)
    return sonuc


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('etiketler', type=Path, nargs='+')
    parser.add_argument('--kat', help='Tek girdi için açık kat kimliği')
    parser.add_argument('--snap-px', type=float, default=VARSAYILAN_SNAP_PX)
    parser.add_argument('--olcek', action='append', default=[], metavar='KAT=PX/M')
    parser.add_argument('--gecis-maliyeti', action='append', default=[], metavar='GRUP=METRE')
    parser.add_argument('--cikti', type=Path, help='Yeni dosya. Varsayılan çıktı terminale yazılır.')
    args = parser.parse_args()
    try:
        if args.kat and len(args.etiketler) != 1:
            raise ValueError('--kat yalnızca tek etiket dosyasıyla kullanılabilir.')
        olcekler = _sayisal_alanlar(args.olcek)
        maliyetler = _sayisal_alanlar(args.gecis_maliyeti)
        graflar, katlar = [], set()
        for yol in args.etiketler:
            belge = json.loads(yol.read_text(encoding='utf-8'))
            if 'image' in belge:
                from sunucu.uygulama.kat_planlari.goruntu_isleme import etiketleri_dogrula
                etiketleri_dogrula(belge)
            kat = args.kat or _kat_id(belge)
            if kat in katlar:
                raise ValueError(f'Aynı kat iki kez verildi: {kat}')
            katlar.add(kat)
            graflar.append(graf_uret(belge, kat, pixels_per_metre=olcekler.get(kat),
                                     snap_px=args.snap_px))
        if olcekler.keys() - katlar:
            raise ValueError('Ölçeği verilen kat için etiket dosyası sağlanmadı.')
        graflar.sort(key=lambda graf: graf['floor_id'])
        sonuc = dict(floor_graphs=graflar, floor_connections=kat_gecislerini_uret(graflar, maliyetler))
        metin = json.dumps(sonuc, ensure_ascii=False, indent=2, sort_keys=True, allow_nan=False) + '\n'
        if args.cikti:
            with args.cikti.open('x', encoding='utf-8') as dosya:
                dosya.write(metin)
        else:
            sys.stdout.write(metin)
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as hata:
        parser.exit(1, f'Graf üretilemedi: {hata}\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
