import 'dart:math' as math;

/// Düşey ivmeden adımı anında bulur, iPhone adım sayacının toplamıyla düzeltir.
///
/// Zamanlar saniye, ivme yerçekimi (g) birimindedir. Eşikler başlangıç
/// değerleridir, gerçek yürüyüşle ayarlanmadı.
class AdimAlgilayici {
  static const _tepeEsigi = 0.05;
  static const _cukurEsigi = -0.03;
  static const _enKisaAralik = 0.3;
  static const _enUzunAralik = 1.2;
  static const _ritimAdimi = 3;
  static const _onaysizSinir = 20;
  static const _suzgecSaniyesi = 0.05;
  static const _yonPenceresi = 0.6;

  double? _sonZaman;
  double _suzgec1 = 0;
  double _suzgec2 = 0;
  bool _cukurGoruldu = true;
  bool _tepede = false;
  double _sonTepe = double.negativeInfinity;
  final _bekleyen = <double>[];
  final _adimlar = <double>[];
  final _yonler = <({double zaman, double donus})>[];
  int _sayac = 0;
  double _sayacZamani = double.negativeInfinity;
  int _toplam = 0;

  /// Haritaya işlenecek toplam adım. Hiç azalmaz.
  int get toplam => _toplam;

  /// Son yön örneklerinin dairesel ortalaması. Yön okunamıyorsa null olur.
  double? get donus {
    if (_yonler.isEmpty) return null;
    var x = 0.0, y = 0.0;
    for (final ornek in _yonler) {
      final radyan = ornek.donus * math.pi / 180;
      x += math.cos(radyan);
      y += math.sin(radyan);
    }
    if (math.sqrt(x * x + y * y) / _yonler.length < 0.2) return null;
    return math.atan2(y, x) * 180 / math.pi;
  }

  void yonEkle(double zaman, double? donus) {
    if (donus == null) {
      _yonler.clear();
      return;
    }
    _yonler.add((zaman: zaman, donus: donus));
    _yonler.removeWhere((ornek) => ornek.zaman < zaman - _yonPenceresi);
  }

  /// Yeni toplamı döndürür.
  int ivmeEkle(double zaman, double ivme) {
    final onceki = _sonZaman;
    if (!ivme.isFinite || (onceki != null && zaman <= onceki)) return _toplam;
    _sonZaman = zaman;
    if (onceki == null || zaman - onceki > 0.5) {
      _suzgec1 = _suzgec2 = 0;
      _cukurGoruldu = true;
      _tepede = false;
      _bekleyen.clear();
      return _toplam;
    }
    final oran = 1 - math.exp(-(zaman - onceki) / _suzgecSaniyesi);
    _suzgec1 += oran * (ivme - _suzgec1);
    _suzgec2 += oran * (_suzgec1 - _suzgec2);
    if (_suzgec2 < _cukurEsigi) _cukurGoruldu = true;
    if (_cukurGoruldu && _suzgec2 > _tepeEsigi) _tepede = true;
    if (_tepede && _suzgec2 < _tepeEsigi / 2) {
      _tepede = false;
      _cukurGoruldu = false;
      _tepeBulundu(zaman);
    }
    return _toplam;
  }

  void _tepeBulundu(double zaman) {
    final aralik = zaman - _sonTepe;
    if (aralik < _enKisaAralik) return;
    _sonTepe = zaman;
    if (aralik > _enUzunAralik) _bekleyen.clear();
    _bekleyen.add(zaman);
    // Tek bir sarsıntıyı adım sayma: önce düzenli bir ritim görülmeli.
    if (_bekleyen.length < _ritimAdimi) return;
    if (_bekleyen.length == _ritimAdimi) {
      _adimlar.addAll(_bekleyen);
    } else {
      _adimlar.add(zaman);
    }
    _guncelle();
  }

  /// Sayaç [bitis] anına kadarki adımların doğrusu sayılır; sonrasında
  /// yalnızca ivmeden bulunan adımlar eklenir. Yeni toplamı döndürür.
  int sayacEkle(int sayac, double bitis) {
    if (sayac < _sayac || bitis < _sayacZamani) return _toplam;
    _sayac = sayac;
    _sayacZamani = bitis;
    _adimlar.removeWhere((zaman) => zaman <= bitis);
    _guncelle();
    return _toplam;
  }

  void _guncelle() {
    final int tahmin = _sayac + math.min(_adimlar.length, _onaysizSinir);
    // Fazla sayılmışsa geri alma; sayaç yetişene kadar bekle.
    _toplam = math.max(_toplam, tahmin);
  }
}
