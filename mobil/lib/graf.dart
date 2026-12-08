import 'dart:convert';

import 'konum.dart';

typedef Nokta = ({double x, double y});
typedef Dugum = ({String id, String katId, Nokta konum, String tur});
typedef Kenar = ({
  String kaynak,
  String hedef,
  double agirlik,
  double? uzunlukPx,
  bool metreBiliniyor,
  String tur,
  String durum,
});
typedef KatBaglantisi = ({String kaynak, String hedef, String tur});
typedef Kat = ({
  String id,
  String ad,
  int genislik,
  int yukseklik,
  double? pikselMetre,
  double? dikeyPikselMetre,
  bool olcekDogrulandi,
  bool grafHazir,
});
typedef Baslangic = ({String id, String ad, String dugumId, double yon});
typedef Oda = ({
  String id,
  String ad,
  String numara,
  List<String> takmaAdlar,
  String? katId,
  Nokta? konum,
  String? dugumId,
  List<String> dugumIdleri,
  bool rotalanabilir,
  bool odaKaydi,
});

class Graf {
  const Graf._({
    required this.semaSurumu,
    required this.demo,
    required this.kuzeyOfseti,
    required this.katlar,
    required this.dugumler,
    required this.kenarlar,
    required this.katBaglantilari,
    required this.baslangiclar,
    required this.odalar,
    required this.hedefler,
  });

  final int semaSurumu;
  final bool demo;
  final double kuzeyOfseti;
  final Map<String, Kat> katlar;
  final Map<String, Dugum> dugumler;
  final List<Kenar> kenarlar;
  final List<KatBaglantisi> katBaglantilari;
  final Map<String, Baslangic> baslangiclar;
  final Map<String, Oda> odalar;
  final Map<String, Oda> hedefler;

  Graf geciciBaslangicEkle(
    Baslangic baslangic,
    Dugum dugum,
    List<Kenar> baglar,
  ) => Graf._(
    semaSurumu: semaSurumu,
    demo: demo,
    kuzeyOfseti: kuzeyOfseti,
    katlar: katlar,
    dugumler: {...dugumler, dugum.id: dugum},
    kenarlar: [...kenarlar, ...baglar],
    katBaglantilari: katBaglantilari,
    baslangiclar: {...baslangiclar, baslangic.id: baslangic},
    odalar: odalar,
    hedefler: hedefler,
  );

