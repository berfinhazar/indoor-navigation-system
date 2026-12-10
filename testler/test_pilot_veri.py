import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

from betikler.pilot_dogrula import pilot_dogrula


KOK = Path(__file__).resolve().parents[1]
PILOT = KOK / 'veriler/pilot/ek_bina.json'


class PilotVeriTestleri(unittest.TestCase):
    def setUp(self):
        self.model = json.loads(PILOT.read_text(encoding='utf-8'))

    def test_depodaki_pilot_verisi(self):
        self.assertEqual(pilot_dogrula(self.model), [])

    def test_kenar_ucu(self):
        self.model['edges'][0]['source'] = 'yok'
        self.assertIn('bilinmeyen düğüm', '\n'.join(pilot_dogrula(self.model)))

    def test_agirlik_toleransi(self):
        edge = self.model['edges'][0]
        edge['weight'] = 31.15
        self.assertEqual(pilot_dogrula(self.model), [])
        edge['weight'] = 31.151
        self.assertIn('beklenen ağırlık', '\n'.join(pilot_dogrula(self.model)))

    def test_kat_bileseni_gecislerle_birlestirilmez(self):
        self.model['edges'].pop(2)
        self.assertIn('zemin_kat: 2 bağlı bileşen', '\n'.join(pilot_dogrula(self.model)))

    def test_grafi_olmayan_katta_dugum_reddedilir(self):
        # kat_3 artık hazır; hazır olmayan bir kat için kuralı sına.
        self.model['floors'].append(dict(id='kat_9', name='9. kat', width=100,
                                        height=100, pixels_per_metre=None,
                                        scale_verified=False,
                                        mapping_status='unmapped'))
        self.model['nodes'].append(dict(id='erken_dugum', floor_id='kat_9', xy=[20, 20]))
        self.assertIn('kat_9: grafı hazırlanmamış katta düğüm bulunmamalı',
                      '\n'.join(pilot_dogrula(self.model)))

    def test_yetim_dugum(self):
        self.model['nodes'].append(dict(id='yetim', floor_id='kat_1', xy=[0, 0]))
        self.assertIn('yetim düğüm', '\n'.join(pilot_dogrula(self.model)))

    def test_hedef_referans_ve_rota_dugumleri(self):
        self.model['targets'][0]['node_id'] = 'yok_hedef'
        self.model['anchors'][0]['node_id'] = 'yok_baslangic'
        self.model['routes'] = [{'id': 'deneme', 'node_id': 'yok_rota',
                                 'path': ['kat_1:hedef', 'yok_adim']}]
        hatalar = '\n'.join(pilot_dogrula(self.model))
        for node_id in ('yok_hedef', 'yok_baslangic', 'yok_rota', 'yok_adim'):
            with self.subTest(node_id=node_id):
                self.assertIn(node_id, hatalar)

    def test_gecis_turu_ve_katlari(self):
        for kind in ('stairs', 'elevator'):
            with self.subTest(kind=kind):
                self.model['edges'][0]['kind'] = kind
                self.assertIn('farklı kat', '\n'.join(pilot_dogrula(self.model)))
        self.model['edges'][9]['kind'] = 'corridor'
        self.assertIn('aynı kat', '\n'.join(pilot_dogrula(self.model)))

    def test_referans_yonu_ters_kenar_ve_aci_sarmalamasi(self):
        self.model['anchors'][0]['heading_deg'] = 270
        self.assertEqual(pilot_dogrula(self.model), [])
        self.model['anchors'][0]['heading_deg'] = 359
        self.assertIn('heading_deg', '\n'.join(pilot_dogrula(self.model)))
        self.model['nodes'][3]['xy'] = [1864, 668]
        self.assertEqual(pilot_dogrula(self.model), [])

    def test_komut_satiri_hata_kodu(self):
        self.model['targets'][0]['node_id'] = 'yok'
        with TemporaryDirectory() as klasor:
            yol = Path(klasor) / 'hatali.json'
            yol.write_text(json.dumps(self.model), encoding='utf-8')
            sonuc = subprocess.run(
                [sys.executable, str(KOK / 'betikler/pilot_dogrula.py'), str(yol)],
                capture_output=True, text=True,
            )
        self.assertEqual(sonuc.returncode, 1)
        self.assertIn('yok', sonuc.stderr)
