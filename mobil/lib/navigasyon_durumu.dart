import 'dart:math' as math;

import 'graf.dart';
import 'konum.dart';
import 'konum_motoru.dart';
import 'rota.dart';

typedef Talimat = ({String metin, double mesafe});

class NavigasyonDurumu {
  NavigasyonDurumu(this.graf);

  final Graf graf;
  Oda? hedef;
  Baslangic? referans;
  Rota? rota;
  KonumMotoru? _motor;
  Nokta? _tahmin;
  double? yon;
  String? mesaj;
  bool vardi = false;
  String? beklenenKat;
  List<Talimat> _talimatlar = [];
  int _adimSayisi = 0;
  double _parcaMesafesi = 0;

  String? get konumKati =>
      referans == null ? null : graf.dugumler[referans!.dugumId]!.katId;
  Nokta? get konum => _motor?.durum.eslenenKonum ?? _tahmin;
  double? get kalan => vardi ? 0 : _motor?.durum.kalanMesafe;
  double get ilerleme => _motor?.durum.ilerleme ?? 0;
  double get guvenYaricapi =>
      _motor?.durum.guvenYaricapi ?? 0.5 + _adimSayisi * 0.1;

  Talimat? get talimat {
    if (rota == null || vardi) return null;
    for (final talimat in _talimatlar) {
      if (talimat.mesafe > ilerleme + 0.5) {
        return (metin: talimat.metin, mesafe: talimat.mesafe - ilerleme);
      }
    }
    final sonraki = rota!.parcalar.length > 1 ? rota!.parcalar[1] : null;
    final metin = sonraki == null
        ? 'Hedefe ilerleyin'
        : (beklenenKat == null
              ? _geciseIlerle()
              : _gecisTalimat(sonraki.katId));
    return (metin: metin, mesafe: math.max(0, _parcaMesafesi - ilerleme));
  }

  String _geciseIlerle() => rota!.gecisTurleri.first == 'stairs'
      ? 'Merdivene ilerleyin'
      : 'Asansöre ilerleyin';

  String _gecisTalimat(String katId) {
    final kat = graf.katlar[katId]!.ad;
    final arac = rota!.gecisTurleri.first == 'stairs'
        ? 'Merdivenle'
        : 'Asansörle';
    final yon = kat.toLowerCase().endsWith('kat') ? '${kat}a' : '$kat kata';
    return '$arac $yon geçin ve oradaki QR kodunu okutun';
  }

  void hedefSec(Oda oda) {
    hedef = oda;
    _rotayiSil();
    if (!oda.rotalanabilir) {
      mesaj =
          'Bu oda planda gösterilebilir. Kapısına giden rota henüz kayıtlı değil.';
      return;
    }
    if (referans == null) {
      mesaj = 'Başlangıcı belirlemek için kat QR kodunu okutun.';
      return;
    }
    final dugum = graf.dugumler[referans!.dugumId]!;
    if (noktaMesafesi(dugum.konum, _tahmin!) <= 1e-6) {
      _referanstanRota();
    } else {
      _konumdanRota();
    }
  }

  bool qrKonumu(Baslangic yeni) {
    final dugum = graf.dugumler[yeni.dugumId]!;
    if (beklenenKat != null && dugum.katId != beklenenKat) {
      mesaj =
          '${graf.katlar[beklenenKat]!.ad} QR kodunu okutun. Hedef korundu.';
      return false;
    }
    referans = yeni;
    _tahmin = dugum.konum;
    _adimSayisi = 0;
    yon = yeni.yon + graf.kuzeyOfseti;
    _rotayiSil();
    if (hedef?.rotalanabilir == true) _referanstanRota();
    return true;
  }

  void hedefiTemizle() {
    hedef = null;
    _rotayiSil();
  }

  void yonGuncelle(double? planYonu) {
    yon = planYonu == null ? null : _motor?.yonHizala(planYonu) ?? planYonu;
  }

  void adimEkle(double metre, double planYonu) {
    if (_tahmin == null || vardi || beklenenKat != null) return;
    _adimSayisi++;
    final motor = _motor;
    if (motor == null) {
      _tahmin = adimIlerle(
        _tahmin!,
        metre * graf.katlar[konumKati]!.pikselMetre,
        planYonu,
      );
      yon = planYonu;
      return;
    }
    final sonuc = motor.adimEkle(adimMetre: metre, planYonu: planYonu);
    _tahmin = sonuc.tahminiKonum;
    yon = sonuc.planYonu;
    if (sonuc.sapmaOlayi) {
      if (_konumdanRota()) {
        if (!vardi) mesaj = 'Sapma algılandı. Rota güncellendi.';
      } else {
        mesaj = 'Sapma algılandı. Konumu düzeltmek için QR okutun.';
      }
      return;
    }
    _bitiseBak();
  }

