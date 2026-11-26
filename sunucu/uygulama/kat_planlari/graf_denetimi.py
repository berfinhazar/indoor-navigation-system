"""Aday kat grafını etiket geometrileriyle karşılaştırır ve görselleştirir."""
from collections import Counter, defaultdict
from math import dist
import re

from PIL import Image, ImageDraw, ImageFont

from .graf_uretimi import _aralik_noktalari, _izdusum, _nokta, _poligon_durumu

_ODA = {'routable': ('#168142', (22, 129, 66, 76)),
        'blocked': ('#b91c1c', (185, 28, 28, 82))}
_TURLER = {'junction': ('#2563eb', 'Kavşak'), 'door': ('#f59e0b', 'Kapı'),
           'stairs': ('#9333ea', 'Merdiven'), 'elevator': ('#0f766e', 'Asansör'),
           'anchor': ('#db2777', 'QR')}
_KORIDOR = '#1d4ed8'
_ADACIK = '#d97706'


def _merkez(poligon):
    return list(_nokta(sum(eksen) / len(poligon) for eksen in zip(*poligon)))


def _rotali_hedefler(graf):
    bilesenler = graf['report']['components']
    ana = set(bilesenler[0]) if bilesenler else set()
    return {oda['id'] for oda in graf['targets'] if ana.intersection(oda['node_ids'])}


def _cizgi_etiketi(cizgiler, p, yedek):
    adaylar = [(dist(p, _izdusum(p, a, b)), c['id']) for c in cizgiler
               for a, b in zip(c['polyline'], c['polyline'][1:])]
    return min(adaylar)[1] if adaylar else yedek


