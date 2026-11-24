import '../lib/saha_gunlugu.dart';

void main() {
  final gunluk = SahaGunlugu(saat: () => DateTime.utc(2026, 11, 24, 10));
  gunluk.ekle(SahaOlayi.adim);
  assert(gunluk.olaySayisi == 0);
  gunluk.baslat();
  gunluk.ekle(
    SahaOlayi.adim,
    kat: 'kat_1',
    hedef: 'Oda "A", Türkçe',
    adimNo: 7,
    adimArtisi: 1,
    hamYon: 90,
    tahmin: (x: 10, y: 20),
    eslenen: (x: 11, y: 21),
    guven: 0.6,
  );
  gunluk.durdur();
  gunluk.ekle(SahaOlayi.sapma);
  assert(gunluk.olaySayisi == 3);
  final csv = gunluk.csv();
  assert(csv.startsWith('\uFEFFzaman_utc,olay,kat,hedef'));
  assert(
    csv.contains(
      '2026-11-24T10:00:00.000Z,adim,kat_1,"Oda ""A"", Türkçe",'
      '7,1,90.00,10.00,20.00,11.00,21.00,0.60,,',
    ),
  );
  assert(csv.split('\r\n').length == 5);
  gunluk.temizle();
  assert(gunluk.olaySayisi == 0 && !gunluk.acik);
  print('Saha günlüğü ve CSV alan kontrolleri geçti.');
}
