import base64
import copy
import io
import unittest
from PIL import Image
from betikler.kat_plani_etiketleme import create_app
from sunucu.uygulama.kat_planlari.goruntu_isleme import etiketleri_referansa_cevir, etiketleri_dogrula, bolge_kapi_modeli


class EtiketlemeTestleri(unittest.TestCase):
    def setUp(self):
        raw=io.BytesIO();Image.new('RGB',(100,100),'white').save(raw,format='PNG')
        self.doc=dict(schema_version=1,building='Yeni bina',floor='1',image=dict(name='plan.png',width=100,height=100,data_url='data:image/png;base64,'+base64.b64encode(raw.getvalue()).decode()),regions=[
            dict(id='oda',polygon=[[1,1],[40,1],[40,90],[1,90]],type='room_candidate',provenance='manual_reference',verification_status='verified',number='101'),
            dict(id='koridor',polygon=[[60,1],[98,1],[98,90],[60,90]],type='corridor_candidate',provenance='automatic',verification_status='pending_review')],
            corridor_lines=[dict(id='cizgi',polyline=[[61,10],[90,10]],provenance='manual_reference',verification_status='pending_review')],doors=[dict(id='kapi',xy=[50,40],regions=['oda','koridor'],provenance='manual_reference',verification_status='pending_review')])
        self.client=create_app().test_client()

    def test_ana_sayfa_ve_tasinabilir_json(self):
        page=self.client.get('/')
        self.assertEqual(page.status_code,200)
        self.assertIn('Kat Planı Atölyesi',page.get_data(as_text=True))
        page.close()
        result=self.client.post('/api/validate',json=self.doc)
        self.assertEqual(result.status_code,200)
        ref=result.get_json()['reference']
        self.assertEqual(ref['building'],'Yeni bina')
        self.assertEqual(len(ref['corridor_lines']),1)
        self.assertEqual(len(ref['regions']),2) # çizgiye hayali alan eklenmez
        reopened=copy.deepcopy(self.doc)
        self.assertEqual(etiketleri_dogrula(reopened),self.doc)

    def test_onayli_kapi_bile_graf_gecisini_otomatik_acmaz(self):
        self.doc['doors'][0].update(verification_status='verified',approach_nodes=['a','b'],geometry=[[30,40],[50,40],[70,40]])
        self.doc['regions'][1]['verification_status']='verified'
        ref=etiketleri_referansa_cevir(self.doc)
        self.assertIsNone(ref['doors'][0]['approach_nodes'])
        self.assertIsNone(ref['doors'][0]['geometry'])
        model=bolge_kapi_modeli({'nodes':[],'edges':[]},ref,(100,100))
        self.assertEqual(model['door_transitions'],[])

    def test_asansor_ve_kapisi_referansta_korunur(self):
        self.doc['regions'][0].update(type='elevator', name='Asansör')
        result = self.client.post('/api/validate', json=self.doc)
        self.assertEqual(result.status_code, 200)
        reference = result.get_json()['reference']
        self.assertEqual(reference['regions'][0]['type'], 'elevator')
        self.assertEqual(reference['doors'][0]['regions'], ['oda', 'koridor'])
        self.assertFalse(reference['doors'][0]['routable'])

    def test_qr_bakis_yonu_ve_baglanti_grubu(self):
        self.doc['regions'][0].update(type='elevator', baglanti_grubu='asansor_1')
        self.doc['anchors'] = [dict(id='qr_1', type='anchor', xy=[70, 30],
                                    heading_deg=90, provenance='manual_reference',
                                    verification_status='pending_review')]
        ref = etiketleri_referansa_cevir(self.doc)
        self.assertEqual(ref['anchors'], self.doc['anchors'])
        self.assertEqual(ref['regions'][0]['baglanti_grubu'], 'asansor_1')
        for field, value in [('heading_deg', 360), ('xy', [100, 20]), ('id', 'oda')]:
            with self.subTest(field=field):
                invalid = copy.deepcopy(self.doc)
                invalid['anchors'][0][field] = value
                with self.assertRaises(ValueError):
                    etiketleri_dogrula(invalid)
        self.doc['regions'][0]['baglanti_grubu'] = 'Asansör 1'
        with self.assertRaises(ValueError):
            etiketleri_dogrula(self.doc)

    def test_kisi_listesi_tasinabilir_etikette_reddedilir(self):
        self.doc['regions'][0]['kisiler'] = ['Örnek Kişi']
        with self.assertRaisesRegex(ValueError, 'ayrı yerel'):
            etiketleri_dogrula(self.doc)

    def test_gecersiz_koordinat_eslesme_ve_cokgen_reddi(self):
        for update in [lambda d:d['doors'][0].update(xy=[101,0]),lambda d:d['doors'][0].update(regions=['oda','yok']),lambda d:d['regions'][0].update(polygon=[[1,1],[80,80],[1,80],[60,1]]),lambda d:d['regions'][0].update(id='koridor')]:
            value=copy.deepcopy(self.doc);update(value)
            self.assertEqual(self.client.post('/api/validate',json=value).status_code,400)

    def test_gorsel_boyut_ve_mime_denetlenir(self):
        self.doc['image']['width']=999
        self.assertEqual(self.client.post('/api/validate',json=self.doc).status_code,400)
        self.doc['image']['data_url']='data:image/svg+xml;base64,AAAA'
        self.assertEqual(self.client.post('/api/validate',json=self.doc).status_code,400)

    def test_fef_ornegi_yalniz_test_verisi(self):
        response=self.client.get('/api/sample')
        self.assertEqual(response.status_code,200)
        doc=response.get_json();etiketleri_dogrula(doc)
        self.assertTrue(any(d['provenance']=='automatic' for d in doc['doors']))
        self.assertTrue(all(d['verification_status']=='pending_review' for d in doc['doors']))


if __name__=='__main__':unittest.main()