def denetle(etiket, graf, grup_hatalari, *, kaynak, sha256, en_kisa=5, en_uzun=500):
    kat = graf['floor_id']
    bolgeler = {b['id']: b for b in etiket['regions']}
    odalar = {id: b for id, b in bolgeler.items() if b['type'] == 'room_candidate'}
    kapilar = {d['id']: d for d in [*etiket.get('doors', []), *etiket.get('unpaired_doors', [])]}
    anchorlar = {a['id']: a for a in etiket.get('anchors', [])}
    dugumler = {n['id']: n for n in graf['nodes']}
    hedefler = {o['id']: o for o in graf['targets']}
    rotali = _rotali_hedefler(graf)
    b_raporu = graf['report']
    b_hatalari = {e['id']: e['message'] for e in b_raporu['errors']}
    oda_kapilari = defaultdict(list)
    for id, kapi in kapilar.items():
        for alan in kapi.get('regions', []):
            if alan in odalar:
                oda_kapilari[alan].append(id)

    hatalar, uyarilar, bilgiler = [], [], []

    def ekle(liste, kod, id, xy, metin):
        liste.append(dict(code=kod, id=id, xy=list(xy) if xy is not None else None, message=metin))

    for e in b_raporu['errors']:
        id = e['id']
        xy = (kapilar.get(id) or anchorlar.get(id) or {}).get('xy')
        if id in bolgeler:
            xy = _merkez(bolgeler[id]['polygon'])
        ekle(hatalar, e['code'], id, xy, e['message'])

    for alan, liste in [('warnings', uyarilar), ('info', bilgiler)]:
        for e in b_raporu.get(alan, []):
            ekle(liste, e['code'], e['id'], _merkez(bolgeler[e['id']]['polygon']), e['message'])

    numaralar = defaultdict(list)
    for id, oda in sorted(odalar.items()):
        xy = _merkez(oda['polygon'])
        if not oda_kapilari[id]:
            ekle(hatalar, 'kapisiz_oda', id, xy, 'Odayla eşleştirilmiş kapı etiketi yok.')
        elif f'etiket:{kat}:{id}' not in hedefler:
            neden = '; '.join(f'{kapi}: {b_hatalari.get(kapi, "Rota bağlantısı yok.")}'
                              for kapi in sorted(oda_kapilari[id]))
            ekle(hatalar, 'oda_kapi_baglantisi_yok', id, xy, f'Kapılar ağa bağlanamadı. {neden}')
        elif f'etiket:{kat}:{id}' not in rotali:
            ekle(hatalar, 'oda_adacik', id, xy, 'Odanın kapıları ana bileşene bağlı değil.')
        numara = oda.get('number', '').strip()
        if numara:
            numaralar[re.sub(r'[^\w]', '', numara.casefold())].append(id)
        else:
            ekle(uyarilar, 'numarasiz_oda', id, xy, 'Oda numarası eksik.')

    for ids in numaralar.values():
        if len(ids) > 1:
            for id in ids:
                digerleri = ', '.join(ote for ote in ids if ote != id)
                ekle(uyarilar, 'yinelenen_numara', id, _merkez(odalar[id]['polygon']),
                     f'Oda numarası şu etiketlerde de kullanılmış: {digerleri}.')

    for e in grup_hatalari:
        for id, alan in bolgeler.items():
            if alan.get('baglanti_grubu') == e['id']:
                ekle(hatalar, e['code'], id, _merkez(alan['polygon']), f"{e['id']}: {e['message']}")
    for id, anchor in sorted(anchorlar.items()):
        if f'{kat}:anchor_{id}' not in dugumler:
            ekle(hatalar, 'qr_grafta_yok', id, anchor['xy'], 'Etiketli QR noktası grafın içinde yok.')

    dereceler = Counter()
    for e in graf['edges']:
        a, b = dugumler[e['source']], dugumler[e['target']]
        if e['kind'] == 'corridor':
            dereceler.update((tuple(a['xy']), tuple(b['xy'])))
            engeller = [id for id, oda in odalar.items() if _oda_kesiyor(a['xy'], b['xy'], oda['polygon'])]
            for id in sorted(engeller):
                ekle(hatalar, 'duvar_kesen_baglanti', id, a['xy'],
                     f"Koridor kenarı oda poligonu içine giriyor ({a['id']} → {b['id']}).")
        uzunluk = e['length_px']
        if uzunluk < en_kisa or uzunluk > en_uzun:
            id = a.get('label_id') or b.get('label_id')
            if id is None:
                id = _cizgi_etiketi(etiket['corridor_lines'], _merkez([a['xy'], b['xy']]), a['id'])
            ekle(uyarilar, 'kenar_uzunlugu', id, a['xy'],
                 f'Kenar {uzunluk:g} px. İnceleme aralığı {en_kisa:g}–{en_uzun:g} px.')

    snapler = {(k['line_id'], k['point_index']): k['after'] for k in b_raporu['snaps']}
    for cizgi in sorted(etiket['corridor_lines'], key=lambda c: c['id']):
        noktalar = cizgi['polyline']
        for i in sorted({0, len(noktalar) - 1}):
            nokta = _nokta(snapler.get((cizgi['id'], i), noktalar[i]))
            if dereceler[nokta] < 2:
                ekle(uyarilar, 'acik_cizgi_ucu', cizgi['id'], noktalar[i],
                     'Koridor çizgisinin ucu açıkta veya koridor çıkmazı.')
    for bilesen in b_raporu['components'][1:]:
        dugum = next((dugumler[id] for id in bilesen if dugumler[id]['kind'] == 'junction'),
                     dugumler[bilesen[0]])
        id = _cizgi_etiketi(etiket['corridor_lines'], dugum['xy'], dugum['id'])
        ekle(uyarilar, 'adacik', id, dugum['xy'],
             f'Ana bileşene bağlı değil ({len(bilesen)} düğüm).')

    toplam = len(odalar)
    return dict(kat=kat, kaynak=kaynak, sha256=sha256,
                hatalar=sorted(hatalar, key=lambda x: (x['code'], x['id'])),
                uyarilar=sorted(uyarilar, key=lambda x: (x['code'], x['id'])),
                bilgiler=sorted(bilgiler, key=lambda x: (x['code'], x['id'])),
                toplam_oda=toplam, rotalanabilir_oda=len(rotali),
                rotalanabilir_yuzde=round(100 * len(rotali) / toplam, 2) if toplam else 0)


def _oda_kesiyor(a, b, polygon):
    return any(_poligon_durumu(p, polygon) == 1
               for p in _aralik_noktalari(a, b, [polygon]))


def markdown(rapor):
    metin = [f"# {rapor['kat']} graf doğrulama raporu", '',
             f"Etiket dosyası: {rapor['kaynak']}",
             f"SHA-256: {rapor['sha256']}"]
    for baslik, alan in [('Hatalar', 'hatalar'), ('Uyarılar', 'uyarilar'), ('Bilgi', 'bilgiler')]:
        metin.extend(['', f'## {baslik}', ''])
        if not rapor[alan]:
            metin.append('Bulunmadı.')
        for kayit in rapor[alan]:
            xy = '(' + ', '.join(f'{p:g}' for p in kayit['xy']) + ') px' if kayit['xy'] else 'kat geneli'
            metin.append(f"- {kayit['id']} · {xy} · {kayit['message']}")
    metin.extend(['', '## Rotalanabilir oda', '',
                  f"**{rapor['rotalanabilir_oda']} / {rapor['toplam_oda']} (%{rapor['rotalanabilir_yuzde']:g})**"])
    return '\n'.join(metin) + '\n'


