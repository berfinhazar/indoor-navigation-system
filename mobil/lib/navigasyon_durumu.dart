import 'dart:math' as math;

import 'graf.dart';
import 'konum.dart';
import 'konum_motoru.dart';
import 'rota.dart';
import 'saha_gunlugu.dart';

typedef Talimat = ({String metin, double mesafe});

class NavigasyonDurumu {
  NavigasyonDurumu(this.graf, {SahaGunlugu? gunluk})
    : gunluk = gunluk ?? SahaGunlugu();

  final Graf graf;
  final SahaGunlugu gunluk;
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

  void _olay(
    SahaOlayi olay, {
    int? adimNo,
    int? adimArtisi,
    double? hamYon,
    double? sapma,
  }) {
    gunluk.ekle(
      olay,
      kat: konumKati,
      hedef: hedef?.id,
      adimNo: adimNo,
      adimArtisi: adimArtisi,
      hamYon: hamYon,
      tahmin: _tahmin,
      eslenen: _motor?.durum.eslenenKonum,
      guven: _tahmin == null ? null : guvenYaricapi,
      sapma: sapma,
      beklenenKat: beklenenKat,
    );
  }

  String? get konumKati =>
      referans == null ? null : graf.dugumler[referans!.dugumId]!.katId;
  Nokta? get konum => _motor?.durum.eslenenKonum ?? _tahmin;
  bool get katOlcekli => graf.katlar[konumKati]?.pikselMetre != null;
  bool get rotaOlcekli => rota?.mesafe != null;
  double? get kalan => vardi
      ? 0
      : rotaOlcekli
      ? _motor?.durum.kalanMesafe
      : null;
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
      _olay(_konumdanRota() ? SahaOlayi.rota : SahaOlayi.rotaBulunamadi);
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
    _olay(SahaOlayi.qr, adimNo: 0, hamYon: yon);
    if (hedef?.rotalanabilir == true) _referanstanRota();
    return true;
  }

  void hedefiTemizle() {
    hedef = null;
    _rotayiSil();
  }

  /// Kullanıcı varışı doğruladığında rotayı tamamlar.
  void varisiOnayla() {
    if (rota == null || vardi) return;
    vardi = true;
    mesaj = 'Varış noktasına ulaştınız.';
    _olay(SahaOlayi.varis);
  }

  void yonGuncelle(double? planYonu) {
    yon = planYonu == null ? null : _motor?.yonHizala(planYonu) ?? planYonu;
  }

  /// iPhone sayacının bildirimi. Günlükte aynı adim_no taşıyan adım satırıyla
  /// zaman farkı, anında algılamanın kazandırdığı süreyi gösterir.
  void sayacBildirimi(int toplam, int artis) {
    if (_tahmin == null || vardi || beklenenKat != null) return;
    _olay(SahaOlayi.sayac, adimNo: toplam, adimArtisi: artis);
  }

  void yonuOkunamayanAdimlar(int toplam, int artis) {
    if (_tahmin == null || vardi || beklenenKat != null) return;
    _olay(SahaOlayi.yonEksik, adimNo: toplam, adimArtisi: artis);
  }

  void adimEkle(double metre, double planYonu, {int? adimNo}) {
    if (_tahmin == null || vardi || beklenenKat != null || !katOlcekli) return;
    _adimSayisi++;
    final motor = _motor;
    if (motor == null) {
      final kat = graf.katlar[konumKati]!;
      _tahmin = adimIlerle(
        _tahmin!,
        metre * kat.pikselMetre!,
        planYonu,
        dikeyPikselMesafe: metre * kat.dikeyPikselMetre!,
      );
      yon = planYonu;
      _olay(SahaOlayi.adim, adimNo: adimNo, adimArtisi: 1, hamYon: planYonu);
      return;
    }
    final sonuc = motor.adimEkle(adimMetre: metre, planYonu: planYonu);
    _tahmin = sonuc.tahminiKonum;
    yon = sonuc.planYonu;
    _olay(
      SahaOlayi.adim,
      adimNo: adimNo,
      adimArtisi: 1,
      hamYon: planYonu,
      sapma: sonuc.sapmaMesafesi,
    );
    if (sonuc.sapmaOlayi) {
      _olay(
        SahaOlayi.sapma,
        adimNo: adimNo,
        hamYon: planYonu,
        sapma: sonuc.sapmaMesafesi,
      );
      if (_konumdanRota()) {
        _olay(SahaOlayi.yenidenRota, adimNo: adimNo, hamYon: planYonu);
        if (!vardi) mesaj = 'Sapma algılandı. Rota güncellendi.';
      } else {
        _olay(SahaOlayi.rotaBulunamadi, adimNo: adimNo, hamYon: planYonu);
        mesaj = 'Sapma algılandı. Konumu düzeltmek için QR okutun.';
      }
      return;
    }
    _bitiseBak(adimNo: adimNo);
  }

  void _referanstanRota() {
    try {
      _rotayiKur(rotaHesapla(graf, referans!.id, hedef!.id));
      _olay(SahaOlayi.rota);
    } on RotaHatasi catch (hata) {
      mesaj = hata.mesaj;
      _olay(SahaOlayi.rotaBulunamadi);
    }
  }

  bool _konumdanRota() {
    _rotayiSil();
    final kat = graf.katlar[konumKati]!;
    final konum = _tahmin!;
    ({Kenar kenar, Nokta nokta, double oran})? enYakin;
    final olcek = kat.pikselMetre;
    if (olcek == null) {
      mesaj = 'Ölçek ayarsız. Konumu QR ile doğrulayın.';
      return false;
    }
    final dikey = kat.dikeyPikselMetre!;
    var yakinlik = 4.0;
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
      final metreDx = dx / olcek;
      final metreDy = dy / dikey;
      final uzunlukKaresi = metreDx * metreDx + metreDy * metreDy;
      if (uzunlukKaresi == 0) continue;
      final oran =
          (((konum.x - a.konum.x) / olcek * metreDx +
                      (konum.y - a.konum.y) / dikey * metreDy) /
                  uzunlukKaresi)
              .clamp(0.0, 1.0);
      final nokta = (x: a.konum.x + oran * dx, y: a.konum.y + oran * dy);
      final uzaklik = noktaMesafesi(
        konum,
        nokta,
        yatayOlcek: olcek,
        dikeyOlcek: dikey,
      );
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
          uzunlukPx: kenar.uzunlukPx == null
              ? null
              : kenar.uzunlukPx! * enYakin.oran,
          metreBiliniyor: kenar.metreBiliniyor,
          tur: kenar.tur,
          durum: kenar.durum,
        ),
        (
          kaynak: id,
          hedef: kenar.hedef,
          agirlik: kenar.agirlik * (1 - enYakin.oran),
          uzunlukPx: kenar.uzunlukPx == null
              ? null
              : kenar.uzunlukPx! * (1 - enYakin.oran),
          metreBiliniyor: kenar.metreBiliniyor,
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
    final kat = graf.katlar[parca.katId]!;
    final olcek = kat.pikselMetre;
    rota = sonuc;
    if (olcek != null) {
      final toplam = sonuc.mesafe;
      _motor = KonumMotoru(
        parca: parca,
        pikselMetre: olcek,
        dikeyPikselMetre: kat.dikeyPikselMetre,
        baslangic: _tahmin!,
        sonrakiMesafe: toplam == null
            ? 0
            : math.max(0, toplam - sonuc.ilkKatAgirligi),
        oncekiAdimSayisi: _adimSayisi,
      );
    }
    _parcaMesafesi = 0;
    _talimatlar = [];
    for (var i = 1; i < noktalar.length; i++) {
      _parcaMesafesi += noktaMesafesi(
        noktalar[i - 1],
        noktalar[i],
        yatayOlcek: olcek ?? 1,
        dikeyOlcek: kat.dikeyPikselMetre ?? 1,
      );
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

  void _bitiseBak({int? adimNo}) {
    final parcalar = rota!.parcalar;
    final parca = parcalar.first;
    final kat = graf.katlar[parca.katId]!;
    final olcek = kat.pikselMetre;
    final sonUzakligi = noktaMesafesi(
      _tahmin!,
      parca.noktalar.last,
      yatayOlcek: olcek ?? 1,
      dikeyOlcek: kat.dikeyPikselMetre ?? 1,
    );
    final isabet = olcek == null
        ? sonUzakligi <= 0.5
        : _parcaMesafesi - ilerleme <= 1.2 && sonUzakligi <= 1.2;
    if (!isabet) {
      return;
    }
    if (parcalar.length > 1) {
      beklenenKat = parcalar[1].katId;
      _olay(SahaOlayi.katQrBekleniyor, adimNo: adimNo);
    } else {
      vardi = true;
      mesaj = '${hedef!.ad} hedefine vardınız.';
      _olay(SahaOlayi.varis, adimNo: adimNo);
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
