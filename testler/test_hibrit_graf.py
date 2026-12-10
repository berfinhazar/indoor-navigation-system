from copy import deepcopy
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from betikler.graflari_birlestir import birlestir
from betikler.kat_plani_etiketleme import create_app
from betikler.mobil_verisini_hazirla import varligi_yaz
from betikler.pilot_dogrula import pilot_dogrula
from sunucu.uygulama.kat_planlari.graf_uretimi import graf_uret

ROOT = Path(__file__).resolve().parents[1]
PILOT = ROOT / 'veriler/pilot'
FIKSTUR = ROOT / 'mobil/test/veri'


def oku(yol):
    return json.loads(yol.read_text(encoding='utf-8'))


class HibritGrafTestleri(unittest.TestCase):
    def setUp(self):
        # kat_3 sahada etiketlenip pilot modele eklendi; hibrit graf testleri
        # kat_3 öncesi temel modele ihtiyaç duyar.
        self.eski = oku(PILOT / 'ek_bina_temel.json')
        self.esleme = oku(PILOT / 'baglanti_esleme.json')['eslemeler']
        self.etiket = oku(FIKSTUR / 'kat_3_sentetik_etiket.json')

    def test_gercek_taslakta_yeni_gecis_yok(self):
        sonuc = birlestir(self.eski, [], self.esleme)
        self.assertEqual(sonuc['floor_connections'], self.eski['floor_connections'])
        self.assertFalse(any(d['floor_id'] == 'kat_3' for d in sonuc['nodes']))
        self.assertEqual(pilot_dogrula(sonuc), [])

    def test_sentetik_gecis_tek_ve_tahmini(self):
        onceki = deepcopy(self.eski)
        graf = graf_uret(self.etiket, 'kat_3')
        model = birlestir(self.eski, [graf], self.esleme)
        self.assertEqual(self.eski, onceki)
        self.assertEqual(model['floor_connections'][:-1], self.eski['floor_connections'])
        self.assertEqual(len(model['floor_connections']), 3)
        yeni = next(e for e in model['edges'] if e.get('baglanti_grubu'))
        self.assertEqual(yeni['source'], 'kat_2:merdiven')
        self.assertEqual(yeni['target'], 'kat_3:stairs_merdiven_test')
        self.assertEqual(yeni['weight'], 8)
        self.assertTrue(yeni['estimated'])
        self.assertFalse(yeni['physical_match_verified'])
        self.assertIsNone(yeni['length_px'])
        self.assertEqual(pilot_dogrula(model), [])
        self.assertEqual(dict(model, synthetic_fixture=True), oku(FIKSTUR / 'hibrit_graf.json'))

    def test_gecis_turu_uyusmazligi(self):
        self.etiket['regions'][2]['type'] = 'elevator'
        model = birlestir(self.eski, [graf_uret(self.etiket, 'kat_3')], self.esleme)
        self.assertEqual(len(model['floor_connections']), 2)
        self.assertIn('grup_turu_veya_kati_uyusmuyor', [r['code'] for r in model['merge_report']['errors']])

    def test_kat_baglantisi_kapali_bilgi_ve_uyari(self):
        merdiven = self.etiket['regions'][2]
        del merdiven['baglanti_grubu']
        for yerel in (True, False):
            with self.subTest(yerel=yerel):
                merdiven['yalniz_bu_katta'] = yerel
                graf = graf_uret(self.etiket, 'kat_3')
                rapor = graf['report']
                self.assertFalse(rapor['errors'])
                alan, kod = ('info', 'yalniz_bu_katta') if yerel else ('warnings', 'baglanti_grubu_eksik')
                self.assertEqual(rapor[alan][0]['code'], kod)
                model = birlestir(self.eski, [graf], self.esleme)
                self.assertEqual(len(model['floor_connections']), 2)

    def test_python_servisinden_altin_rota(self):
        model = FIKSTUR / 'hibrit_graf.json'
        vakalar = oku(FIKSTUR / 'rota_referans.json')['hybrid_cases']
        with create_app(model).test_client() as client:
            for vaka in vakalar:
                with self.subTest(vaka=vaka['name']):
                    response = client.post('/api/pilot/route', json=vaka['request'])
                    self.assertEqual(response.status_code, vaka['status_code'])
                    self.assertEqual(response.get_json(), vaka['result'])
        hibrit = vakalar[1]['result']
        self.assertIsNone(hibrit['distance_m'])
        self.assertGreater(hibrit['distance_px'], 0)
        self.assertTrue(hibrit['path'][-1].endswith('kapi_b'))

    def test_kisi_adlari_sadece_mobil_kopyaya_yazilir(self):
        girdi = FIKSTUR / 'hibrit_graf.json'
        eski = girdi.read_bytes()
        with TemporaryDirectory() as dizin:
            kisi = Path(dizin) / 'kisiler.json'
            cikti = Path(dizin) / 'ek_bina.json'
            kisi.write_text(json.dumps({'etiket:kat_3:oda_test': ['Dr. Örnek Kişi']}), encoding='utf-8')
            varligi_yaz(girdi, kisi, cikti)
            model = oku(cikti)
            for alan in ('rooms', 'targets'):
                oda = next(o for o in model[alan] if o['id'] == 'etiket:kat_3:oda_test')
                self.assertEqual(oda['aliases'], ['Dr. Örnek Kişi'])
            varligi_yaz(girdi, None, cikti)
            self.assertNotIn('Örnek Kişi', cikti.read_text(encoding='utf-8'))
        self.assertEqual(girdi.read_bytes(), eski)
