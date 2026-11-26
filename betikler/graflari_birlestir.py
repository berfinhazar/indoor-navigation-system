"""Eski pilot ve aday kat graflarından ayrı bir hibrit model üret."""
import argparse
from collections import defaultdict
from copy import deepcopy
import json
from math import dist
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def birlestir(eski, uretilen, eslemeler):
    model = deepcopy(eski)
    model['schema_version'] = 3
    dugumler = {n['id']: n for n in model['nodes']}
    katlar = {kat['id']: kat for kat in model['floors']}
    eski_katlar = {n['floor_id'] for n in dugumler.values()}
    gruplar = defaultdict(list)
    rapor = {'errors': [], 'warnings': [], 'info': []}
    for id, grup in sorted(eslemeler.items()):
        n = dugumler.get(id)
        if n is None or n.get('kind') not in ('stairs', 'elevator'):
            rapor['errors'].append(dict(id=id, code='gecersiz_esleme'))
            continue
        gruplar[grup].append((n['floor_id'], n['kind'], id))
    for graf in sorted(uretilen, key=lambda g: g['floor_id']):
        kat = graf['floor_id']
        if kat not in katlar or kat in eski_katlar:
            raise ValueError(f'Üretilen kat modelde tanımlı ve eski grafta boş olmalı: {kat}')
        eski_katlar.add(kat)
        katlar[kat].update(mapping_status='candidate', pixels_per_metre=graf['pixels_per_metre'],
                           scale_verified=graf.get('scale_verified', False))
        for alan in ('nodes', 'rooms', 'targets', 'anchors'):
            kayitlar = {k['id']: k for k in model[alan]}
            kayitlar.update((k['id'], deepcopy(k)) for k in graf[alan])
            model[alan] = list(kayitlar.values())
        for e in graf['edges']:
            model['edges'].append(dict(e, kind='corridor') if e['kind'] in ('door', 'approach') else dict(e))
        for gecis in graf['transitions']:
            if grup := gecis.get('baglanti_grubu'):
                gruplar[grup].append((kat, gecis['kind'], gecis['node_id']))
        for seviye in rapor:
            rapor[seviye].extend(graf['report'].get(seviye, []))

    dugumler = {n['id']: n for n in model['nodes']}
    var_olan = {frozenset((e['source'], e['target'])) for e in model['edges']}
    for e in model['edges']:
        a, b = (dugumler[e[key]] for key in ('source', 'target'))
        e.setdefault('length_px', dist(a['xy'], b['xy']) if a['floor_id'] == b['floor_id'] else None)
    sira = {kat['id']: i for i, kat in enumerate(model['floors'])}
    for grup, kayitlar in sorted(gruplar.items()):
        turler = {k[1] for k in kayitlar}
        if len(turler) != 1 or len({k[0] for k in kayitlar}) != len(kayitlar):
            rapor['errors'].append(dict(id=grup, code='grup_turu_veya_kati_uyusmuyor'))
            continue
        if len(kayitlar) < 2:
            rapor['errors'].append(dict(id=grup, code='gecis_eslesmedi'))
            continue
        kayitlar.sort(key=lambda k: sira[k[0]])
        for a, b in zip(kayitlar, kayitlar[1:]):
            kaynak, hedef = a[2], b[2]
            anahtar = frozenset((kaynak, hedef))
            if anahtar in var_olan:
                continue
            if sira[b[0]] - sira[a[0]] != 1 or (kaynak in eslemeler and hedef in eslemeler):
                rapor['warnings'].append(dict(id=grup, code='gecis_eklenmedi', floors=[a[0], b[0]]))
                continue
            bag = dict(source=kaynak, target=hedef, kind=a[1], baglanti_grubu=grup,
                       estimated=True, physical_match_verified=False)
            model['floor_connections'].append(bag)
            model['edges'].append(dict(bag, weight=8, length_px=None, status='pilot_candidate'))
            var_olan.add(anahtar)
    model['merge_report'] = rapor
    return model


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('graf', nargs='?', type=Path, help='graf_uret.py çıktısı')
    p.add_argument('--sentetik', action='store_true', help='Modeli test fikstürü olarak işaretle')
    p.add_argument('--cikti', type=Path, default=ROOT/'veriler/pilot/ek_bina_otomatik.json')
    a = p.parse_args()
    def oku(yol):
        return json.loads(yol.read_text(encoding='utf-8'))
    model = birlestir(oku(ROOT/'veriler/pilot/ek_bina.json'),
                      oku(a.graf)['floor_graphs'] if a.graf else [],
                      oku(ROOT/'veriler/pilot/baglanti_esleme.json')['eslemeler'])
    if a.sentetik:
        model['synthetic_fixture'] = True
    with a.cikti.open('x', encoding='utf-8') as dosya:
        json.dump(model, dosya, ensure_ascii=False, indent=2)
        dosya.write('\n')


if __name__ == '__main__':
    main()
