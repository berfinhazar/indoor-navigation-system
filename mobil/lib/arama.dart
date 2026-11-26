import 'dart:math' as math;

import 'graf.dart';

List<Oda> odaAra(Graf graf, String sorgu) {
  final kelimeler = _kisiKelimeleri(sorgu);
  final aranan = kelimeler.join();
  if (aranan.isEmpty) return [];

  final adaylar = <({Oda oda, int puan})>[];
  final kisiAdaylari = <Oda>[];
  final odalar = {...graf.odalar, ...graf.hedefler};
  for (final oda in odalar.values) {
    if (!RegExp(r'\d').hasMatch(aranan) &&
        [oda.ad, ...oda.takmaAdlar].any((ad) {
          final parcalar = _kisiKelimeleri(ad).toSet();
          return kelimeler.every(parcalar.contains);
        })) {
      kisiAdaylari.add(oda);
    }
    final anahtarlar = [oda.numara, oda.ad, ...oda.takmaAdlar]
        .map((metin) => _kisiKelimeleri(metin).join())
        .where((anahtar) => anahtar.isNotEmpty);
    var puan = 3;
    for (final anahtar in anahtarlar) {
      if (anahtar == aranan) {
        puan = 0;
        break;
      }
      if (anahtar.contains(aranan)) {
        puan = math.min(puan, 1);
      } else if (aranan.length >= 4 && _levenshtein(aranan, anahtar) <= 1) {
        puan = math.min(puan, 2);
      }
    }
    if (puan < 3) adaylar.add((oda: oda, puan: puan));
  }
  if (kisiAdaylari.isNotEmpty) {
    return kisiAdaylari..sort((a, b) => a.id.compareTo(b.id));
  }
  if (adaylar.isEmpty) return [];
  adaylar.sort((a, b) {
    final puanSirasi = a.puan.compareTo(b.puan);
    return puanSirasi != 0 ? puanSirasi : a.oda.id.compareTo(b.oda.id);
  });
  final enIyi = adaylar.first.puan;
  return [
    for (final aday in adaylar)
      if (aday.puan == enIyi) aday.oda,
  ];
}

List<String> _kisiKelimeleri(String metin) {
  final kelimeler = RegExp(r'[\p{L}\p{M}\d]+', unicode: true)
      .allMatches(metin)
      .map((eslesme) => _anahtar(eslesme[0]!))
      .join(' ')
      .replaceAll(
        RegExp(r'\b(?:arastirma gorevlisi|ars gor|(?:ogr|ogretim) uyesi)\b'),
        ' ',
      )
      .trim()
      .split(RegExp(r'\s+'));
  const unvanlar = {
    'dr',
    'prof',
    'profesor',
    'doc',
    'docent',
    'hoca',
    'hocam',
    'bey',
    'hanim',
  };
  return kelimeler.where((k) => k.isNotEmpty && !unvanlar.contains(k)).toList();
}

List<Oda> sesliOdaAra(Graf graf, String metin) {
  final parcalar = RegExp(r'[\p{L}\p{M}0-9]+', unicode: true)
      .allMatches(metin)
      .map((eslesme) => _anahtar(eslesme[0]!))
      .where((parca) => parca.isNotEmpty && parca != 'oda' && parca != 'odasi')
      .toList();
  if (parcalar.length < 2) return odaAra(graf, metin);
  final harf = switch (parcalar.first) {
    'he' || 'has' || 'as' => 'h',
    'ge' || 'gee' => 'g',
    'be' => 'b',
    'ce' => 'c',
    'de' => 'd',
    final parca => parca,
  };
  if (!RegExp(r'^[a-z]$').hasMatch(harf)) return odaAra(graf, metin);
  final sayilar = parcalar.skip(1).toList();
  if (sayilar.every((parca) => RegExp(r'^\d+$').hasMatch(parca))) {
    return _sesliKodAra(graf, '$harf${sayilar.join()}');
  }
  const birler = {
    'sifir': 0,
    'bir': 1,
    'iki': 2,
    'uc': 3,
    'dort': 4,
    'bes': 5,
    'alti': 6,
    'yedi': 7,
    'sekiz': 8,
    'dokuz': 9,
  };
  const onlar = {
    'on': 10,
    'yirmi': 20,
    'otuz': 30,
    'kirk': 40,
    'elli': 50,
    'altmis': 60,
    'yetmis': 70,
    'seksen': 80,
    'doksan': 90,
  };
  final kod = StringBuffer(harf);
  var sayi = 0;
  for (var i = 0; i < sayilar.length; i++) {
    final parca = sayilar[i];
    if (parca == 'bin' || parca == 'yuz') {
      sayi += parca == 'bin' ? 1000 : 100;
      continue;
    }
    var deger = int.tryParse(parca) ?? onlar[parca] ?? birler[parca];
    if (deger == null) return odaAra(graf, metin);
    if (onlar.containsKey(parca) &&
        i + 1 < sayilar.length &&
        birler.containsKey(sayilar[i + 1])) {
      deger += birler[sayilar[++i]]!;
    }
    final sonraki = i + 1 < sayilar.length ? sayilar[i + 1] : null;
    if (sonraki == 'bin' || sonraki == 'yuz') {
      sayi += deger * (sonraki == 'bin' ? 1000 : 100);
      i++;
      continue;
    }
    kod.write(sayi + deger);
    sayi = 0;
  }
  if (sayi != 0) kod.write(sayi);
  return _sesliKodAra(graf, kod.toString());
}

List<Oda> _sesliKodAra(Graf graf, String kod) {
  final odalar = {...graf.odalar, ...graf.hedefler};
  return odalar.values.where((oda) => _anahtar(oda.numara) == kod).toList();
}

String _anahtar(String metin) => metin
    .toLowerCase()
    .replaceAll(RegExp('[iıİ]'), 'i')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u')
    .replaceAll(RegExp('[^a-z0-9]'), '');

int _levenshtein(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 2;
  var onceki = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 0; i < a.length; i++) {
    final satir = List<int>.filled(b.length + 1, 0);
    satir[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final degistirme = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      satir[j + 1] = math.min(
        onceki[j] + degistirme,
        math.min(satir[j] + 1, onceki[j + 1] + 1),
      );
    }
    onceki = satir;
  }
  return onceki.last;
}
