import 'dart:math' as math;

import 'graf.dart';
import 'konum.dart';
import 'rota.dart';

typedef KonumDurumu = ({
  Nokta tahminiKonum,
  Nokta eslenenKonum,
  double ilerleme,
  double kalanMesafe,
  double? planYonu,
  double sapmaMesafesi,
  bool sapmaOlayi,
  double guvenYaricapi,
});

typedef _Kenar = ({
  Nokta baslangic,
  double dx,
  double dy,
  double uzunluk,
  double birikim,
  double yon,
});

typedef _Esleme = ({
  Nokta konum,
  double ilerleme,
  double uzaklikKaresi,
  double? kenarYonu,
});

/// Geçerli kat parçasında çalışır. Koordinatlar piksel, mesafeler metredir.
class KonumMotoru {
  KonumMotoru({
    required RotaParcasi parca,
    required double pikselMetre,
    double? dikeyPikselMetre,
    required Nokta baslangic,
    double sonrakiMesafe = 0,
    int oncekiAdimSayisi = 0,
  }) : _pikselMetre = pikselMetre,
       _dikeyPikselMetre = dikeyPikselMetre ?? pikselMetre,
       _sonrakiMesafe = sonrakiMesafe {
    if (!pikselMetre.isFinite || pikselMetre <= 0) {
      throw ArgumentError.value(pikselMetre, 'pikselMetre');
    }
    if (!_dikeyPikselMetre.isFinite || _dikeyPikselMetre <= 0) {
      throw ArgumentError.value(dikeyPikselMetre, 'dikeyPikselMetre');
    }
    if (!sonrakiMesafe.isFinite || sonrakiMesafe < 0) {
      throw ArgumentError.value(sonrakiMesafe, 'sonrakiMesafe');
    }
    if (parca.noktalar.isEmpty || !parca.noktalar.every(_gecerliNokta)) {
      throw ArgumentError('Rota parçası sonlu en az bir nokta içermeli.');
    }
    _ilkNokta = _metreyeCevir(parca.noktalar.first);
    for (var i = 1; i < parca.noktalar.length; i++) {
      final ilk = _metreyeCevir(parca.noktalar[i - 1]);
      final son = _metreyeCevir(parca.noktalar[i]);
      final dx = son.x - ilk.x;
      final dy = son.y - ilk.y;
      final uzunluk = math.sqrt(dx * dx + dy * dy);
      if (uzunluk == 0) continue;
      _kenarlar.add((
        baslangic: ilk,
        dx: dx,
        dy: dy,
        uzunluk: uzunluk,
        birikim: _parcaUzunlugu,
        yon: (math.atan2(dx, -dy) * (180 / math.pi)) % 360,
      ));
      _parcaUzunlugu += uzunluk;
    }
    _konumuKur(baslangic, oncekiAdimSayisi);
  }

  static const _sapmaEsigi = 4.0;
  static const _sapmaGuncellemeSayisi = 3;
  static const _yonToleransi = 25.0;
  static const _qrGuvenYaricapi = 0.5;
  static const _adimBasinaBelirsizlik = 0.1;
  static const _azamiAdimSicramasiMetre = 1.2;
  static const _snapYariCapiMetre = 3.0;
  static const _ileriIzinMetre = 0.35;

  final double _pikselMetre;
  final double _dikeyPikselMetre;
  final double _sonrakiMesafe;
  final _kenarlar = <_Kenar>[];
  late final Nokta _ilkNokta;
  double _parcaUzunlugu = 0;
  int _adimSayisi = 0;
  int _ardisikSapma = 0;
  late KonumDurumu _durum;
  double? _eslenenKenarYonu;

  KonumDurumu get durum => _durum;

  /// Geçerli katın rotasını korur ve yeni QR konumundan odometriyi başlatır.
  KonumDurumu qrIleBaslat(Nokta konum) => _konumuKur(konum, 0);

  KonumDurumu _konumuKur(Nokta konum, int adimSayisi) {
    if (!_gecerliNokta(konum)) throw ArgumentError.value(konum, 'konum');
    final esleme = _esle(_metreyeCevir(konum), 0);
    _eslenenKenarYonu = esleme.kenarYonu;
    _adimSayisi = adimSayisi;
    _ardisikSapma = 0;
    return _durum = _durumOlustur(konum, esleme, null, false);
  }