def _font(punto):
    for yol in ('/System/Library/Fonts/Supplemental/Arial.ttf',
                '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'DejaVuSans.ttf'):
        try:
            return ImageFont.truetype(yol, punto)
        except OSError:
            pass
    return ImageFont.load_default()


def onizleme(gorsel, etiket, graf, rapor, dosya):
    zemin = gorsel.convert('RGBA')
    kaplama = Image.new('RGBA', zemin.size)
    boya = ImageDraw.Draw(kaplama)
    birim = max(1, zemin.width // 500)
    font = _font(max(14, zemin.width // 115))
    pozitif = _rotali_hedefler(graf)
    kat = graf['floor_id']
    odalar = sorted((oda for oda in etiket['regions'] if oda['type'] == 'room_candidate'),
                   key=lambda oda: oda['id'])
    for oda in odalar:
        durum = 'routable' if f"etiket:{kat}:{oda['id']}" in pozitif else 'blocked'
        renk, dolgu = _ODA[durum]
        boya.polygon([tuple(p) for p in oda['polygon']], fill=dolgu,
                     outline=renk, width=max(1, birim // 2))

    dugumler = {n['id']: n for n in graf['nodes']}
    adaciklar = {id for b in graf['report']['components'][1:] for id in b}
    for e in graf['edges']:
        a, b = dugumler[e['source']], dugumler[e['target']]
        renk = _ADACIK if a['id'] in adaciklar else _KORIDOR
        boya.line([tuple(a['xy']), tuple(b['xy'])], fill=renk, width=birim)
    for id, dugum in dugumler.items():
        x, y = dugum['xy']
        r = max(3, birim * 1.3)
        renk = _TURLER.get(dugum['kind'], (_KORIDOR, ''))[0]
        boya.ellipse((x - r, y - r, x + r, y + r), fill=renk,
                     outline=_ADACIK if id in adaciklar else 'white', width=max(1, birim // 3))

    dolu = []
    for oda in odalar:
        numara = oda.get('number', '').strip() or oda['id']
        x, y = _merkez(oda['polygon'])
        kutu = boya.textbbox((0, 0), numara, font=font)
        w, h = kutu[2] - kutu[0] + 2 * birim, kutu[3] - kutu[1] + 2 * birim
        x = max(0, min(zemin.width - w, x - w / 2))
        y = max(0, min(zemin.height - h, y - h / 2))
        ilk_y = y
        for _ in range(12):
            if not any(x < a + u and x + w > a and y < b + v and y + h > b
                       for a, b, u, v in dolu):
                break
            y = y + h + 2 if y + 2 * h + 2 <= zemin.height else max(0, ilk_y - h)
        dolu.append((x, y, w, h))
        boya.rectangle((x, y, x + w, y + h), fill='white')
        boya.text((x + birim, y + birim - kutu[1]), numara, fill='#162032', font=font)

    baslik_boyu = max(140, zemin.width // 15)
    sonuc = Image.new('RGB', (zemin.width, zemin.height + baslik_boyu), '#172439')
    sonuc.paste(Image.alpha_composite(zemin, kaplama).convert('RGB'), (0, baslik_boyu))
    ust = ImageDraw.Draw(sonuc)
    punt = max(16, zemin.width // 85)
    neden = next((h['message'] for h in rapor['hatalar'] if h['id'] == kat), 'Koridor grafı boş.')
    baslik = 'Graf üretilemedi: ' + neden if not graf['edges'] else f'{kat} · Aday graf önizlemesi'
    ust.text((birim * 3, birim * 2), baslik, font=_font(punt), fill='white')
    anahtar = [(_KORIDOR, 'Koridor'), *_TURLER.values(), (_ADACIK, 'Adacık'),
               (_ODA['routable'][0], 'Rotalanabilir'), (_ODA['blocked'][0], 'Rota yok')]
    x, y = birim * 3, punt + birim * 4
    for renk, ad in anahtar:
        genislik = ust.textlength(ad, font=font) + birim * 7
        if x + genislik > zemin.width and x > birim * 3:
            x, y = birim * 3, y + max(20, punt)
        ust.ellipse((x, y + 3, x + birim * 2, y + 3 + birim * 2), fill=renk)
        ust.text((x + birim * 3, y), ad, font=font, fill='white')
        x += genislik
    sonuc.save(dosya, format='PNG')