  void _referanstanRota() {
    try {
      _rotayiKur(rotaHesapla(graf, referans!.id, hedef!.id));
    } on RotaHatasi catch (hata) {
      mesaj = hata.mesaj;
    }
  }

  bool _konumdanRota() {
    _rotayiSil();
    final kat = graf.katlar[konumKati]!;
    final konum = _tahmin!;
    ({Kenar kenar, Nokta nokta, double oran})? enYakin;
    var yakinlik = 4 * kat.pikselMetre;
    for (final kenar in graf.kenarlar) {
      if (kenar.tur != 'corridor' ||
          (kenar.durum != 'verified_walkable' &&
              !(graf.demo && kenar.durum == 'pilot_candidate'))) {
        continue;
      }
      final a = graf.dugumler[kenar.kaynak]!;
      final b = graf.dugumler[kenar.hedef]!;
      if (a.katId != kat.id || b.katId != kat.id) continue;
      final dx = b.konum.x - a.konum.x;
      final dy = b.konum.y - a.konum.y;
      final uzunlukKaresi = dx * dx + dy * dy;
      if (uzunlukKaresi == 0) continue;
      final oran =
          (((konum.x - a.konum.x) * dx + (konum.y - a.konum.y) * dy) /
                  uzunlukKaresi)
              .clamp(0.0, 1.0);
      final nokta = (x: a.konum.x + oran * dx, y: a.konum.y + oran * dy);
      final uzaklik = noktaMesafesi(konum, nokta);
      if (uzaklik <= yakinlik && (enYakin == null || uzaklik < yakinlik)) {
        yakinlik = uzaklik;
        enYakin = (kenar: kenar, nokta: nokta, oran: oran);
      }
    }
    if (enYakin == null) {
      mesaj = 'Yakında bağlantılı bir koridor bulunamadı. QR okutun.';
      return false;
    }

    var id = 'gecici_konum';
    while (graf.dugumler.containsKey(id) || graf.baslangiclar.containsKey(id)) {
      id += '_';
    }
    final kenar = enYakin.kenar;
    final yeniGraf = graf.geciciBaslangicEkle(
      (id: id, ad: 'Tahmini konum', dugumId: id, yon: 0),
      (id: id, katId: kat.id, konum: enYakin.nokta, tur: 'corridor'),
      [
        (
          kaynak: id,
          hedef: kenar.kaynak,
          agirlik: kenar.agirlik * enYakin.oran,
          tur: kenar.tur,
          durum: kenar.durum,
        ),
        (
          kaynak: id,
          hedef: kenar.hedef,
          agirlik: kenar.agirlik * (1 - enYakin.oran),
          tur: kenar.tur,
          durum: kenar.durum,
        ),
      ],
    );
    try {
      _rotayiKur(rotaHesapla(yeniGraf, id, hedef!.id));
      return true;
    } on RotaHatasi catch (hata) {
      mesaj = hata.mesaj;
      return false;
    }
  }

  void _rotayiKur(Rota sonuc) {
    final parca = sonuc.parcalar.first;
    final noktalar = parca.noktalar;
    final olcek = graf.katlar[parca.katId]!.pikselMetre;
    rota = sonuc;
    final sonrakiMesafe = math.max(0.0, sonuc.mesafe - sonuc.ilkKatAgirligi);
    _motor = KonumMotoru(
      parca: parca,
      pikselMetre: olcek,
      baslangic: _tahmin!,
      sonrakiMesafe: sonrakiMesafe,
      oncekiAdimSayisi: _adimSayisi,
    );
    _parcaMesafesi = 0;
    _talimatlar = [];
    for (var i = 1; i < noktalar.length; i++) {
      _parcaMesafesi += noktaMesafesi(noktalar[i - 1], noktalar[i]) / olcek;
      if (i + 1 < noktalar.length) {
        final metin = donusTalimat(
          noktalar[i - 1],
          noktalar[i],
          noktalar[i + 1],
        );
        if (metin != null)
          _talimatlar.add((metin: metin, mesafe: _parcaMesafesi));
      }
    }
    _bitiseBak();
  }

  void _bitiseBak() {
    final parcalar = rota!.parcalar;
    final parca = parcalar.first;
    final olcek = graf.katlar[parca.katId]!.pikselMetre;
    if (_parcaMesafesi - ilerleme > 1.2 ||
        noktaMesafesi(_tahmin!, parca.noktalar.last) / olcek > 1.2) {
      return;
    }
    if (parcalar.length > 1) {
      beklenenKat = parcalar[1].katId;
    } else {
      vardi = true;
      mesaj = '${hedef!.ad} hedefine vardınız.';
    }
  }

  void _rotayiSil() {
    rota = null;
    _motor = null;
    _talimatlar = [];
    beklenenKat = null;
    vardi = false;
    mesaj = null;
  }
}
