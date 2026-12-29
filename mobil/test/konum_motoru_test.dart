import '../lib/graf.dart';
import '../lib/konum_motoru.dart';

Nokta nokta(double x, double y) => (x: x, y: y);

void kontrol(bool kosul, String senaryo) {
  if (!kosul) throw StateError(senaryo);
}

void yakin(double gercek, double beklenen, String senaryo) {
  kontrol(
    (gercek - beklenen).abs() < 1e-8,
    '$senaryo: beklenen $beklenen, gelen $gercek',
  );
}

KonumMotoru duzMotor({double sonrakiMesafe = 0}) => KonumMotoru(
  parca: (katId: 'zemin', noktalar: [nokta(0, 100), nokta(200, 100)]),
  pikselMetre: 10,
  baslangic: nokta(0, 100),
  sonrakiMesafe: sonrakiMesafe,
);

KonumDurumu yuru(KonumMotoru motor, double yon, [int adet = 1]) {
  for (var i = 0; i < adet; i++) {
    motor.adimEkle(adimMetre: 1, planYonu: yon);
  }
  return motor.durum;
}

void main() {
  final duz = duzMotor(sonrakiMesafe: 8);
  final ilkGuven = duz.durum.guvenYaricapi;
  final duzSonuc = yuru(duz, 90, 5);
  yakin(duzSonuc.eslenenKonum.x, 50, 'Düz koridor konumu');
  yakin(duzSonuc.ilerleme, 5, 'Düz koridor ilerleme');
  yakin(duzSonuc.kalanMesafe, 23, 'Kalan katlar dahil mesafe');
  kontrol(
    duzSonuc.guvenYaricapi > ilkGuven,
    'Yürürken güven yarıçapı büyümeli',
  );
  duz.qrIleBaslat(nokta(60, 100));
  yakin(duz.durum.ilerleme, 6, 'QR düzeltmesi sonrası ilerleme');
  yakin(duz.durum.guvenYaricapi, ilkGuven, 'QR güven yarıçapını sıfırlar');

  final donus = KonumMotoru(
    parca: (
      katId: 'zemin',
      noktalar: [nokta(0, 100), nokta(50, 100), nokta(50, 0)],
    ),
    pikselMetre: 10,
    baslangic: nokta(0, 100),
  );
  yuru(donus, 90, 5);
  final donusSonucu = yuru(donus, 0, 3);
  yakin(donusSonucu.eslenenKonum.y, 70, 'L dönüş konumu');
  yakin(donusSonucu.ilerleme, 8, 'L dönüş ilerleme');
  yakin(donusSonucu.kalanMesafe, 7, 'L dönüş kalan mesafe');
  yakin(donusSonucu.planYonu!, 0, 'L dönüş çıkış yönü');

  final ikiOlcek = KonumMotoru(
    parca: (
      katId: 'kat_3',
      noktalar: [nokta(0, 120), nokta(50, 120), nokta(50, 0)],
    ),
    pikselMetre: 10,
    dikeyPikselMetre: 30,
    baslangic: nokta(0, 120),
  );
  yakin(yuru(ikiOlcek, 90, 5).tahminiKonum.x, 50, 'Yatay ölçek');
  final dikeyAdim = yuru(ikiOlcek, 0);
  yakin(dikeyAdim.tahminiKonum.y, 90, 'Dikey ölçek');
  yakin(dikeyAdim.ilerleme, 6, 'İki eksende metre ilerlemesi');
  yakin(dikeyAdim.kalanMesafe, 3, 'Dikey rota kalan mesafesi');
  yakin(yuru(ikiOlcek, 90).sapmaMesafesi, 1, 'Metre cinsinden sapma');

  final sapma = duzMotor();
  final sinir = yuru(sapma, 0, 4);
  yakin(sinir.sapmaMesafesi, 4, 'Tam eşik');
  kontrol(!sinir.sapmaOlayi, 'Tam eşik sapma üretmemeli');
  kontrol(!yuru(sapma, 0, 2).sapmaOlayi, 'İki güncelleme yeterli değil');
  kontrol(yuru(sapma, 0).sapmaOlayi, 'Üçüncü güncelleme sapma üretmeli');
  kontrol(!yuru(sapma, 0).sapmaOlayi, 'Aynı sapmada olay tekrarlanmamalı');
  yuru(sapma, 180, 8);
  kontrol(
    yuru(sapma, 0, 7).sapmaOlayi,
    'Rotaya dönünce sayaç yeniden kurulmalı',
  );

  final gurultu = duzMotor();
  yakin(yuru(gurultu, 65).planYonu!, 90, '25° sınırında yön hizalama');
  yakin(yuru(gurultu, 116).planYonu!, 116, '26° farkta ham yön korunur');
  final kuzey = KonumMotoru(
    parca: (katId: 'zemin', noktalar: [nokta(20, 100), nokta(20, 0)]),
    pikselMetre: 10,
    baslangic: nokta(20, 100),
  );
  yakin(yuru(kuzey, 355).planYonu!, 0, '360° sarmalında yön hizalama');

  final sicrama = duzMotor();
  final guvenliKonum = sicrama.durum.eslenenKonum;
  final sicramaSonucu = sicrama.adimEkle(adimMetre: 4, planYonu: 0);
  yakin(
    sicramaSonucu.eslenenKonum.x,
    guvenliKonum.x,
    'Uzak paralel kenara atlamayı engelle',
  );
  yakin(
    sicramaSonucu.eslenenKonum.y,
    guvenliKonum.y,
    'Uzak rota dışı kestirimi sabitle',
  );

  final geri = duzMotor();
  yuru(geri, 90, 5);
  final geriSonuc = yuru(geri, 270);
  yakin(geriSonuc.eslenenKonum.x, 50, 'Geri adımda son eşleme korunur');
  yakin(geriSonuc.tahminiKonum.x, 40, 'Geri adımda ham konum ilerler');
  yakin(yuru(geri, 90, 2).eslenenKonum.x, 60, 'İleri dönünce takip sürer');
  yuru(geri, 270, 4);
  kontrol(!yuru(geri, 270, 2).sapmaOlayi, 'Geri yürüyüşte iki güncelleme');
  kontrol(yuru(geri, 270).sapmaOlayi, 'Geri yürüyüş yeniden rota üretmeli');

  final tekNokta = KonumMotoru(
    parca: (katId: 'zemin', noktalar: [nokta(0, 0), nokta(0, 0)]),
    pikselMetre: 10,
    baslangic: nokta(0, 0),
  );
  final tekSonuc = yuru(tekNokta, 90);
  yakin(tekSonuc.kalanMesafe, 0, 'Tek noktalı rota');
  yakin(tekSonuc.sapmaMesafesi, 1, 'Tek noktaya uzaklık');

  print('Düz koridor, L dönüş, sapma, yön gürültüsü ve QR kontrolleri geçti.');
}
