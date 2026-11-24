import 'dart:collection';
import 'dart:math' as math;

import 'graf.dart';

typedef RotaParcasi = ({String katId, List<Nokta> noktalar});
typedef Rota = ({
  List<String> yol,
  double mesafe,
  List<String> talimatlar,
  List<RotaParcasi> parcalar,
  List<String> gecisTurleri,
  double ilkKatAgirligi,
});
typedef _Komsu = ({String id, Kenar kenar});
typedef _KuyrukOgesi = ({String id, double mesafe});

class RotaHatasi implements Exception {
  const RotaHatasi(this.mesaj);

  final String mesaj;

  @override
  String toString() => mesaj;
}

const _kapiHatasi = RotaHatasi(
  'Oda için koridora bağlı bir kapı bağlantısı bulunamadı.',
);
const _yolHatasi = RotaHatasi(
  'Seçilen başlangıç ile hedef arasında kullanılabilir rota bulunamadı.',
);

Rota rotaHesapla(
  Graf graf,
  String baslangicId,
  String hedefId, {
  bool yalnizAsansor = false,
}) {
  final baslangic = graf.baslangiclar[baslangicId];
  if (baslangic == null) {
    throw const RotaHatasi('Başlangıç referansı bulunamadı.');
  }
  final hedef = graf.hedefler[hedefId];
  if (hedef == null) {
    if (graf.odalar.containsKey(hedefId)) throw _kapiHatasi;
    throw const RotaHatasi('Hedef bulunamadı.');
  }

  final komsular = <String, List<_Komsu>>{
    for (final id in graf.dugumler.keys) id: [],
  };
  for (final kenar in graf.kenarlar) {
    if (kenar.durum != 'verified_walkable' &&
        !(graf.demo && kenar.durum == 'pilot_candidate')) {
      continue;
    }
    if (yalnizAsansor && kenar.tur == 'stairs') continue;
    final ilk = graf.dugumler[kenar.kaynak];
    final son = graf.dugumler[kenar.hedef];
    if (ilk == null || son == null) {
      throw const RotaHatasi('Rota kenarı bilinmeyen bir noktaya bağlı.');
    }
    final gecerliTur = ilk.katId == son.katId
        ? kenar.tur == 'corridor'
        : kenar.tur == 'stairs' || kenar.tur == 'elevator';
    if (!gecerliTur) {
      throw const RotaHatasi('Rota kenarı türü kat bağlantısıyla uyuşmuyor.');
    }
    if (!kenar.agirlik.isFinite || kenar.agirlik < 0) {
      throw const RotaHatasi('Weights must be finite and nonnegative');
    }
    komsular[ilk.id]!.add((id: son.id, kenar: kenar));
    komsular[son.id]!.add((id: ilk.id, kenar: kenar));
  }

  final ilkId = baslangic.dugumId;
  final sonId = hedef.dugumId;
  if (graf.semaSurumu >= 2 && hedef.odaKaydi) {
    final kapiKomsulari = komsular[sonId] ?? <_Komsu>[];
    if (!hedef.rotalanabilir ||
        graf.dugumler[sonId]?.tur != 'door' ||
        !kapiKomsulari.any(
          (komsu) =>
              komsu.kenar.tur == 'corridor' &&
              const {
                'corridor',
                'junction',
                'anchor',
              }.contains(graf.dugumler[komsu.id]?.tur),
        )) {
      throw _kapiHatasi;
    }
  }
  if (sonId == null ||
      !komsular.containsKey(ilkId) ||
      !komsular.containsKey(sonId)) {
    throw const RotaHatasi('Unknown start or goal');
  }

  final mesafeler = <String, double>{ilkId: 0};
  final onceki = <String, _Komsu>{};
  final kuyruk = SplayTreeSet<_KuyrukOgesi>((a, b) {
    final mesafeSirasi = a.mesafe.compareTo(b.mesafe);
    return mesafeSirasi != 0 ? mesafeSirasi : a.id.compareTo(b.id);
  })..add((id: ilkId, mesafe: 0.0));
  while (kuyruk.isNotEmpty) {
    final siradaki = kuyruk.first;
    kuyruk.remove(siradaki);
    if (siradaki.mesafe != mesafeler[siradaki.id]) continue;
    if (siradaki.id == sonId) break;
    for (final komsu in komsular[siradaki.id]!) {
      final aday = siradaki.mesafe + komsu.kenar.agirlik;
      if (aday < (mesafeler[komsu.id] ?? double.infinity)) {
        mesafeler[komsu.id] = aday;
        onceki[komsu.id] = (id: siradaki.id, kenar: komsu.kenar);
        kuyruk.add((id: komsu.id, mesafe: aday));
      }
    }
  }
  final mesafe = mesafeler[sonId];
  if (mesafe == null) throw _yolHatasi;
  final tersYol = [sonId];
  while (tersYol.last != ilkId) {
    tersYol.add(onceki[tersYol.last]!.id);
  }
  final yol = tersYol.reversed.toList();
  final ilk = graf.dugumler[ilkId]!;
  var parca = (katId: ilk.katId, noktalar: [ilk.konum]);
  final parcalar = <RotaParcasi>[parca];
  final gecisTurleri = <String>[];
  var ilkKatAgirligi = 0.0;
  final talimatlar = <String>[
    if (yol.length > 1) '${baslangic.ad} noktasından rotayı takip edin.',
  ];
  for (final id in yol.skip(1)) {
    final dugum = graf.dugumler[id]!;
    final kenar = onceki[id]!.kenar;
    if (dugum.katId != parca.katId) {
      gecisTurleri.add(kenar.tur);
      final arac = kenar.tur == 'stairs' ? 'Merdiveni' : 'Asansörü';
      final katAdi = graf.katlar[dugum.katId]!.ad;
      final varis = katAdi.toLowerCase().endsWith('kat')
          ? '${katAdi}a'
          : '$katAdi kata';
      talimatlar.add('$arac kullanarak $varis geçin.');
      parca = (katId: dugum.katId, noktalar: [dugum.konum]);
      parcalar.add(parca);
      continue;
    }
    if (parcalar.length == 1) ilkKatAgirligi += kenar.agirlik;
    final noktalar = parca.noktalar;
    if (dugum.konum == noktalar.last) continue;
    final talimat = noktalar.length == 1
        ? 'Düz ilerleyin.'
        : donusTalimat(
            noktalar[noktalar.length - 2],
            noktalar.last,
            dugum.konum,
          );
    if (talimat != null) talimatlar.add(talimat);
    noktalar.add(dugum.konum);
  }
  talimatlar.add('${hedef.ad} hedefine vardınız.');
  return (
    yol: yol,
    mesafe: mesafe,
    talimatlar: talimatlar,
    parcalar: parcalar,
    gecisTurleri: gecisTurleri,
    ilkKatAgirligi: ilkKatAgirligi,
  );
}

String? donusTalimat(Nokta baslangic, Nokta kose, Nokta bitis) {
  final girisX = kose.x - baslangic.x;
  final girisY = kose.y - baslangic.y;
  final cikisX = bitis.x - kose.x;
  final cikisY = bitis.y - kose.y;
  final capraz = girisX * cikisY - girisY * cikisX;
  final nokta = girisX * cikisX + girisY * cikisY;
  final aci = math.atan2(capraz, nokta) * (180 / math.pi);
  if (aci.abs() >= 150) return 'Geri dönün.';
  if (aci >= 30) return 'Sağa dönün.';
  if (aci <= -30) return 'Sola dönün.';
  return null;
}
