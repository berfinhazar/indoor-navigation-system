import 'dart:io';
import 'dart:math' as math;

import '../lib/graf.dart';
import '../lib/konum.dart';
import '../lib/navigasyon_durumu.dart';

void kontrol(bool kosul, String senaryo) {
  if (!kosul) throw StateError(senaryo);
}

void katParcasiniYuru(NavigasyonDurumu nav) {
  final parca = nav.rota!.parcalar.first;
  final olcek = nav.graf.katlar[parca.katId]!.pikselMetre!;
  for (var i = 1; i < parca.noktalar.length; i++) {
    final ilk = parca.noktalar[i - 1];
    final son = parca.noktalar[i];
    final yon = math.atan2(son.x - ilk.x, ilk.y - son.y) * 180 / math.pi;
    final mesafe = noktaMesafesi(ilk, son) / olcek;
    final adimlar = (mesafe / 0.5).ceil();
    for (var j = 0; j < adimlar; j++) {
      nav.adimEkle(mesafe / adimlar, yon);
    }
  }
}

void main() {
  final veri = Platform.script.resolve('../../veriler/pilot/ek_bina.json');
  final graf = Graf.jsonOku(File.fromUri(veri).readAsStringSync());
  final nav = NavigasyonDurumu(graf);
  final zemin = graf.baslangiclar['zemin_demo']!;
  final birinci = graf.baslangiclar['kat_1_demo']!;
  final ikinci = graf.baslangiclar['kat_2_demo']!;
  final bati = graf.hedefler['zemin_bati']!;
  final ustOda = graf.hedefler['oda_h_7210']!;

  nav.hedefSec(ustOda);
  kontrol(
    nav.rota == null && nav.hedef == ustOda,
    'QR öncesi hedef saklanmalı',
  );
  nav.qrKonumu(zemin);
  kontrol(nav.rota?.parcalar.length == 3, 'Üç katlı rota bulunmalı');
  kontrol(nav.talimat?.metin == 'Sola dönün.', 'İlk dönüş gösterilmeli');
  kontrol((nav.talimat!.mesafe - 4).abs() < 1e-8, 'Dönüş mesafesi');
  katParcasiniYuru(nav);
  kontrol(nav.beklenenKat == 'kat_1', 'İlk kat QR kodu beklenmeli');
  kontrol(nav.talimat!.metin.contains('QR'), 'Kat geçişi QR talimatı');
  kontrol(!nav.qrKonumu(ikinci), 'Yanlış kat QR kodu reddedilmeli');
  kontrol(
    nav.hedef == ustOda && nav.konumKati == 'zemin_kat',
    'Hedef ve kat korunmalı',
  );
  kontrol(nav.qrKonumu(birinci), 'Birinci kat QR kodu kabul edilmeli');
  kontrol(nav.rota!.parcalar.length == 2, 'Rotanın birinci kattan kalanı');
  katParcasiniYuru(nav);
  kontrol(nav.beklenenKat == 'kat_2', 'İkinci kat QR kodu beklenmeli');
  nav.qrKonumu(ikinci);
  katParcasiniYuru(nav);
  kontrol(nav.vardi && nav.kalan == 0, 'Son katta varış');
  nav.qrKonumu(ikinci);
  kontrol(
    nav.hedef == ustOda && !nav.vardi && nav.kalan! > 0,
    'QR düzeltmesinde hedef korunmalı',
  );

  nav.hedefSec(graf.odalar['oda_g_6102']!);
  kontrol(
    nav.rota == null && nav.mesaj!.contains('kayıtlı değil'),
    'Bağlantısız oda örneği',
  );

  final sapma = NavigasyonDurumu(graf);
  sapma.gunluk.baslat();
  sapma.qrKonumu(zemin);
  sapma.hedefSec(bati);
  sapma.yonuOkunamayanAdimlar(2, 2);
  for (var i = 0; i < 4; i++) {
    sapma.adimEkle(1, 90);
  }
  for (var i = 0; i < 3; i++) {
    sapma.adimEkle(1, 0);
  }
  kontrol(
    sapma.rota!.yol.first == 'gecici_konum',
    'Sapmada yeni rota kurulmalı',
  );
  kontrol(sapma.hedef == bati, 'Yeniden rotada hedef korunmalı');
  kontrol(
    sapma.guvenYaricapi > 0.5,
    'QR olmadan güven yarıçapı sıfırlanmamalı',
  );
  kontrol(!graf.dugumler.containsKey('gecici_konum'), 'Ana graf değişmemeli');
  final kayit = sapma.gunluk.csv();
  final sapmaSatiri = kayit.indexOf(',sapma,');
  final yenidenRotaSatiri = kayit.indexOf(',yeniden_rota,');
  kontrol(
    sapmaSatiri >= 0 && yenidenRotaSatiri > sapmaSatiri,
    'Sapma ve yeniden rota sırasıyla yazılmalı',
  );
  kontrol(
    kayit.contains(',yon_eksik,zemin_kat,zemin_bati,2,2,'),
    'Yönü bilinmeyen adımlar ayrı yazılmalı',
  );

  final hibrit = Graf.jsonOku(
    File.fromUri(
      Platform.script.resolve('veri/hibrit_graf.json'),
    ).readAsStringSync(),
  );
  final olceksiz = NavigasyonDurumu(hibrit);
  olceksiz.qrKonumu(hibrit.baslangiclar['kat_3:anchor_qr_test']!);
  olceksiz.hedefSec(hibrit.hedefler['etiket:kat_3:oda_test']!);
  kontrol(
    olceksiz.rota != null && olceksiz.kalan == null,
    'Ölçeksiz katta rota kurulmalı ve metre gizlenmeli',
  );
  final konum = olceksiz.konum;
  olceksiz.adimEkle(1, 90);
  kontrol(olceksiz.konum == konum, 'Ölçeksiz adım sahte konum üretmemeli');

  print(
    'Arama hedefi, dönüş, kat QR geçişi, varış ve yeniden rota kontrolleri geçti.',
  );
}
