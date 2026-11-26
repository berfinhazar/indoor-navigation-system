from collections import Counter
from io import BytesIO
import unittest

from PIL import Image

from testler.test_graf_uret import belge, bolge, cizgi
from sunucu.uygulama.kat_planlari.graf_denetimi import denetle, markdown, onizleme
from sunucu.uygulama.kat_planlari.graf_uretimi import graf_uret, kat_gecislerini_uret


class GrafDenetimiTestleri(unittest.TestCase):
    def test_hata_ve_uyari_kodlari_koordinatlar_ve_gizlilik(self):
        etiket = belge(
            cizgi('ana', (0, 100), (300, 100), (600, 100)),
            cizgi('adacik', (700, 250), (800, 250)),
            regions=[
                bolge('oda_1', 'room_candidate', 20, 35, 70, 85,
                      number='G-1', name='Dr. Örnek Kişi'),
                bolge('oda_2', 'room_candidate', 100, 35, 175, 85, number='G1'),
                bolge('oda_3', 'room_candidate', 190, 90, 210, 110),
                bolge('oda_4', 'room_candidate', 720, 185, 760, 235),
                bolge('merdiven', 'stairs', 360, 70, 390, 90, baglanti_grubu='mer_tek'),
                bolge('koridor', 'corridor_candidate', 0, 85, 900, 270),
            ],
            doors=[
                dict(id='kapi_1', xy=[45, 85], regions=['oda_1', 'koridor']),
                dict(id='kapi_engelli', xy=[200, 95], regions=['oda_2', 'koridor']),
                dict(id='kapi_adacik', xy=[750, 235], regions=['oda_4', 'koridor']),
            ],
            anchors=[dict(id='qr_dis', xy=[280, 30], heading_deg=90)],
        )
        graf = graf_uret(etiket, 'kat_3')
        gruplar = kat_gecislerini_uret([graf])['errors']
        ozet = 'a' * 64
        rapor = denetle(etiket, graf, gruplar, kaynak='sentetik.json', sha256=ozet,
                        en_uzun=200)
        hatalar = Counter(k['code'] for k in rapor['hatalar'])
        uyarilar = Counter(k['code'] for k in rapor['uyarilar'])
        for kod in ('kapisiz_oda', 'duvar_kesen_baglanti', 'gecis_eslesmedi',
                    'qr_grafta_yok', 'oda_adacik', 'oda_kapi_baglantisi_yok',
                    'kapi_baglanamadi'):
            self.assertIn(kod, hatalar)
        for kod in ('numarasiz_oda', 'yinelenen_numara', 'acik_cizgi_ucu', 'kenar_uzunlugu', 'adacik'):
            self.assertIn(kod, uyarilar)
        self.assertTrue(all(len(k['xy']) == 2 for k in rapor['hatalar'] + rapor['uyarilar']))
        self.assertEqual((rapor['rotalanabilir_oda'], rapor['rotalanabilir_yuzde']), (1, 25))
        metin = markdown(rapor)
        self.assertNotIn('Örnek Kişi', metin)
        self.assertIn(ozet, metin)
        self.assertLess(metin.index('## Hatalar'), metin.index('## Uyarılar'))
        self.assertLess(metin.index('## Uyarılar'), metin.index('## Rotalanabilir oda'))

        tampon = BytesIO()
        profil = Image.new('RGB', (900, 300), 'white')
        onizleme(profil, etiket, graf, rapor, tampon)
        with Image.open(tampon) as png:
            self.assertEqual(png.format, 'PNG')
            baslik = png.height - profil.height
            self.assertGreater(png.getpixel((23, baslik + 39))[1], png.getpixel((23, baslik + 39))[0])
            self.assertGreater(png.getpixel((103, baslik + 39))[0], png.getpixel((103, baslik + 39))[1])
            self.assertEqual(png.getpixel((785, baslik + 250)), (217, 119, 6))

    def test_bos_graf_kat_geneli_hata_verir(self):
        etiket = belge(regions=[bolge('oda', 'room_candidate', 2, 2, 45, 60)])
        graf = graf_uret(etiket, 'kat_3')
        rapor = denetle(etiket, graf, [], kaynak='bos.json', sha256='b' * 64)
        self.assertIn('Kullanılabilir koridor orta çizgisi bulunamadı.', markdown(rapor))
        self.assertEqual(rapor['rotalanabilir_oda'], 0)
        self.assertIsNone(next(k for k in rapor['hatalar'] if k['id'] == 'kat_3')['xy'])


if __name__ == '__main__':
    unittest.main()
