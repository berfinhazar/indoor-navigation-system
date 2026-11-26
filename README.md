# Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi

Balıkesir Üniversitesi Bilgisayar Mühendisliği bitirme projesi. Sistem, binaya ek konumlandırma donanımı kurmadan kat planı ve telefon sensörleriyle kapalı alanda yönlendirme sağlamayı amaçlar. Mühendislik Ek Binası pilotunda zemin, 1., 2. ve 3. kat planları kullanılır.

## Sistem nasıl çalışır?

1. Kullanıcı bir QR kodla başlangıç katını, konumunu ve bakış yönünü belirler.
2. Uygulama hedefi yerel oda kataloğunda arar ve bağlı düğümler üzerinde Dijkstra ile rota hesaplar.
3. iOS adım ve yön verisinden konum tahmin edilir, aktif rotaya eşlenir ve haritada gösterilir. Sapmada yakındaki bağlantıdan yeni rota denenir. Kat değişiminden sonra konum yeni katın QR koduyla doğrulanır.

Mobil rota hesabı, kat planı ve hareket takibi cihaz üzerinde çalışır. Python araçları kat planı etiketleme, veri doğrulama ve rota karşılaştırması için kullanılır.

## Pilot kapsamı ve doğrulama

| Bileşen | Durum |
|---|---|
| Zemin, 1. ve 2. kat | Örnek koridor ve merdiven ağı üzerinden pilot rota oluşturulabilir. Ölçek ve fiziksel geçişler saha onayı bekliyor. |
| 3. kat | Plan görüntülenebilir ve manuel olarak etiketlenebilir. Katın rota ağı, ölçeği ve geçiş bağlantıları hazırlanıyor. |
| iPhone uygulaması | İmzalı iOS derlemesi iPhone 13’e kurulup açıldı. Konum eşleme, sapma ve kat geçişi sentetik adımlarla denetlendi. |
| Ses ve saha günlüğü | Apple Speech ve Türkçe sistem sesi için iOS köprüsü eklendi. Çevrimdışı tanıma kalitesi, gerçek yürüyüş ve iPhone’da CSV kaydetme saha doğrulaması bekliyor. |

Otomatik graf çıkarımı, ölçek kalibrasyonu ve QR gerektirmeyen başlangıç konumlandırması geliştirme planının sonraki çalışmalarındadır. Pilot rotalar araştırma amaçlıdır ve uygulamada saha onayı beklediği belirtilir.

## Yerel pilotu çalıştırma

Flask, Pillow, NumPy ve SciPy bulunan bir Python ortamında, depo kökünden:

```sh
python3 betikler/kat_plani_etiketleme.py
```

Kat planlarını [yerel etiketleyicide](http://127.0.0.1:8765/) açabilir, örnek rotayı [navigasyon pilotunda](http://127.0.0.1:8765/navigasyon) oynatabilirsiniz. iPhone derleme adımları [mobil uygulama belgesinde](mobil/README.md) yer alır.

## Doğrulama

```sh
python3 betikler/pilot_dogrula.py
python3 -m unittest discover -s testler -v
```

Python ve Dart rota çekirdekleri ortak referans çıktılarıyla karşılaştırılır. Dart test komutları [mobil uygulama belgesinde](mobil/README.md), fiziksel ölçüm senaryoları [saha test protokolünde](mobil/saha_test_protokolu.md) bulunur.

## Depo yapısı

| Dizin | İçerik |
|---|---|
| `mobil/` | Flutter istemcisi, Swift köprüsü ve Dart testleri |
| `sunucu/uygulama/` | Rota, hareket hesabı ve kat planı işleme |
| `betikler/` | Yerel etiketleme sunucusu ve doğrulama araçları |
| `veriler/pilot/` | Örnek graf, oda kataloğu ve kat etiketleri |
| `veriler/kaynak_kat_planlari/` | Pilot kat planlarının PNG görselleri |
| `testler/` | Python regresyon testleri |

Yöntemler ve proje kapsamı için [geliştirme planına](proje_gelistirme_plani.md) bakın.
