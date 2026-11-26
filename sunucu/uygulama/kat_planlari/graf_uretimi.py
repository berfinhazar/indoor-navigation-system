"""Manuel kat etiketlerinden aday navigasyon grafı üretir."""

from collections import defaultdict
from copy import deepcopy
from hashlib import sha256
from math import atan2, degrees, dist, isfinite
import re

from betikler.kisi_etiketlerini_ayir import kisileri_ayir

VARSAYILAN_SNAP_PX = 15
_EPS = 1e-8
_GECIS_TURLERI = {'stairs', 'elevator'}


def _nokta(xy):
    return tuple(round(float(v), 6) + 0.0 for v in xy)


def _fark(a, b):
    return a[0] - b[0], a[1] - b[1]


def _capraz(a, b):
    return a[0] * b[1] - a[1] * b[0]


def _ara(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def _oran(p, a, b):
    dx, dy = _fark(b, a)
    x, y = _fark(p, a)
    kare = dx * dx + dy * dy
    return (x * dx + y * dy) / kare if kare else 0.0


def _izdusum(p, a, b):
    return _ara(a, b, max(0.0, min(1.0, _oran(p, a, b))))


def _kesimler(a, b, c, d):
    """AB üzerinde CD ile kesişen parametreler. Çakışmada aralık uçları."""
    u, v, w = _fark(b, a), _fark(d, c), _fark(c, a)
    payda = _capraz(u, v)
    if abs(payda) > _EPS:
        t, s = _capraz(w, v) / payda, _capraz(w, u) / payda
        return [max(0.0, min(1.0, t))] if -_EPS <= t <= 1 + _EPS and -_EPS <= s <= 1 + _EPS else []
    if abs(_capraz(w, u)) > _EPS:
        return []
    ilk, son = sorted((_oran(c, a, b), _oran(d, a, b)))
    ilk, son = max(0.0, ilk), min(1.0, son)
    return [ilk, son] if ilk <= son else []


def _cevre(polygon):
    return zip(polygon, polygon[1:] + polygon[:1])


def _poligon_durumu(p, polygon):
    """Sınırda 0, içeride 1, dışarıda -1."""
    x, y = p
    ic = False
    for a, b in _cevre(polygon):
        if dist(p, _izdusum(p, a, b)) <= 1e-6:
            return 0
        if (a[1] > y) != (b[1] > y):
            if x < a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
                ic = not ic
    return 1 if ic else -1


def _aralik_noktalari(a, b, poligonlar):
    kesimler = {0.0, 1.0}
    for polygon in poligonlar:
        for c, d in _cevre(polygon):
            kesimler.update(_kesimler(a, b, c, d))
    sirali = sorted(kesimler)
    yield a
    yield b
    for ilk, son in zip(sirali, sirali[1:]):
        yield _ara(a, b, (ilk + son) / 2)


def _guvenli_bag(a, b, yurunebilir, engeller):
    if yurunebilir and any(
        not any(_poligon_durumu(p, bolge) >= 0 for bolge in yurunebilir)
        for p in _aralik_noktalari(a, b, yurunebilir)
    ):
        return False
    return not _odayi_kesiyor(a, b, engeller)


def _odayi_kesiyor(a, b, engeller):
    return any(
        _poligon_durumu(p, bolge) == 1
        for bolge in engeller
        for p in _aralik_noktalari(a, b, [bolge])
    )


def _cizgileri_parcala(cizgiler, snap_px):
    cizgiler = {c['id']: [_nokta(p) for p in c['polyline']] for c in sorted(cizgiler, key=lambda c: c['id'])}
    uclar = [(kimlik, i) for kimlik, p in cizgiler.items() for i in (0, len(p) - 1) if len(p) >= 2]
    baslangic = {uc: cizgiler[uc[0]][uc[1]] for uc in uclar}
    gruplar = {uc: uc for uc in uclar}

    def kok(uc):
        while gruplar[uc] != uc:
            uc = gruplar[uc]
        return uc

    for i, a in enumerate(uclar):
        for b in uclar[i + 1:]:
            if a[0] != b[0] and dist(baslangic[a], baslangic[b]) <= snap_px:
                k1, k2 = sorted((kok(a), kok(b)))
                gruplar[k2] = k1
    kararlar = []
    for uc in uclar:
        yeni = baslangic[kok(uc)]
        if yeni != baslangic[uc]:
            kararlar.append(dict(line_id=uc[0], point_index=uc[1], kind='endpoint',
                                 before=baslangic[uc], after=yeni))
            cizgiler[uc[0]][uc[1]] = yeni

    def parcalar():
        return [(id, i, a, b) for id, p in cizgiler.items()
                for i, (a, b) in enumerate(zip(p, p[1:])) if a != b]

    # Geçici uçları kapalı bir anlık görüntüye göre taşı. Kümeyi birlikte taşı.
    mevcut = parcalar()
    uyeler = defaultdict(list)
    for uc in uclar:
        uyeler[kok(uc)].append(uc)
    t_baglari = []
    for ana, kup in uyeler.items():
        p = cizgiler[ana[0]][ana[1]]
        kendi = {uc[0] for uc in kup}
        adaylar = []
        for id, i, a, b in mevcut:
            if id in kendi or not _EPS < _oran(p, a, b) < 1 - _EPS:
                continue
            q = _nokta(_izdusum(p, a, b))
            uzaklik = dist(p, q)
            if uzaklik <= snap_px:
                adaylar.append((uzaklik, id, i, q))
        if not adaylar:
            continue
        uzaklik, hedef, sira, yeni = min(adaylar)
        # Tam kesişim zaten geometrik parçalamada eklenecek.
        if uzaklik <= _EPS:
            continue
        t_baglari.append((hedef, sira, yeni))
        for id, i in kup:
            kararlar.append(dict(line_id=id, point_index=i, kind='t_snap',
                                 target_line_id=hedef, before=p, after=yeni))
            cizgiler[id][i] = yeni

    # T hedefinin ucu da hareket ettiyse aynı temas noktası hedef çizgide korunur.
    ekler = defaultdict(list)
    for id, i, yeni in t_baglari:
        ekler[id, i].append(yeni)
    kenarlar = []
    for id, i, a, b in parcalar():
        noktalar = [a, *sorted(set(ekler[id, i]), key=lambda p: (_oran(p, a, b), p)), b]
        kenarlar.extend((u, v) for u, v in zip(noktalar, noktalar[1:]) if u != v)
    bolumler = [{a, b} for a, b in kenarlar]
    for i, (a, b) in enumerate(kenarlar):
        for j in range(i + 1, len(kenarlar)):
            c, d = kenarlar[j]
            for t in _kesimler(a, b, c, d):
                p = _nokta(_ara(a, b, t))
                bolumler[i].add(p)
                bolumler[j].add(p)
    sonuc = set()
    for (a, b), noktalar in zip(kenarlar, bolumler):
        sirali = sorted(noktalar, key=lambda p: (_oran(p, a, b), p))
        sonuc.update(tuple(sorted((u, v))) for u, v in zip(sirali, sirali[1:]) if u != v)
    return sorted(sonuc), kararlar


def _en_yakin(kenarlar, noktalar, yurunebilir, engeller, tercih=()):
    adaylar = []
    for i, (a, b) in enumerate(kenarlar):
        for p in noktalar(a, b):
            q = _nokta(_izdusum(p, a, b))
            yakin = not tercih or any(_poligon_durumu(q, alan) >= 0 for alan in tercih)
            adaylar.append((not yakin, dist(p, q), p, q, i))
    for _, _, p, q, i in sorted(adaylar):
        if _guvenli_bag(p, q, yurunebilir, engeller):
            return p, q, i
    return None


def _poligon_yaklasimlari(polygon, a, b):
    yield from polygon
    for c, d in _cevre(polygon):
        yield _nokta(_izdusum(a, c, d))
        yield _nokta(_izdusum(b, c, d))
        for t in _kesimler(a, b, c, d):
            yield _nokta(_ara(a, b, t))


def _bilesenler(dugumler, kenarlar):
    komsular = {id: set() for id in dugumler}
    for kenar in kenarlar:
        a, b = kenar['source'], kenar['target']
        komsular[a].add(b)
        komsular[b].add(a)
    kalan = set(komsular)
    sonuc = []
    while kalan:
        baslangic = min(kalan)
        kalan.remove(baslangic)
        kuyruk, bilesen = [baslangic], [baslangic]
        while kuyruk:
            for yeni in sorted(komsular[kuyruk.pop()] & kalan):
                kalan.remove(yeni)
                kuyruk.append(yeni)
                bilesen.append(yeni)
        sonuc.append(sorted(bilesen))
    return sorted(sonuc, key=lambda ids: (-len(ids), ids))


def graf_uret(etiket, kat_id, *, pixels_per_metre=None, snap_px=VARSAYILAN_SNAP_PX):
    if not isfinite(snap_px) or snap_px < 0:
        raise ValueError('snap_px sonlu ve negatif olmayan bir sayı olmalı.')
    if pixels_per_metre is not None and (not isfinite(pixels_per_metre) or pixels_per_metre <= 0):
        raise ValueError('Kat ölçeği pozitif bir sayı veya null olmalı.')
    etiket = deepcopy(etiket)
    kisileri_ayir(etiket, kat_id)
    bolgeler = {b['id']: b for b in sorted(etiket['regions'], key=lambda b: b['id'])}
    poligonlar = {id: [_nokta(p) for p in b['polygon']] for id, b in bolgeler.items()}
    oda_bolgeleri = {id: b for id, b in bolgeler.items() if b['type'] == 'room_candidate'}
    yurunebilir = {id: poligonlar[id] for id, b in bolgeler.items() if b['type'] == 'corridor_candidate'}
    koridor, kararlar = _cizgileri_parcala(etiket['corridor_lines'], snap_px)
    bolumler = [{a, b} for a, b in koridor]
    dugumler, kenarlar = {}, []
    baglar, anchors, gecisler, hatalar = [], [], [], []
    uyarilar, bilgiler = [], []
    oda_kapilari = defaultdict(list)
    oda_numaralari = defaultdict(list)

    def hata(id, kod, metin):
        hatalar.append(dict(id=id, code=kod, message=metin))

    if not koridor:
        hata(kat_id, 'koridor_cizgisi_yok', 'Kullanılabilir koridor orta çizgisi bulunamadı.')

    def dugum(id, tur, nokta):
        dugumler[id] = dict(id=id, floor_id=kat_id, kind=tur, xy=list(nokta))

    def kenar(a, b, tur='corridor'):
        uzunluk = round(dist(dugumler[a]['xy'], dugumler[b]['xy']), 6)
        kenarlar.append(dict(source=a, target=b, kind=tur, length_px=uzunluk,
                             weight=uzunluk / pixels_per_metre if pixels_per_metre is not None else None,
                             status='pilot_candidate'))

    def bagla(id, tur, aday, bag_turu, etiket_id):
        p, q, i = aday
        dugum(id, tur, p)
        dugumler[id]['label_id'] = etiket_id
        bolumler[i].add(q)
        baglar.append((id, q, bag_turu))

    for id, oda in oda_bolgeleri.items():
        numara = oda.get('number', '').strip()
        if numara:
            oda_numaralari[re.sub(r'[^\w]', '', numara.casefold())].append(id)

    kapilar = [*etiket.get('doors', []), *etiket.get('unpaired_doors', [])]
    for kapi in sorted(kapilar, key=lambda k: k['id']):
        id = kapi['id']
        alanlar = kapi.get('regions', [])
        oda_id = next((al for al in alanlar if al in oda_bolgeleri), None)
        diger_alan = next((al for al in alanlar if al in bolgeler
                           and bolgeler[al]['type'] in {*_GECIS_TURLERI, 'open_area'}), None)
        if oda_id is None and diger_alan is None:
            hata(id, 'kapi_alan_eslesmesi_yok', 'Kapının ait olduğu oda veya alan belirtilmedi.')
        tercih = [yurunebilir[al] for al in alanlar if al in yurunebilir]
        engeller = [poligonlar[al] for al in oda_bolgeleri if al != oda_id]
        izinli = list(yurunebilir.values())
        if izinli and diger_alan is not None:
            izinli.append(poligonlar[diger_alan])
        p = _nokta(kapi['xy'])
        aday = _en_yakin(koridor, lambda a, b: (p,), izinli, engeller, tercih)
        if aday is None:
            hata(id, 'kapi_baglanamadi', 'Yürünebilir ve oda engeli içermeyen koridor bağlantısı bulunamadı.')
            if any(_odayi_kesiyor(p, _izdusum(p, a, b), engeller) for a, b in koridor):
                hata(id, 'duvar_kesen_baglanti', 'Reddedilen kapı yaklaşımı başka bir oda poligonunu kesiyor.')
            continue
        numara = oda_bolgeleri[oda_id].get('number', '').strip() if oda_id else ''
        anahtar = re.sub(r'[^\w]+', '_', numara.casefold()).strip('_')
        if len(oda_numaralari.get(re.sub(r'[^\w]', '', numara.casefold()), [])) != 1:
            anahtar = oda_id or ''
        kapi_id = f'{kat_id}:door_{anahtar}_{id}' if anahtar else f'{kat_id}:door_{id}'
        bagla(kapi_id, 'door', aday, 'door', id)
        if oda_id:
            oda_kapilari[oda_id].append(kapi_id)

    engeller = [poligonlar[id] for id in oda_bolgeleri]
    for id, alan in bolgeler.items():
        tur = alan['type']
        if tur not in _GECIS_TURLERI:
            continue
        grup = alan.get('baglanti_grubu')
        yerel = alan.get('yalniz_bu_katta', False)
        if yerel:
            bilgiler.append(dict(id=id, code='yalniz_bu_katta', message='Kat bağlantısı kapalı.'))
            grup = None
        elif not grup:
            uyarilar.append(dict(id=id, code='baglanti_grubu_eksik',
                                  message='Bağlantı grubu boş. Kat geçişi kapalı.'))
        polygon = poligonlar[id]
        izinli = [*yurunebilir.values(), polygon] if yurunebilir else []
        aday = _en_yakin(koridor, lambda a, b: _poligon_yaklasimlari(polygon, a, b), izinli, engeller)
        if aday is None:
            hata(id, 'gecis_baglanamadi', 'Merdiven/asansör için güvenli koridor bağlantısı bulunamadı.')
            continue
        dugum_id = f'{kat_id}:{tur}_{id}'
        bagla(dugum_id, tur, aday, 'approach', id)
        gecisler.append(dict(node_id=dugum_id, kind=tur, baglanti_grubu=grup))

    for anchor in sorted(etiket.get('anchors', []), key=lambda a: a['id']):
        id = anchor['id']
        p = _nokta(anchor['xy'])
        aday = _en_yakin(koridor, lambda a, b: (p,), list(yurunebilir.values()), engeller)
        if aday is None:
            hata(id, 'qr_baglanamadi', 'QR noktası koridor ağına bağlanamadı.')
            continue
        yon = anchor['heading_deg']
        yonler = []
        for a, b in koridor:
            if dist(aday[1], _izdusum(aday[1], a, b)) <= 1e-6:
                dx, dy = _fark(b, a)
                yonler.append(degrees(atan2(dx, -dy)))
        gecerli = 0 <= yon < 360 and any(
            abs((yon - kenar_yonu + 90) % 180 - 90) <= 25 for kenar_yonu in yonler
        )
        if not gecerli:
            hata(id, 'qr_yonu_uyumsuz', 'QR bakış yönü koridor doğrultusuna ±25° içinde uymuyor.')
        anchor_id = f'{kat_id}:anchor_{id}'
        bagla(anchor_id, 'anchor', aday, 'approach', id)
        anchors.append(dict(id=anchor_id, node_id=anchor_id, name=f'QR {id}',
                            heading_deg=yon, heading_valid=gecerli))

    def koridor_dugumu(p):
        anahtar = sha256(f'{p[0]:.6f},{p[1]:.6f}'.encode('ascii')).hexdigest()[:16]
        return f'{kat_id}:junction_{anahtar}'

    for (a, b), noktalar in zip(koridor, bolumler):
        sirali = sorted(noktalar, key=lambda p: (_oran(p, a, b), p))
        for p in sirali:
            dugum(koridor_dugumu(p), 'junction', p)
        for u, v in zip(sirali, sirali[1:]):
            kenar(koridor_dugumu(u), koridor_dugumu(v))
    for id, q, tur in baglar:
        kenar(id, koridor_dugumu(q), tur)

    odalar, hedefler = [], []
    for id, oda in oda_bolgeleri.items():
        numara = oda.get('number', '').strip()
        kapilar = oda_kapilari[id]
        oda_id = f'etiket:{kat_id}:{id}'
        ad = ' · '.join(filter(None, (numara, oda.get('name', '').strip()))) or id
        polygon = poligonlar[id]
        merkez = _nokta(sum(eksen) / len(polygon) for eksen in zip(*polygon))
        if _poligon_durumu(merkez, polygon) < 0:
            merkez = polygon[0]
        oda_kaydi = dict(id=oda_id, room_number=numara, name=ad, floor_id=kat_id,
                         xy=list(merkez), routable=bool(kapilar), node_ids=kapilar)
        odalar.append(oda_kaydi)
        if kapilar:
            hedefler.append(dict(oda_kaydi, node_id=kapilar[0]))
    return dict(floor_id=kat_id, pixels_per_metre=pixels_per_metre,
                scale_verified=False,
                nodes=sorted(dugumler.values(), key=lambda n: n['id']),
                edges=sorted(kenarlar, key=lambda e: (e['source'], e['target'])),
                rooms=odalar, targets=hedefler, anchors=anchors, transitions=gecisler,
                report=dict(snap_px=snap_px, snaps=kararlar, errors=hatalar, warnings=uyarilar, info=bilgiler,
                            components=_bilesenler(dugumler, kenarlar)))


def kat_gecislerini_uret(kat_graflari, maliyetler=None):
    """Bağlantı gruplarını kat sırasıyla eşleştir. Maliyetler metre cinsindedir."""
    gruplar = defaultdict(list)
    for graf in kat_graflari:
        for gecis in graf['transitions']:
            if gecis['baglanti_grubu']:
                gruplar[gecis['baglanti_grubu']].append((graf['floor_id'], gecis))
    kenarlar, hatalar = [], []
    for grup, gecisler in sorted(gruplar.items()):
        katlar = {kat for kat, _ in gecisler}
        turler = {g['kind'] for _, g in gecisler}
        if len(katlar) < 2 or len(turler) != 1 or len(katlar) != len(gecisler):
            hatalar.append(dict(id=grup, code='gecis_eslesmedi',
                                message='Grup en az iki farklı katta birer kez ve aynı türle işaretlenmeli.'))
            continue

        def kat_sirasi(kayit):
            kat = kayit[0]
            if kat == 'zemin_kat':
                return 0, kat
            eslesme = re.fullmatch(r'kat_(-?\d+)', kat)
            return (int(eslesme[1]) if eslesme else 0), kat

        sirali = sorted(gecisler, key=kat_sirasi)
        maliyet = (maliyetler or {}).get(grup)
        if maliyet is not None and (
            type(maliyet) not in (int, float) or not isfinite(maliyet) or maliyet <= 0
        ):
            hatalar.append(dict(id=grup, code='gecis_maliyeti_gecersiz',
                                message='Kat geçiş maliyeti pozitif ve sonlu olmalı.'))
            continue
        for (_, ilk), (_, son) in zip(sirali, sirali[1:]):
            kenarlar.append(dict(source=ilk['node_id'], target=son['node_id'],
                                 kind=ilk['kind'], baglanti_grubu=grup,
                                 weight=maliyet, length_px=None, estimated=maliyet is None,
                                 status='pilot_candidate'))
    return dict(edges=kenarlar, errors=hatalar)
