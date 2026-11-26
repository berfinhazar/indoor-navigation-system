import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

from sunucu.uygulama.kat_planlari.graf_uretimi import graf_uret, kat_gecislerini_uret


def cizgi(id, *noktalar):
    return dict(id=id, polyline=noktalar)


def bolge(id, tur, x1, y1, x2, y2, **alanlar):
    return dict(id=id, type=tur, polygon=[[x1, y1], [x2, y1], [x2, y2], [x1, y2]], **alanlar)


def belge(*cizgiler, regions=(), doors=(), anchors=()):
    return dict(corridor_lines=cizgiler, regions=regions, doors=doors, anchors=anchors)


class GrafUretimiTestleri(unittest.TestCase):
    def test_kesisim_t_ve_l_kose(self):
        etiket = belge(cizgi('ana', (0, 20), (120, 20), (120, 60)),
                       cizgi('t', (60, 50), (60, 22)),
                       cizgi('kesisim', (90, 0), (90, 40)))
        sonuc = graf_uret(etiket, 'kat_3')
        xy = {n['id']: n['xy'] for n in sonuc['nodes']}
        derece = lambda p: sum(p in (xy[e['source']], xy[e['target']]) for e in sonuc['edges'])
        self.assertEqual(derece([60, 20]), 3)
        self.assertEqual(derece([90, 20]), 4)
        self.assertEqual(derece([120, 20]), 2)
        self.assertTrue(sonuc['report']['snaps'])
        self.assertTrue(all(e['length_px'] > 0 and e['weight'] is None for e in sonuc['edges']))

    def test_cok_kapili_oda_ve_engelli_kapi(self):
        etiket = belge(cizgi('ana', (0, 50), (120, 50)), regions=[
            bolge('oda', 'room_candidate', 30, 5, 90, 35, number='M-1'),
            bolge('engel', 'room_candidate', 95, 35, 115, 45),
            bolge('koridor', 'corridor_candidate', 0, 35, 120, 65),
        ], doors=[
            dict(id='kapi_a', xy=[40, 35], regions=['oda', 'koridor']),
            dict(id='kapi_b', xy=[70, 35], regions=['oda', 'koridor']),
            dict(id='kapi_engel', xy=[105, 35], regions=['oda', 'koridor']),
        ])
        sonuc = graf_uret(etiket, 'kat_3', pixels_per_metre=10)
        self.assertEqual(len(sonuc['targets']), 1)
        self.assertEqual(len(sonuc['targets'][0]['node_ids']), 2)
        self.assertTrue(all(e['weight'] == e['length_px'] / 10 for e in sonuc['edges']))
        self.assertTrue(any(e['id'] == 'kapi_engel' for e in sonuc['report']['errors']))

    def test_adacik_ve_determinizm(self):
        etiket = belge(cizgi('z', (0, 10), (100, 10)),
                       cizgi('a', (200, 10), (260, 10)))
        bir = graf_uret(etiket, 'kat_3')
        iki = graf_uret(dict(etiket, corridor_lines=etiket['corridor_lines'][::-1]), 'kat_3')
        self.assertEqual(json.dumps(bir, ensure_ascii=False), json.dumps(iki, ensure_ascii=False))
        self.assertEqual(len(bir['report']['components']), 2)

    def test_kapi_saglanan_koridor_disina_cikamaz(self):
        etiket = belge(cizgi('cizgi', (0, 50), (120, 50)), regions=[
            bolge('oda', 'room_candidate', 30, 0, 60, 20, number='M-2'),
            bolge('uzak_koridor', 'corridor_candidate', 0, 40, 120, 70),
        ], doors=[dict(id='kapi', xy=[40, 20], regions=['oda', 'uzak_koridor'])])
        sonuc = graf_uret(etiket, 'kat_3')
        self.assertFalse(sonuc['targets'])
        self.assertTrue(any(e['id'] == 'kapi' for e in sonuc['report']['errors']))

    def test_koridor_poligonu_olmadan_acik_oda_eslesmesi(self):
        etiket = belge(cizgi('ana', (0, 50), (120, 50)),
                       regions=[bolge('oda', 'room_candidate', 30, 5, 90, 35)],
                       doors=[dict(id='kapi', xy=[40, 35], regions=['oda'])])
        sonuc = graf_uret(etiket, 'kat_3')
        self.assertEqual(len(sonuc['targets']), 1)
        self.assertEqual(sonuc['report']['errors'], [])

    def test_cli_bit_bit_deterministik_ve_dosya_korunur(self):
        betik = Path(__file__).resolve().parents[1] / 'betikler/graf_uret.py'
        with TemporaryDirectory() as dizin:
            girdi = Path(dizin) / 'sentetik.json'
            cikti = Path(dizin) / 'graf.json'
            girdi.write_text(json.dumps(dict(
                belge(cizgi('ana', (0, 40), (120, 40))), floor='3',
            )), encoding='utf-8')
            komut = [sys.executable, str(betik), str(girdi)]
            subprocess.run([*komut, '--cikti', str(cikti)], check=True)
            onceki = cikti.read_bytes()
            self.assertEqual(onceki, subprocess.check_output(komut))
            tekrar = subprocess.run([*komut, '--cikti', str(cikti)], capture_output=True)
            self.assertNotEqual(tekrar.returncode, 0)
            self.assertEqual(cikti.read_bytes(), onceki)

    def test_grup_ve_qr(self):
        temel = cizgi('ana', (0, 50), (120, 50))
        qr = [dict(id='qr_giris', xy=[50, 51], heading_deg=90),
              dict(id='qr_yanlis', xy=[60, 51], heading_deg=0)]
        a = graf_uret(belge(temel, anchors=qr, regions=[
            bolge('mer', 'stairs', 35, 55, 45, 65, baglanti_grubu='merdiven_a'),
            bolge('tek', 'stairs', 85, 55, 95, 65, baglanti_grubu='merdiven_b'),
        ]), 'kat_2')
        b = graf_uret(belge(temel, regions=[
            bolge('mer', 'stairs', 70, 55, 80, 65, baglanti_grubu='merdiven_a'),
        ]), 'kat_3')
        anchors = {q['id']: q for q in a['anchors']}
        self.assertTrue(anchors['kat_2:anchor_qr_giris']['heading_valid'])
        self.assertFalse(anchors['kat_2:anchor_qr_yanlis']['heading_valid'])
        sonuc = kat_gecislerini_uret([a, b], {'merdiven_a': 8})
        self.assertEqual(len(sonuc['edges']), 1)
        self.assertEqual(sonuc['edges'][0]['weight'], 8)
        self.assertFalse(sonuc['edges'][0]['estimated'])
        self.assertEqual(sonuc['errors'][0]['id'], 'merdiven_b')
        tahmini = kat_gecislerini_uret([b, a])['edges'][0]
        self.assertTrue(tahmini['estimated'])
        self.assertIsNone(tahmini['weight'])


if __name__ == '__main__':
    unittest.main()