  factory Graf.jsonOku(String metin) {
    final veri = jsonDecode(metin) as Map<String, dynamic>;
    final semaSurumu = veri['schema_version'] as int? ?? 1;
    final katlar = <String, Kat>{};
    for (final kat in _kayitlar(veri, 'floors')) {
      final id = kat['id'] as String;
      final yatay = _olcek(kat['pixels_per_metre']);
      katlar[id] = (
        id: id,
        ad: kat['name'] as String,
        genislik: kat['width'] as int,
        yukseklik: kat['height'] as int,
        pikselMetre: yatay,
        dikeyPikselMetre: _olcek(kat['vertical_pixels_per_metre']) ?? yatay,
        olcekDogrulandi: kat['scale_verified'] == true,
        grafHazir: kat['mapping_status'] != 'unmapped',
      );
    }
    final dugumler = <String, Dugum>{};
    for (final dugum in _kayitlar(veri, 'nodes')) {
      final id = dugum['id'] as String;
      dugumler[id] = (
        id: id,
        katId: dugum['floor_id'] as String,
        konum: _nokta(dugum['xy']),
        tur: dugum['kind'] as String? ?? 'corridor',
      );
    }
    final kenarlar = <Kenar>[];
    for (final kenar in _kayitlar(veri, 'edges')) {
      final kaynak = kenar['source'] as String;
      final hedef = kenar['target'] as String;
      final ilkKat = dugumler[kaynak]?.katId;
      final ayniKat = ilkKat != null && ilkKat == dugumler[hedef]?.katId;
      final olcek = ayniKat ? katlar[ilkKat]?.pikselMetre : null;
      final dikey = ayniKat ? katlar[ilkKat]?.dikeyPikselMetre : null;
      final agirlik = olcek != null && dikey != null && olcek != dikey
          ? noktaMesafesi(
              dugumler[kaynak]!.konum,
              dugumler[hedef]!.konum,
              yatayOlcek: olcek,
              dikeyOlcek: dikey,
            )
          : (kenar['weight'] as num?)?.toDouble();
      final piksel = (kenar['length_px'] as num?)?.toDouble();
      kenarlar.add((
        kaynak: kaynak,
        hedef: hedef,
        agirlik:
            agirlik ??
            (ayniKat && piksel != null ? piksel / (olcek ?? 20) : double.nan),
        uzunlukPx: piksel,
        metreBiliniyor:
            (semaSurumu < 3 || !ayniKat || olcek != null) &&
            (agirlik != null || (ayniKat && piksel != null && olcek != null)),
        tur: kenar['kind'] as String,
        durum: kenar['status'] as String? ?? '',
      ));
    }
    final baglantilar = [
      if (veri.containsKey('floor_connections'))
        for (final baglanti in _kayitlar(veri, 'floor_connections'))
          (
            kaynak: baglanti['source'] as String,
            hedef: baglanti['target'] as String,
            tur: baglanti['kind'] as String,
          )
      else
        for (final kenar in kenarlar)
          if (kenar.tur == 'stairs' || kenar.tur == 'elevator')
            (kaynak: kenar.kaynak, hedef: kenar.hedef, tur: kenar.tur),
    ];
    final baslangiclar = <String, Baslangic>{};
    for (final kayit in _kayitlar(veri, 'anchors')) {
      final id = kayit['id'] as String;
      baslangiclar[id] = (
        id: id,
        ad: kayit['name'] as String,
        dugumId: kayit['node_id'] as String,
        yon: (kayit['heading_deg'] as num?)?.toDouble() ?? 0,
      );
    }
    return Graf._(
      semaSurumu: semaSurumu,
      demo: veri['demo_mode'] == true,
      kuzeyOfseti: (veri['north_offset_deg'] as num?)?.toDouble() ?? 0,
      katlar: katlar,
      dugumler: dugumler,
      kenarlar: kenarlar,
      katBaglantilari: baglantilar,
      baslangiclar: baslangiclar,
      odalar: {
        for (final oda in _kayitlar(veri, 'rooms'))
          oda['id'] as String: _oda(oda, dugumler, hedef: false),
      },
      hedefler: {
        for (final hedef in _kayitlar(veri, 'targets'))
          hedef['id'] as String: _oda(hedef, dugumler, hedef: true),
      },
    );
  }
}

List<Map<String, dynamic>> _kayitlar(Map<String, dynamic> veri, String alan) =>
    (veri[alan] as List? ?? []).cast<Map<String, dynamic>>();

double? _olcek(Object? deger) =>
    deger is num && deger.isFinite && deger > 0 ? deger.toDouble() : null;

Nokta _nokta(dynamic xy) =>
    (x: (xy[0] as num).toDouble(), y: (xy[1] as num).toDouble());

Oda _oda(
  Map<String, dynamic> kayit,
  Map<String, Dugum> dugumler, {
  required bool hedef,
}) {
  final dugumId = kayit['node_id'] as String?;
  final xy = kayit['xy'] ?? kayit['room_xy'];
  return (
    id: kayit['id'] as String,
    ad: kayit['name'] as String,
    numara: kayit['room_number'] as String? ?? '',
    takmaAdlar: (kayit['aliases'] as List? ?? []).cast<String>(),
    katId: (kayit['floor_id'] as String?) ?? dugumler[dugumId]?.katId,
    konum: xy == null ? null : _nokta(xy),
    dugumId: dugumId,
    dugumIdleri:
        (kayit['node_ids'] as List?)?.cast<String>() ??
        [if (dugumId != null) dugumId],
    rotalanabilir: kayit['routable'] as bool? ?? hedef,
    odaKaydi: !hedef || kayit.containsKey('room_number'),
  );
}
