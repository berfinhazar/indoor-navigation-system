import 'dart:math' as math;

import '../lib/adim_algilayici.dart';

void kontrol(bool kosul, String senaryo) {
  if (!kosul) throw StateError(senaryo);
}

/// Yapay sinyal: bekleme, yürüyüş, bekleme. iPhone kaydı değildir.
({int anlik, int toplam, double gecikme, double sayacGecikmesi}) dene({
  required double tempo,
  required double genlik,
  required int adimSayisi,
  double bekleme = 3,
  double gurultu = 0.01,
  int sayacFarki = 0,
  bool sayacVar = true,
  int tohum = 1,
}) {
  final rastgele = math.Random(tohum);
  final algi = AdimAlgilayici();
  final bitis = bekleme + adimSayisi / tempo;
  final gosterilen = <double>[];
  final sayacta = <double>[];
  var sonrakiSayac = bekleme + 5;
  var anlik = 0;
  for (var i = 0; i / 50 < bitis + 6; i++) {
    final t = i / 50;
    final yuruyor = t >= bekleme && t < bitis;
    final faz = (t - bekleme) * tempo * 2 * math.pi;
    final ivme =
        (yuruyor
            ? genlik * (math.sin(faz) + 0.35 * math.sin(2 * faz + 0.7))
            : 0) +
        gurultu * (rastgele.nextDouble() * 2 - 1);
    algi.ivmeEkle(t, ivme);
    if (sayacVar && t >= sonrakiSayac) {
      sonrakiSayac += 3;
      final gercek = ((math.min(t, bitis) - bekleme) * tempo).floor();
      final sayilan = math.max(0, gercek + sayacFarki);
      while (sayacta.length < sayilan) {
        sayacta.add(t);
      }
      algi.sayacEkle(sayilan, t);
    }
    while (gosterilen.length < algi.toplam) {
      gosterilen.add(t);
    }
    if (t < bitis + 0.5) anlik = algi.toplam;
  }
  double ortalama(List<double> anlar) {
    final n = math.min(anlar.length, adimSayisi);
    var toplam = 0.0;
    for (var i = 0; i < n; i++) {
      toplam += anlar[i] - (bekleme + (i + 1) / tempo);
    }
    return n == 0 ? double.nan : toplam / n;
  }

  return (
    anlik: anlik,
    toplam: algi.toplam,
    gecikme: ortalama(gosterilen),
    sayacGecikmesi: ortalama(sayacta),
  );
}

void main() {
  for (final tempo in [1.4, 1.8, 2.2]) {
    for (final genlik in [0.1, 0.2, 0.4]) {
      final s = dene(
        tempo: tempo,
        genlik: genlik,
        adimSayisi: 30,
        sayacVar: false,
      );
      // Sayaç onayı yoksa en çok 20 adım ilerler.
      kontrol(s.toplam == 20, 'Onaysız sınır $tempo/$genlik: ${s.toplam}');
      final b = dene(tempo: tempo, genlik: genlik, adimSayisi: 30);
      kontrol((b.toplam - 30).abs() <= 1, 'Toplam $tempo/$genlik: ${b.toplam}');
      kontrol(b.gecikme.abs() < 0.6, 'Gecikme $tempo/$genlik: ${b.gecikme}');
      kontrol(b.sayacGecikmesi > 1, 'Sayaç karşılaştırması');
      print(
        'tempo $tempo, genlik $genlik: anında '
        '${b.gecikme.toStringAsFixed(2)} sn, yalnız sayaç '
        '${b.sayacGecikmesi.toStringAsFixed(2)} sn',
      );
    }
  }

  // Çok hafif yürüyüşte algılama kaçırır, sayaç toplamı yine tamamlar.
  final hafif = dene(tempo: 1.8, genlik: 0.03, adimSayisi: 30);
  kontrol((hafif.toplam - 30).abs() <= 1, 'Sayaç tamamlamalı');
  // Sayaç daha az sayarsa fazla adım birikmez.
  final az = dene(tempo: 1.8, genlik: 0.2, adimSayisi: 30, sayacFarki: -4);
  kontrol(az.toplam <= 32, 'Fazla adım sınırlanmalı: ${az.toplam}');

  // Dururken titreme ve iki tek sarsıntı adım üretmez.
  final dur = AdimAlgilayici();
  final rastgele = math.Random(4);
  for (var i = 0; i < 1500; i++) {
    final sarsinti = (i % 500) < 15
        ? 0.4 * math.sin((i % 500) / 15 * 2 * math.pi)
        : 0.0;
    dur.ivmeEkle(i / 50, sarsinti + 0.02 * (rastgele.nextDouble() * 2 - 1));
  }
  kontrol(dur.toplam == 0, 'Dururken adım: ${dur.toplam}');

  final yon = AdimAlgilayici();
  yon.yonEkle(0, 359);
  yon.yonEkle(0.1, 1);
  kontrol(yon.donus!.abs() < 1e-6, '360 derece sarmalı');
  yon.yonEkle(1, 90);
  kontrol((yon.donus! - 90).abs() < 1e-6, 'Eski yön pencereden çıkar');
  yon.yonEkle(1.1, null);
  kontrol(yon.donus == null, 'Yön okunamazsa null');

  print('Anında adım algılama ve sayaç düzeltmesi kontrolleri geçti.');
}
