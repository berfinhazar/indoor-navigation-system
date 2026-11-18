"""Kat rasterı üzerinde adım ve referans düzeltme testleri."""

import math
import unittest

from sunucu.uygulama.algoritmalar.pdr import advance


class PdrTestleri(unittest.TestCase):
    def konumu_karsilastir(self, actual, expected):
        for value, reference in zip(actual, expected):
            self.assertAlmostEqual(value, reference)

    def test_duz_yuruyus_donus_ve_geri_donus(self):
        xy = (100, 200)
        for _ in range(5):
            xy = advance(xy, 0.8, 0, 10)
        self.konumu_karsilastir(xy, (100, 160))

        xy = advance(xy, 0.8, 90, 10)
        self.konumu_karsilastir(xy, (108, 160))
        xy = advance(xy, 0.8, 270, 10)
        self.konumu_karsilastir(xy, (100, 160))

    def test_dondurulmus_plan_ve_yon_sarmalamasi(self):
        self.konumu_karsilastir(advance((70, 90), 1, 360, 12, 90), (82, 90))
        self.konumu_karsilastir(advance((70, 90), 1, -90, 12, 90), (70, 78))

    def test_qr_referansindan_yeniden_baslatma(self):
        qr = (25, 80)
        xy = (25, 160)
        for _ in range(10):
            xy = advance(xy, 0.85, 5, 10)
        self.assertGreater(math.dist(xy, qr), 5)
        self.konumu_karsilastir(advance(qr, 0.8, 180, 10), (25, 88))

    def test_hareket_yokken_konum_sabit(self):
        self.assertEqual(advance((25, 50), 0, 90, 10), (25, 50))

    def test_gecersiz_fiziksel_girdi_reddedilir(self):
        for step, heading, scale in [
            (-1, 0, 10), (1, 0, 0), (1, 0, -1), (1, math.nan, 10),
            (math.inf, 0, 10), (1e307, 0, 1000),
        ]:
            with self.subTest(step=step, heading=heading, scale=scale):
                with self.assertRaises(ValueError):
                    advance((0, 0), step, heading, scale)
