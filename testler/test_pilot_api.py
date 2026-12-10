from io import BytesIO
from collections import Counter
import json
from pathlib import Path
from shutil import copyfile
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from PIL import Image

from betikler.kat_plani_etiketleme import PILOT_VERILERI, create_app


class PilotApiTestleri(unittest.TestCase):
    def setUp(self):
        self.client = create_app().test_client()
        self.model = self.client.get('/api/pilot/model').get_json()

    def test_dart_rota_referansi_servisle_eslesir(self):
        root = Path(__file__).resolve().parents[1]
        file = root / 'mobil/test/veri/rota_referans.json'
        reference = json.loads(file.read_text(encoding='utf-8'))
        base = json.loads((PILOT_VERILERI / 'ek_bina.json').read_text(encoding='utf-8'))
        self.assertLessEqual(reference['schema_version'], base['schema_version'])
        with patch('betikler.kat_plani_etiketleme.pilot_modeli', return_value=base):
            for case in reference['cases']:
                with self.subTest(case=case['name']):
                    response = self.client.post('/api/pilot/route', json=case['request'])
                    self.assertEqual(response.status_code, case['status_code'])
                    self.assertEqual(response.get_json(), case['result'])

    def test_surumlu_pilot_modeli(self):
        model = self.model
        self.assertEqual(model['schema_version'], 3)
        self.assertEqual(model['north_offset_deg'], 0)
        self.assertTrue(all(floor['scale_verified'] is False for floor in model['floors']))
        nodes = {node['id']: node for node in model['nodes']}
        temel = json.loads((PILOT_VERILERI / 'ek_bina.json').read_text(encoding='utf-8'))
        alt_katlar = {kat: sayi for kat, sayi in
                      Counter(room['floor_id'] for room in temel['rooms']).items()
                      if kat != 'kat_3'}
        self.assertEqual(alt_katlar, {'zemin_kat': 30, 'kat_1': 29, 'kat_2': 24})
        self.assertTrue(all(room['floor_id'] in {kat['id'] for kat in model['floors']}
                            for room in model['rooms']))
        self.assertGreaterEqual(len(model['targets']), 5)
        for room in temel['rooms']:
            if room['floor_id'] == 'kat_3':
                continue
            self.assertFalse(room['routable'])
            self.assertIsInstance(room['aliases'], list)
            self.assertIn('room_number', room)
        for target in temel['targets']:
            if 'room_number' in target:
                self.assertTrue(target['routable'])
                self.assertEqual(nodes[target['node_id']]['kind'], 'door')
        self.assertEqual(
            [{k: edge[k] for k in ('source', 'target', 'kind')} for edge in model['edges']
             if edge['kind'] in ('stairs', 'elevator')],
            model['floor_connections'],
        )

    def test_baglantisiz_oda_icin_rota_hatasi(self):
        response = self.client.post('/api/pilot/route', json={
            'anchor_id': 'zemin_demo',
            'target_id': self.model['rooms'][0]['id'],
        })
        self.assertEqual(response.status_code, 400)
        self.assertIn('kapı bağlantısı', response.get_json()['error'])

    def test_uc_katli_demo_rotasi(self):
        response = self.client.post('/api/pilot/route', json={
            'anchor_id': 'zemin_demo',
            'target_id': 'kat_2_hedef',
        })
        self.assertEqual(response.status_code, 200)
        result = response.get_json()
        self.assertEqual(
            [part['floor_id'] for part in result['segments']],
            ['zemin_kat', 'kat_1', 'kat_2'],
        )
        self.assertIn('Merdiveni kullanarak 2. kata geçin.', result['instructions'])

    def test_asansor_rotasi_bulunamaz(self):
        response = self.client.post('/api/pilot/route', json={
            'anchor_id': 'zemin_demo',
            'target_id': 'kat_1_hedef',
            'elevator_only': True,
        })
        self.assertEqual(response.status_code, 400)
        self.assertIn('rota bulunamadı', response.get_json()['error'])

    def test_adim_konumu_gunceller(self):
        response = self.client.post('/api/pilot/step', json={
            'floor_id': 'zemin_kat',
            'xy': [1000, 1200],
            'step_m': 0.75,
            'heading_deg': 90,
        })
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()['xy'], [1015, 1200])

    def test_adim_plan_kuzey_ofsetini_kullanir(self):
        self.model['north_offset_deg'] = 90
        with patch('betikler.kat_plani_etiketleme.pilot_modeli', return_value=self.model):
            response = self.client.post('/api/pilot/step', json={
                'floor_id': 'zemin_kat', 'xy': [1000, 1200],
                'step_m': 0.75, 'heading_deg': 0,
            })
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()['xy'], [1015, 1200])

    def test_gecersiz_kat_veya_konum_reddedilir(self):
        self.assertEqual(self.client.get('/api/pilot/image/bilinmeyen').status_code, 404)
        response = self.client.post('/api/pilot/step', json={
            'floor_id': 'kat_1',
            'xy': [10, 10],
            'step_m': 1.5,
            'heading_deg': 0,
        })
        self.assertEqual(response.status_code, 400)

    def test_gorseller_ve_kat_koordinatlari_uyumlu(self):
        for floor in self.model['floors']:
            with self.subTest(kat=floor['id']):
                response = self.client.get(floor['image_url'])
                try:
                    self.assertEqual(response.status_code, 200)
                    with Image.open(BytesIO(response.data)) as image:
                        self.assertEqual(image.size, (floor['width'], floor['height']))
                finally:
                    response.close()
                for node in self.model['nodes']:
                    if node['floor_id'] == floor['id']:
                        x, y = node['xy']
                        self.assertTrue(0 <= x < floor['width'])
                        self.assertTrue(0 <= y < floor['height'])

    def test_kapi_etiketi_navigasyona_aktarilir(self):
        with TemporaryDirectory() as temp:
            directory = Path(temp)
            copyfile(PILOT_VERILERI / 'ek_bina.json', directory / 'ek_bina.json')
            with patch('betikler.kat_plani_etiketleme.PILOT_VERILERI', directory):
                doc = self.client.get('/api/ek-bina/kat_1').get_json()
                status = dict(provenance='manual_verification', verification_status='verified')
                doc['regions'] = [
                    dict(id='test_oda', type='room_candidate', number='TEST-01',
                         polygon=[[2210, 1500], [2250, 1500], [2250, 1550], [2210, 1550]], **status),
                    dict(id='test_koridor', type='corridor_candidate',
                         polygon=[[2080, 1460], [2250, 1460], [2250, 1500], [2080, 1500]], **status),
                ]
                doc['doors'] = [dict(id='test_kapi', xy=[2220, 1500],
                                     regions=['test_oda', 'test_koridor'], **status)]
                response = self.client.post('/api/pilot/rooms/kat_1', json=doc)
                self.assertEqual(response.get_json(), {'located': 0, 'routable': 1})
                model = self.client.get('/api/pilot/model').get_json()
                target = next(t for t in model['targets'] if t['id'] == 'etiket:kat_1:test_oda')
                door = next(n for n in model['nodes'] if n['id'] == target['node_id'])
                self.assertEqual(door['kind'], 'door')
                self.assertTrue(target['routable'])
                self.assertEqual(target['aliases'], [])
                route = self.client.post('/api/pilot/route', json={
                    'anchor_id': 'zemin_demo', 'target_id': 'etiket:kat_1:test_oda',
                })
                self.assertEqual(route.get_json()['segments'][-1]['points'][-1], [2220, 1500])
                self.assertEqual(self.client.get('/api/ek-bina/kat_1').get_json()['doors'][0]['id'],
                                 'test_kapi')
                doc['regions'][1]['verification_status'] = 'pending_review'
                response = self.client.post('/api/pilot/rooms/kat_1', json=doc)
                self.assertEqual(response.get_json(), {'located': 1, 'routable': 0})

    def test_kat_3_etiketleri_kaydedilir_ve_hedef_acilir(self):
        with TemporaryDirectory() as temp:
            directory = Path(temp) / 'pilot'
            directory.mkdir()
            copyfile(PILOT_VERILERI / 'ek_bina.json', directory / 'ek_bina.json')
            with patch('betikler.kat_plani_etiketleme.PILOT_VERILERI', directory):
                response = self.client.get('/api/ek-bina/kat_3')
                self.assertEqual(response.status_code, 200)
                doc = response.get_json()
                self.assertEqual(doc['floor'], '3')
                self.assertEqual((doc['image']['width'], doc['image']['height']), (3400, 2405))
                status = dict(provenance='manual_verification', verification_status='verified')
                doc['regions'] = [
                    dict(id='test_oda', type='room_candidate', number='TEST-03',
                         name='Laboratuvar · Dr. Örnek Kişi',
                         polygon=[[100, 100], [160, 100], [160, 150], [100, 150]], **status),
                    dict(id='test_koridor', type='corridor_candidate',
                         polygon=[[100, 150], [160, 150], [160, 180], [100, 180]], **status),
                ]
                doc['doors'] = [dict(id='test_kapi', xy=[125, 150],
                                     regions=['test_oda', 'test_koridor'], **status)]
                kayit = self.client.post('/api/pilot/rooms/kat_3', json=doc)
                self.assertEqual(kayit.status_code, 200)
                sonuc = kayit.get_json()
                self.assertGreaterEqual(sonuc['located'], 1)
                self.assertGreaterEqual(sonuc['routable'], 1)
                acilan = self.client.get('/api/ek-bina/kat_3').get_json()
                self.assertEqual(acilan['doors'][0]['id'], 'test_kapi')
                self.assertEqual(acilan['regions'][0]['number'], 'TEST-03')
                self.assertEqual(acilan['regions'][0]['name'], 'Laboratuvar')
                local_people = directory.parent / 'yerel' / 'kisiler_kat_3.json'
                self.assertEqual(json.loads(local_people.read_text(encoding='utf-8')),
                                 {'etiket:kat_3:test_oda': ['Dr. Örnek Kişi']})
                model = self.client.get('/api/pilot/model').get_json()
                self.assertTrue(any(room['id'] == 'etiket:kat_3:test_oda' for room in model['rooms']))
                self.assertTrue(any(node['floor_id'] == 'kat_3' for node in model['nodes']))
                adim = self.client.post('/api/pilot/step', json={
                    'floor_id': 'kat_3', 'xy': [120, 155], 'step_m': 0.75, 'heading_deg': 90,
                })
        self.assertEqual(adim.status_code, 200)
        self.assertIn("xy", adim.get_json())
