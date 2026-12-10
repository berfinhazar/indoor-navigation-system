import 'dart:convert';
import 'dart:io';

import '../lib/arama.dart';
import '../lib/graf.dart';
import '../lib/rota.dart';

void esit(Object? gercek, Object? beklenen, String alan) {
  if (jsonEncode(gercek) != jsonEncode(beklenen)) {
    throw StateError('$alan: beklenen $beklenen, gelen $gercek');
  }
}

void main() {
  final pilot = Platform.script.resolve('../../veriler/pilot/ek_bina.json');
  final referans = Platform.script.resolve('veri/rota_referans.json');
  final graf = Graf.jsonOku(File.fromUri(pilot).readAsStringSync());
  final veri =
      jsonDecode(File.fromUri(referans).readAsStringSync())
          as Map<String, dynamic>;
  esit(graf.semaSurumu, 3, 'Şema sürümü');
  esit(graf.katlar.length, 4, 'Kat sayısı');
  // kat_3 saha etiketlerinden birleştirildi (kat3_etiketlerini_birlestir.py).
  esit(graf.katlar['kat_3']!.grafHazir, true, '3. katın hazırlık durumu');
  esit(graf.katlar['kat_3']!.pikselMetre, 18.1, '3. kat ölçeği');
  esit(graf.katBaglantilari.length, 3, 'Kat bağlantıları');
  esit(graf.hedefler.values.where((h) => h.katId == 'kat_3').length, 45,
      '3. kat hedef sayısı');

  referansiKarsilastir(graf, veri['cases'] as List);
  final hibrit = Platform.script.resolve('veri/hibrit_graf.json');
  referansiKarsilastir(
    Graf.jsonOku(File.fromUri(hibrit).readAsStringSync()),
    veri['hybrid_cases'] as List,
  );

  for (final sorgu in ['H72-10', 'h 7210', 'H-7210', 'Hx7210']) {
    esit(odaAra(graf, sorgu).map((o) => o.id).toList(), ['oda_h_7210'], sorgu);
  }
  esit(odaAra(graf, 'H721O').length > 1, true, 'Belirsiz yazım hatası');
  esit(odaAra(graf, 'g 6102').single.rotalanabilir, false, 'Katalog sonucu');
  esit(odaAra(graf, 'g 610').length > 1, true, 'Birden çok aday');
  esit(odaAra(graf, 'olmayan yer').isEmpty, true, 'Eşleşmeyen sorgu');
  for (final sorgu in [
    'He yetmiş iki on',
    'H yedi iki bir sıfır',
    'H yedi bin iki yüz on odası',
    'Haş 72 10',
  ]) {
    esit(sesliOdaAra(graf, sorgu).single.id, 'oda_h_7210', sorgu);
  }
  esit(
    sesliOdaAra(graf, 'H yetmiş iki on bir').single.id,
    'oda_h_7211',
    'Yakın kod farklı bir oda olarak kalır',
  );
  esit(
    sesliOdaAra(graf, 'Ge altmış bir bir').isEmpty,
    true,
    'Eksik sıfırla oda kodu varsayılmaz',
  );

  final oda = (
    id: 'bilgi',
    ad: 'Danışma',
    numara: '',
    takmaAdlar: ['Öğrenci İşleri'],
    katId: 'kat_1',
    konum: null,
    dugumId: null,
    dugumIdleri: <String>[],
    rotalanabilir: false,
    odaKaydi: true,
  );
  graf.odalar[oda.id] = oda;
  esit(odaAra(graf, 'DANISMA').single.id, oda.id, 'Türkçe ad');
  esit(odaAra(graf, 'ogrenci-isleri').single.id, oda.id, 'Türkçe takma ad');
  graf.odalar['ornek_kisi_1'] = (
    id: 'ornek_kisi_1',
    ad: 'Oda Bir',
    numara: '',
    takmaAdlar: ['Dr. Öğr. Üyesi Deniz Yıldız'],
    katId: 'kat_1',
    konum: null,
    dugumId: null,
    dugumIdleri: <String>[],
    rotalanabilir: false,
    odaKaydi: true,
  );
  graf.odalar['ornek_kisi_2'] = (
    id: 'ornek_kisi_2',
    ad: 'Oda İki',
    numara: '',
    takmaAdlar: ['Araştırma Görevlisi Deniz Örnek'],
    katId: 'kat_1',
    konum: null,
    dugumId: null,
    dugumIdleri: <String>[],
    rotalanabilir: false,
    odaKaydi: true,
  );
  esit(odaAra(graf, 'Deniz hocam').map((o) => o.id).toList(), [
    'ornek_kisi_1',
    'ornek_kisi_2',
  ], 'Aynı ada sahip iki aday');
  for (final sorgu in [
    'Doç. Yıldız',
    'Yıldız Deniz Hanım',
    'Prof. Deniz Yıldız Bey',
  ]) {
    esit(odaAra(graf, sorgu).single.id, 'ornek_kisi_1', sorgu);
  }
  stdout.writeln('Rota referansı ve oda arama kontrolleri geçti.');
}

void mesafeEsit(double? gercek, num? beklenen, String alan) {
  if (gercek == null || beklenen == null) {
    esit(gercek, beklenen, alan);
  } else if ((gercek - beklenen).abs() > 1e-9) {
    throw StateError('$alan: mesafe eşleşmedi');
  }
}

void referansiKarsilastir(Graf graf, List<dynamic> vakalar) {
  for (final Map<String, dynamic> ornek in vakalar) {
    final istek = ornek['request'] as Map<String, dynamic>;
    final beklenen = ornek['result'] as Map<String, dynamic>;
    final ad = ornek['name'] as String;
    try {
      final sonuc = rotaHesapla(
        graf,
        istek['anchor_id'] as String,
        istek['target_id'] as String,
        yalnizAsansor: istek['elevator_only'] as bool? ?? false,
      );
      esit(ornek['status_code'], 200, ad);
      esit(sonuc.yol, beklenen['path'], '$ad düğümler');
      esit(sonuc.talimatlar, beklenen['instructions'], '$ad talimatlar');
      mesafeEsit(sonuc.mesafe, beklenen['distance_m'] as num?, '$ad metre');
      mesafeEsit(
        sonuc.pikselMesafe,
        beklenen['distance_px'] as num?,
        '$ad piksel',
      );
      final parcalar = (beklenen['segments'] as List)
          .cast<Map<String, dynamic>>();
      esit(
        sonuc.parcalar.map((p) => p.katId).toList(),
        parcalar.map((p) => p['floor_id']).toList(),
        '$ad katlar',
      );
      for (var i = 0; i < parcalar.length; i++) {
        final gercek = sonuc.parcalar[i].noktalar;
        final noktalar = parcalar[i]['points'] as List;
        esit(gercek.length, noktalar.length, '$ad nokta sayısı');
        for (var j = 0; j < noktalar.length; j++) {
          final nokta = noktalar[j] as List;
          if (gercek[j].x != nokta[0] || gercek[j].y != nokta[1]) {
            throw StateError('$ad: kat parçasının $j. noktası eşleşmedi');
          }
        }
      }
    } on RotaHatasi catch (hata) {
      esit(ornek['status_code'], 400, ad);
      esit(hata.mesaj, beklenen['error'], '$ad hata mesajı');
    }
  }
}
