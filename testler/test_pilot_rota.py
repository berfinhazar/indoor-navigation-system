import unittest

from sunucu.uygulama.algoritmalar.pilot_rota import pilot_rota


def _model():
    return {
        'floors': [{'id': 'zemin', 'name': 'Zemin'}, {'id': 'bir', 'name': '1.'}],
        'anchors': [{'id': 'qr', 'name': 'Giriş', 'node_id': 'giris'}],
        'targets': [{'id': 'oda', 'name': 'Örnek oda', 'node_id': 'kapi'}],
        'nodes': [
            {'id': 'giris', 'floor_id': 'zemin', 'xy': [10, 10]},
            {'id': 'kavsak', 'floor_id': 'zemin', 'xy': [40, 10]},
            {'id': 'sahanlik_zemin', 'floor_id': 'zemin', 'xy': [40, 30]},
            {'id': 'sahanlik_bir', 'floor_id': 'bir', 'xy': [55, 35]},
            {'id': 'kapi', 'floor_id': 'bir', 'xy': [80, 35]},
        ],
        'edges': [
            {'source': 'giris', 'target': 'kavsak', 'kind': 'corridor',
             'status': 'verified_walkable', 'weight': 6},
            {'source': 'kavsak', 'target': 'sahanlik_zemin', 'kind': 'corridor',
             'status': 'verified_walkable', 'weight': 4},
            {'source': 'sahanlik_zemin', 'target': 'sahanlik_bir', 'kind': 'stairs',
             'status': 'verified_walkable', 'weight': 8},
            {'source': 'sahanlik_zemin', 'target': 'sahanlik_bir', 'kind': 'elevator',
             'status': 'pilot_candidate', 'weight': 5},
            {'source': 'sahanlik_bir', 'target': 'kapi', 'kind': 'corridor',
             'status': 'verified_walkable', 'weight': 5},
        ],
    }


class PilotRotaTestleri(unittest.TestCase):
    def test_rotayi_katlara_ayirir_ve_saga_donusu_gosterir(self):
        result = pilot_rota(_model(), 'qr', 'oda')
        self.assertEqual(result['distance_m'], 23)
        self.assertEqual(result['segments'], [
            {'floor_id': 'zemin', 'points': [[10, 10], [40, 10], [40, 30]]},
            {'floor_id': 'bir', 'points': [[55, 35], [80, 35]]},
        ])
        self.assertIn('Sağa dönün.', result['instructions'])
        self.assertIn('Merdiveni kullanarak 1. kata geçin.', result['instructions'])

    def test_demo_asansoru_gercek_rotaya_girmez(self):
        model = _model()
        with self.assertRaisesRegex(ValueError, 'rota bulunamadı'):
            pilot_rota(model, 'qr', 'oda', elevator_only=True)
        model['demo_mode'] = True
        result = pilot_rota(model, 'qr', 'oda', elevator_only=True)
        self.assertEqual(result['distance_m'], 20)
        self.assertIn('Asansörü kullanarak 1. kata geçin.', result['instructions'])

    def test_surumlu_oda_hedefi_koridora_bagli_kapi_gerektirir(self):
        model = _model()
        model['schema_version'] = 2
        target = model['targets'][0]
        target.update(room_number='TEST-01', routable=True)
        with self.assertRaisesRegex(ValueError, 'kapı bağlantısı'):
            pilot_rota(model, 'qr', 'oda')
        model['nodes'][-1]['kind'] = 'door'
        model['nodes'][-2]['kind'] = 'corridor'
        self.assertEqual(pilot_rota(model, 'qr', 'oda')['distance_m'], 23)
        model['edges'][-1]['status'] = 'pilot_candidate'
        with self.assertRaisesRegex(ValueError, 'kapı bağlantısı'):
            pilot_rota(model, 'qr', 'oda')

    def test_bilinmeyen_referans_ve_hedef(self):
        with self.assertRaisesRegex(ValueError, 'Başlangıç'):
            pilot_rota(_model(), 'eksik', 'oda')
        with self.assertRaisesRegex(ValueError, 'Hedef'):
            pilot_rota(_model(), 'qr', 'eksik')

    def test_koridor_kenari_kat_degisimi_yapamaz(self):
        model = _model()
        model['edges'][2]['kind'] = 'corridor'
        with self.assertRaisesRegex(ValueError, 'kat bağlantısıyla uyuşmuyor'):
            pilot_rota(model, 'qr', 'oda')
