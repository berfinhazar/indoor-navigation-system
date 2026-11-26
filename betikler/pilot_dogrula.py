"""Pilot navigasyon grafının veri tutarlılığını denetle."""

import argparse
import json
from math import atan2, degrees, dist, isfinite
from pathlib import Path
import sys


KOK = Path(__file__).resolve().parents[1]
PILOT = KOK / 'veriler/pilot/ek_bina.json'
AGIRLIK_TOLERANSI_M = 0.1
YON_TOLERANSI_DEG = 25
GECIS_TURLERI = {'stairs', 'elevator'}


def _bilesen_sayisi(dugumler, komsular):
    kalan = set(dugumler)
    sayi = 0
    while kalan:
        sayi += 1
        yigin = [kalan.pop()]
        while yigin:
            yeni = komsular[yigin.pop()] & kalan
            kalan.difference_update(yeni)
            yigin.extend(yeni)
    return sayi


def pilot_dogrula(model):
    """Tutarsızlıkları döndür. Boş liste, veri kontrollerinin geçtiğini belirtir."""
    hatalar = []
    katlar = {kat['id']: kat for kat in model['floors']}
    dugumler = {dugum['id']: dugum for dugum in model['nodes']}
    kat_dugumleri = {kat_id: set() for kat_id in katlar}
    kat_komsulari = {dugum_id: set() for dugum_id in dugumler}
    bagli_dugumler = set()

    for dugum_id, dugum in dugumler.items():
        kat_id = dugum['floor_id']
        if kat_id not in katlar:
            hatalar.append(f'{dugum_id}: bilinmeyen kat {kat_id}.')
            continue
        kat_dugumleri[kat_id].add(dugum_id)

    for kenar in model['edges']:
        kaynak, hedef = kenar['source'], kenar['target']
        etiket = f'{kaynak} → {hedef}'
        eksik = [uc for uc in (kaynak, hedef) if uc not in dugumler]
        if eksik:
            hatalar.append(f'{etiket}: bilinmeyen düğüm {", ".join(eksik)}.')
            continue

        baslangic, bitis = dugumler[kaynak], dugumler[hedef]
        kat_id, hedef_kat = baslangic['floor_id'], bitis['floor_id']
        if kat_id not in katlar or hedef_kat not in katlar:
            continue
        ayni_kat = kat_id == hedef_kat
        gecis = kenar['kind'] in GECIS_TURLERI
        if gecis and ayni_kat:
            hatalar.append(f'{etiket}: merdiven/asansör iki farklı kat bağlamalı.')
            continue
        if not gecis and not ayni_kat:
            hatalar.append(f'{etiket}: koridor uçları aynı katta olmalı.')
            continue

        agirlik = kenar.get('weight')
        uzunluk_px = kenar.get('length_px')
        olcek = katlar[kat_id]['pixels_per_metre']
        sadece_piksel = (not gecis and agirlik is None
                         and type(uzunluk_px) in (int, float)
                         and isfinite(uzunluk_px) and uzunluk_px >= 0)
        if not sadece_piksel and (type(agirlik) not in (int, float)
                                  or not isfinite(agirlik) or agirlik < 0):
            hatalar.append(f'{etiket}: ağırlık sonlu ve negatif olmayan bir sayı olmalı.')
        if kaynak != hedef:
            bagli_dugumler.update((kaynak, hedef))
        if gecis:
            # Ayrı rasterların koordinatları kat geçiş mesafesi vermez.
            continue
        kat_komsulari[kaynak].add(hedef)
        kat_komsulari[hedef].add(kaynak)
        uzaklik_px = dist(baslangic['xy'], bitis['xy'])
        if uzunluk_px is not None and (
            type(uzunluk_px) not in (int, float)
            or not isfinite(uzunluk_px) or abs(uzunluk_px - uzaklik_px) > 1e-4
        ):
            hatalar.append(f'{etiket}: length_px düğüm geometrisiyle uyuşmuyor.')
        if olcek is None and sadece_piksel:
            continue
        if olcek is None or not isfinite(olcek) or olcek <= 0:
            hatalar.append(f'{kat_id}: pixels_per_metre sonlu ve pozitif olmalı.')
            continue
        beklenen = uzaklik_px / olcek
        if type(agirlik) in (int, float) and abs(agirlik - beklenen) > AGIRLIK_TOLERANSI_M + 1e-9:
            hatalar.append(f'{etiket}: ağırlık {agirlik} m, beklenen ağırlık {beklenen:.3f} m.')

    for kat_id, kimlikler in kat_dugumleri.items():
        if katlar[kat_id].get('mapping_status') == 'unmapped':
            if kimlikler:
                hatalar.append(f'{kat_id}: grafı hazırlanmamış katta düğüm bulunmamalı.')
            continue
        sayi = _bilesen_sayisi(kimlikler, kat_komsulari)
        if sayi != 1:
            hatalar.append(f'{kat_id}: {sayi} bağlı bileşen bulundu, beklenen 1.')
    for dugum_id in sorted(dugumler.keys() - bagli_dugumler):
        hatalar.append(f'{dugum_id}: yetim düğüm.')

    for alan in ('anchors', 'targets', 'routes'):
        for sira, kayit in enumerate(model.get(alan, []), start=1):
            etiket = f'{alan}/{kayit.get("id", sira)}'
            referanslar = kayit.get('path', []) if alan == 'routes' else []
            if alan != 'routes' or 'node_id' in kayit:
                referanslar = [kayit.get('node_id'), *referanslar]
            if alan == 'targets' and kayit.get('node_ids'):
                referanslar.extend(kayit['node_ids'])
            if not referanslar:
                hatalar.append(f'{etiket}: düğüm referansı eksik.')
            for dugum_id in referanslar:
                if dugum_id not in dugumler:
                    hatalar.append(f'{etiket}: bilinmeyen düğüm {dugum_id!r}.')
        varsayilan = {'anchors': 'default_anchor', 'targets': 'default_target'}.get(alan)
        if varsayilan in model and model[varsayilan] not in {
            kayit['id'] for kayit in model[alan]
        }:
            hatalar.append(f'{varsayilan}: bilinmeyen kayıt {model[varsayilan]!r}.')

    for anchor in model['anchors']:
        dugum_id = anchor.get('node_id')
        if dugum_id not in dugumler:
            continue
        if 'heading_valid' in anchor:
            if not anchor['heading_valid']:
                hatalar.append(f"{anchor['id']}: heading_deg koridor doğrultusuyla uyumsuz.")
            continue
        x, y = dugumler[dugum_id]['xy']
        yon = anchor['heading_deg'] + model.get('north_offset_deg', 0)
        farklar = []
        for komsu in kat_komsulari[dugum_id]:
            komsu_x, komsu_y = dugumler[komsu]['xy']
            if (komsu_x, komsu_y) == (x, y):
                continue
            kenar_yonu = degrees(atan2(komsu_x - x, y - komsu_y))
            farklar.append(abs((yon - kenar_yonu + 180) % 360 - 180))
        if not isfinite(yon) or not any(fark <= YON_TOLERANSI_DEG for fark in farklar):
            hatalar.append(
                f"{anchor['id']}: heading_deg aynı kattaki bir komşu yönüne "
                f"±{YON_TOLERANSI_DEG}° içinde uymalı."
            )

    return hatalar


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dosya', nargs='?', type=Path, default=PILOT)
    args = parser.parse_args()
    try:
        model = json.loads(args.dosya.read_text(encoding='utf-8'))
        hatalar = pilot_dogrula(model)
    except (OSError, KeyError, ValueError, TypeError, AttributeError) as hata:
        print(f'Pilot verisi okunamadı veya biçimi geçersiz: {hata}', file=sys.stderr)
        return 1
    if hatalar:
        print(*hatalar, sep='\n', file=sys.stderr)
        return 1
    print('Pilot grafı veri tutarlılığı kontrollerinden geçti.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