  /// Bir adımı raster yukarısından saat yönünde verilen açıyla işler.
  KonumDurumu adimEkle({required double adimMetre, required double planYonu}) {
    if (!adimMetre.isFinite || adimMetre <= 0) {
      throw ArgumentError.value(adimMetre, 'adimMetre');
    }
    if (!planYonu.isFinite) throw ArgumentError.value(planYonu, 'planYonu');
    final yon = planYonu % 360;
    final mesafe = adimMetre * _pikselMetre;
    // İzdüşümü odometriye geri beslemek ardışık sapmayı gizleyebilir.
    final onceki = _durum.tahminiKonum;
    var tahmin = adimIlerle(
      onceki,
      mesafe,
      yon,
      dikeyPikselMesafe: adimMetre * _dikeyPikselMetre,
    );
    if (!_gecerliNokta(tahmin))
      throw ArgumentError.value(adimMetre, 'adimMetre');

    // Rota geometrisinden fiziksel olarak uzaklaşan kestirimleri haritaya
    // sıçratma; tek adımın güvenli mesafe sınırında tut.
    final oncekiMetre = _metreyeCevir(onceki);
    var tahminMetre = _metreyeCevir(tahmin);
    final gercekAdim = math.sqrt(_uzaklikKaresi(oncekiMetre, tahminMetre));
    if (gercekAdim > _azamiAdimSicramasiMetre) {
      final oran = _azamiAdimSicramasiMetre / gercekAdim;
      tahminMetre = (
        x: oncekiMetre.x + (tahminMetre.x - oncekiMetre.x) * oran,
        y: oncekiMetre.y + (tahminMetre.y - oncekiMetre.y) * oran,
      );
      tahmin = (
        x: tahminMetre.x * _pikselMetre,
        y: tahminMetre.y * _dikeyPikselMetre,
      );
    }
    final esleme = _esle(tahminMetre, _durum.ilerleme, mesafe);
    if (math.sqrt(esleme.uzaklikKaresi) > _snapYariCapiMetre) {
      _adimSayisi++;
      final sapti = math.sqrt(esleme.uzaklikKaresi) > _sapmaEsigi;
      _ardisikSapma = sapti ? _ardisikSapma + 1 : 0;
      return _durum = _durumOlustur(
        tahmin,
        (
          konum: _metreyeCevir(_durum.eslenenKonum),
          ilerleme: _durum.ilerleme,
          uzaklikKaresi: esleme.uzaklikKaresi,
          kenarYonu: _eslenenKenarYonu,
        ),
        yonHizala(yon),
        _ardisikSapma == _sapmaGuncellemeSayisi,
      );
    }
    final sapti = math.sqrt(esleme.uzaklikKaresi) > _sapmaEsigi;
    _ardisikSapma = sapti ? _ardisikSapma + 1 : 0;
    _adimSayisi++;

    _eslenenKenarYonu = esleme.kenarYonu;
    return _durum = _durumOlustur(
      tahmin,
      esleme,
      yonHizala(yon),
      _ardisikSapma == _sapmaGuncellemeSayisi,
    );
  }

  double yonHizala(double planYonu) {
    final yon = planYonu % 360;
    final kenarYonu = _eslenenKenarYonu;
    final fark = kenarYonu == null
        ? 180.0
        : ((yon - kenarYonu + 180) % 360 - 180).abs();
    return fark <= _yonToleransi ? kenarYonu ?? yon : yon;
  }

  Nokta _metreyeCevir(Nokta piksel) =>
      (x: piksel.x / _pikselMetre, y: piksel.y / _dikeyPikselMetre);

  _Esleme _esle(
    Nokta konum,
    double oncekiIlerleme, [
    double ileriSinir = double.infinity,
  ]) {
    if (_kenarlar.isEmpty) {
      return (
        konum: _ilkNokta,
        ilerleme: 0.0,
        uzaklikKaresi: _uzaklikKaresi(konum, _ilkNokta),
        kenarYonu: null,
      );
    }
    _Esleme? enYakin;
    for (final kenar in _kenarlar) {
      final dx = konum.x - kenar.baslangic.x;
      final dy = konum.y - kenar.baslangic.y;
      final oran =
          ((dx * kenar.dx + dy * kenar.dy) / (kenar.uzunluk * kenar.uzunluk))
              .clamp(0.0, 1.0)
              .toDouble();
      final izdusum = (
        x: kenar.baslangic.x + oran * kenar.dx,
        y: kenar.baslangic.y + oran * kenar.dy,
      );
      final uzaklik = _uzaklikKaresi(konum, izdusum);
      final ilerleme = kenar.birikim + oran * kenar.uzunluk;
      if (ilerleme < oncekiIlerleme - 0.05 ||
          ilerleme > oncekiIlerleme + ileriSinir + _ileriIzinMetre) {
        continue;
      }
      if (enYakin == null ||
          uzaklik < enYakin.uzaklikKaresi ||
          (uzaklik == enYakin.uzaklikKaresi &&
              (ilerleme - oncekiIlerleme).abs() <
                  (enYakin.ilerleme - oncekiIlerleme).abs())) {
        enYakin = (
          konum: izdusum,
          ilerleme: ilerleme,
          uzaklikKaresi: uzaklik,
          kenarYonu: kenar.yon,
        );
      }
    }
    // Geri yürüyüşte hiçbir kenar ilerleme sınırına uymayabilir. Son eşlemeyi
    // koru; uzaklık büyürse sapma ve yeniden rota akışı devreye girer.
    return enYakin ??
        (
          konum: _metreyeCevir(_durum.eslenenKonum),
          ilerleme: _durum.ilerleme,
          uzaklikKaresi: _uzaklikKaresi(
            konum,
            _metreyeCevir(_durum.eslenenKonum),
          ),
          kenarYonu: _eslenenKenarYonu,
        );
  }

  KonumDurumu _durumOlustur(
    Nokta tahmin,
    _Esleme esleme,
    double? yon,
    bool sapmaOlayi,
  ) {
    return (
      tahminiKonum: tahmin,
      eslenenKonum: (
        x: esleme.konum.x * _pikselMetre,
        y: esleme.konum.y * _dikeyPikselMetre,
      ),
      ilerleme: esleme.ilerleme,
      kalanMesafe: (_parcaUzunlugu - esleme.ilerleme) + _sonrakiMesafe,
      planYonu: yon,
      sapmaMesafesi: math.sqrt(esleme.uzaklikKaresi),
      sapmaOlayi: sapmaOlayi,
      guvenYaricapi: _qrGuvenYaricapi + _adimSayisi * _adimBasinaBelirsizlik,
    );
  }
}

bool _gecerliNokta(Nokta nokta) => nokta.x.isFinite && nokta.y.isFinite;

double _uzaklikKaresi(Nokta a, Nokta b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return dx * dx + dy * dy;
}
