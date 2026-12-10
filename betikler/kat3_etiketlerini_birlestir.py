"""3. kat saha etiketlerini pilot modele birleştir.

Etiketleyicide kaydedilen kat_3 çıktısını (etiketler_kat_3.json) ve grafları
birleştir.py çıktısını (veriler/yerel/ek_bina_kat_3_saha.json) pilot modele
ekler: kat_3 kat kaydı (ölçek dâhil), oda/kapı/koridor düğümleri, kenarlar,
oda kataloğu ve rota hedefleri. Zemin, 1. ve 2. kat kayıtları değiştirilmez.

Aynı işlem iki kez çalıştırılabilir: zaten eklenmiş kayıtlar atlanır.
"""
import argparse
import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KAT = 'kat_3'

# :etiketlerde "Merdiven" (merdiven_h_m) etiketiyle eşleşen düğüm.
# :H kanadı merdiveni 2. kattakiyle aynı gruptadır (bkz. baglanti_esleme.json).
MERDIVEN_KAYNAK = 'kat_2:merdiven'
MERDIVEN_HEDEF = 'kat_3:stairs_oda_53'
MERDIVEN_AGIRLIK = 8


def _oku(yol):
    return json.loads(Path(yol).read_text(encoding='utf-8'))


def birlestir(pilot, saha, kat=KAT):
    yeni = copy.deepcopy(pilot)
    dugumler = [n for n in saha['nodes'] if n['floor_id'] == kat]
    dugum_idleri = {n['id'] for n in dugumler}
    kenarlar = [e for e in saha['edges']
                if e['source'] in dugum_idleri and e['target'] in dugum_idleri]
    odalar = [r for r in saha['rooms'] if r['floor_id'] == kat]
    hedefler = [t for t in saha['targets'] if t.get('node_id') in dugum_idleri]
    baslangiclar = [a for a in saha['anchors'] if a['node_id'] in dugum_idleri]
    katlar = [f for f in saha['floors'] if f['id'] == kat]
    if not katlar:
        raise ValueError(f'Saha dosyasında {kat} kat kaydı yok.')
    kat_kaydi = katlar[0]

    mevcut = {f['id']: f for f in yeni['floors']}
    if kat in mevcut:
        mevcut[kat].clear()
        mevcut[kat].update(copy.deepcopy(kat_kaydi))
    else:
        yeni['floors'].append(copy.deepcopy(kat_kaydi))

    def ekle(alan, kayitlar):
        yeni.setdefault(alan, [])
        if alan == 'edges':
            var = {(e['source'], e['target']) for e in yeni[alan]}
            yeni[alan].extend(copy.deepcopy(e) for e in kayitlar
                              if (e['source'], e['target']) not in var)
        else:
            var = {k['id'] for k in yeni[alan]}
            yeni[alan].extend(copy.deepcopy(k) for k in kayitlar if k['id'] not in var)

    ekle('nodes', dugumler)
    ekle('edges', kenarlar)
    ekle('rooms', odalar)
    ekle('targets', hedefler)
    ekle('anchors', baslangiclar)

    if MERDIVEN_HEDEF in dugum_idleri and MERDIVEN_KAYNAK in {n['id'] for n in yeni['nodes']}:
        baglanti = {'source': MERDIVEN_KAYNAK, 'target': MERDIVEN_HEDEF,
                    'kind': 'stairs'}
        if baglanti not in yeni['floor_connections']:
            yeni['floor_connections'].append(dict(baglanti))
        kenar = dict(baglanti, weight=MERDIVEN_AGIRLIK, status='pilot_candidate')
        if (kenar['source'], kenar['target']) not in {(e['source'], e['target']) for e in yeni['edges']}:
            yeni['edges'].append(kenar)

    yeni['schema_version'] = max(int(pilot.get('schema_version', 1)), 3)
    return yeni


def main():
    ayar = argparse.ArgumentParser(description=__doc__)
    ayar.add_argument('--pilot', type=Path, default=ROOT / 'veriler/pilot/ek_bina.json')
    ayar.add_argument('--saha', type=Path,
                      default=ROOT / 'veriler/yerel/ek_bina_kat_3_saha.json')
    ayar.add_argument('--cikti', type=Path, default=None,
                      help='Yazılacak dosya (varsayılan: --pilot ile aynı)')
    ayar.add_argument('--kat', default=KAT)
    secim = ayar.parse_args()

    pilot = _oku(secim.pilot)
    saha = _oku(secim.saha)
    sonuc = birlestir(pilot, saha, secim.kat)
    hedef = secim.cikti or secim.pilot
    hedef.write_text(json.dumps(sonuc, ensure_ascii=False, indent=1) + '\n',
                     encoding='utf-8')
    print(f'{hedef}: şema {sonuc["schema_version"]}, '
          f'{len(sonuc["nodes"])} düğüm, {len(sonuc["edges"])} kenar, '
          f'{len(sonuc["rooms"])} oda, {len(sonuc["targets"])} hedef')


if __name__ == '__main__':
    main()
