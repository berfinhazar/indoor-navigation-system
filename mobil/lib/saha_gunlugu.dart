import 'graf.dart';

enum SahaOlayi {
  kayitBasladi('kayit_basladi'),
  kayitDurdu('kayit_durdu'),
  qr('qr'),
  rota('rota'),
  adim('adim'),
  sayac('sayac'),
  yonEksik('yon_eksik'),
  sapma('sapma'),
  yenidenRota('yeniden_rota'),
  rotaBulunamadi('rota_bulunamadi'),
  katQrBekleniyor('kat_qr_bekleniyor'),
  varis('varis');

  const SahaOlayi(this.kod);
  final String kod;
}

class SahaGunlugu {
  SahaGunlugu({DateTime Function()? saat}) : _saat = saat ?? DateTime.now;

  static const _baslik =
      'zaman_utc,olay,kat,hedef,adim_no,adim_artisi,ham_plan_yonu_deg,'
      'tahmini_x_px,tahmini_y_px,eslenen_x_px,eslenen_y_px,'
      'guven_yaricapi_m,sapma_m,beklenen_kat';
  static const _sinir = 10000;
  final DateTime Function() _saat;
  final _satirlar = <String>[];
  bool _acik = false;

  bool get acik => _acik;
  int get olaySayisi => _satirlar.length;
  bool get dolu => olaySayisi >= _sinir;

  void baslat() {
    if (_acik || dolu) return;
    _acik = true;
    ekle(SahaOlayi.kayitBasladi);
  }

  void durdur() {
    if (!_acik) return;
    ekle(SahaOlayi.kayitDurdu);
    _acik = false;
  }

  void temizle() {
    _acik = false;
    _satirlar.clear();
  }

  void ekle(
    SahaOlayi olay, {
    String? kat,
    String? hedef,
    int? adimNo,
    int? adimArtisi,
    double? hamYon,
    Nokta? tahmin,
    Nokta? eslenen,
    double? guven,
    double? sapma,
    String? beklenenKat,
  }) {
    if (!_acik) return;
    final alanlar = [
      _saat().toUtc().toIso8601String(),
      olay.kod,
      kat,
      hedef,
      adimNo,
      adimArtisi,
      hamYon?.toStringAsFixed(2),
      tahmin?.x.toStringAsFixed(2),
      tahmin?.y.toStringAsFixed(2),
      eslenen?.x.toStringAsFixed(2),
      eslenen?.y.toStringAsFixed(2),
      guven?.toStringAsFixed(2),
      sapma?.toStringAsFixed(2),
      beklenenKat,
    ];
    _satirlar.add(alanlar.map(_csvAlan).join(','));
    if (dolu) _acik = false;
  }

  String csv() => '\uFEFF${[_baslik, ..._satirlar].join('\r\n')}\r\n';

  static String _csvAlan(Object? deger) {
    final metin = deger?.toString() ?? '';
    if (metin.contains(RegExp(r'[,"\r\n]'))) {
      return '"${metin.replaceAll('"', '""')}"';
    }
    return metin;
  }
}
