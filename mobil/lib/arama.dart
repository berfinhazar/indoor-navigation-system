import 'dart:math' as math;

import 'graf.dart';

List<Oda> odaAra(Graf graf, String sorgu) {
  final aranan = _anahtar(sorgu);
  if (aranan.isEmpty) return [];

  final adaylar = <({Oda oda, int puan})>[];
  final odalar = {...graf.odalar, ...graf.hedefler};
  for (final oda in odalar.values) {
    final anahtarlar = [oda.numara, oda.ad, ...oda.takmaAdlar]
        .map(_anahtar)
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
  if (adaylar.isEmpty) return [];
  adaylar.sort((a, b) {
    final puanSirasi = a.puan.compareTo(b.puan);
    return puanSirasi != 0 ? puanSirasi : a.oda.id.compareTo(b.oda.id);
  });
  final enIyi = adaylar.first.puan;
  return [for (final aday in adaylar) if (aday.puan == enIyi) aday.oda];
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
      satir[j + 1] = math.min(onceki[j] + degistirme,
          math.min(satir[j] + 1, onceki[j + 1] + 1));
    }
    onceki = satir;
  }
  return onceki.last;
}
