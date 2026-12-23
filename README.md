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
| Zemin, 1. ve 2. kat | Plan görselleri ve örnek koridor/merdiven ağı eklendi. Oda, kapı ve koridor etiketlemelerinin, fiziksel ölçümlerin ve saha denemelerinin ikinci dönemde tamamlanması planlandı. |
| 3. kat | 45 oda hedefi ile kapı ve koridor etiketleri pilota eklendi. Öğretim elemanı odalarının bulunduğu bölüm ölçüldü ve bu bölümde yürüyüş denemesi yapıldı. Kalan alanların ölçümü ve denemeleri planlandı. Veride yatay 18,1 px/m ve düşey 30,9 px/m ölçekleri kullanıldı; tüm kat için doğrulama tamamlanmadı. [Etiketler](veriler/pilot/etiketler_kat_3.json), [kaynak plan](veriler/kaynak_kat_planlari/kat_3.png), [işlenmiş veri klasöründeki plan](veriler/islenmis/muhendislik_ek_bina/kat_3.png). |
| iPhone uygulaması | İmzalı iOS derlemesi iPhone 13’e kuruldu. 10 Aralık 2026’da üçüncü katta gerçek yürüyüş denemeleri yapıldı; G-6301 kapısı önü QR referansından G-6311 hedefine fiziksel olarak ulaşıldı. Gecikmeli konum güncellemesi, hedefe varış bildiriminin görünmemesi ve varış sonrasında konum kayması gözlendi. |
| Son konum ve varış düzenlemeleri | 15 Aralık 2026’da konum eşleme sınırları, varış bildirimi, “Ulaştım” düğmesi ve varışta takibin durdurulması düzenlendi. Dart senaryo testleri geçti. Bu düzenlemelerden sonra cihaz üzerinde tekrar saha denemesi henüz yapılmadı. |
| Ses ve saha günlüğü | Apple Speech ve Türkçe sistem sesi için iOS köprüsü eklendi. 10 Aralık denemelerinden CSV günlükleri ve ekran kaydı alındı. Çevrimdışı Türkçe ses tanıma kalitesi ayrıca doğrulanacak. |

Manuel etiketlerden aday graf üretimi ve hibrit birleştirme sentetik verilerle denetlendi. İlk aşamada FEF planı yalnızca graf çıkarımı denemelerinde kullanıldı; mobil pilot ve saha testleri Mühendislik Ek Binası’nda yürütüldü. Üçüncü kattaki ölçüm ve test kapsamı diğer alanlara genellenmedi. Modeldeki `scale_verified: false` işareti, katın tamamı için doğrulamanın tamamlanmadığını belirtir. Pilot, geliştirme ve saha değerlendirmesi aşamasındadır.

**Kat geçişi kaydı.** Kullanıcı doğrulaması: zemin→2. kat yürüyerek. Bildirim tarihi: 26 Kasım 2026. Eski merdiven düğümleri `h_kanadi_merdiveni` grubunda kayıtlıdır. 2↔3 geçişi `kat_3:stairs_oda_53` düğümüyle aday bağlantı olarak açıldı (8 m tahmini); saha ölçümü bekliyor. Eşleştirme [bağlantı kaydına](veriler/pilot/baglanti_esleme.json) dayanır.

## İkinci dönem çalışmaları

Öncelikle son konum ve varış düzenlemelerinin aynı QR–hedef rotasında yeniden denenmesi planlandı. Üçüncü katın kalan alanlarının ölçülmesi, zemin/1./2. kat etiketlemelerinin ve ölçümlerinin tamamlanması, tüm katlarda navigasyon denemeleri ve kat algılama deneylerinin yapılması hedeflendi. Merdiven ve asansör sahanlıklarının başlangıç referansları olarak düzenlenmesi ve başlangıç, kat değişimi, hedef arama ve varış arayüzlerinin güncellenmesi planlandı. Oda eşleştirmelerinin resmî akademik kadro sayfaları, yayımlanan dahili numaralar ve yerinde incelemelerle yeniden kontrol edilmesi öngörüldü.

Tekrar testlerinde PDR ve rota eşlemenin yeterli sonuç vermemesi durumunda, cihaz ve işletim sisteminin sunduğu olanaklar çerçevesinde mevcut Wi-Fi sinyallerinden yararlanan yöntemler ve alternatif konum düzeltme çözümleri değerlendirilecek. Otomatik kat algılama ve QR gerektirmeyen başlangıç, tamamlanmış özellikler olarak sunulmadı.

## 3. kat etiketlerini birleştirme

Kat 3 saha etiketleri pilot modele `betikler/kat3_etiketlerini_birlestir.py` ile eklenir:

```sh
python3 betikler/kat3_etiketlerini_birlestir.py
```

Bu işlem, yerel saha verisinden pilot modeli yeniden üretmek içindir. Betik `veriler/yerel/ek_bina_kat_3_saha.json` dosyasını okur; bu kaynak dizin sürüm kontrolü dışındadır. Depoda üçüncü katı içeren hazır `veriler/pilot/ek_bina.json` ve `veriler/pilot/etiketler_kat_3.json` dosyaları bulunur; mevcut pilotu açmak için birleştirme betiğinin yeniden çalıştırılması gerekmez. `mobil/hazirla.sh`, seçilen pilot modeli mobil varlığa kopyalar; saha birleştirmesini kendisi çalıştırmaz.

## Yerel pilotu çalıştırma

Flask, Pillow, NumPy ve SciPy bulunan bir Python ortamında, depo kökünden:

```sh
python3 betikler/kat_plani_etiketleme.py
```

Sunucu çalışırken kat planlarını [yerel etiketleyicide](http://127.0.0.1:8765/) açabilir, örnek rotayı [navigasyon pilotunda](http://127.0.0.1:8765/navigasyon) oynatabilirsiniz. iPhone derleme adımları [mobil uygulama belgesinde](mobil/README.md) yer alır. Etiketleyicide **Ek bina planı → 3. kat → Ek bina planını aç** seçilerek kayıtlı etiketler yüklenir. Bu yerel adresler yalnızca sunucunun çalıştırıldığı bilgisayarda açılır; GitHub üzerinden yayımlanmış bir uygulama değildir.

## Doğrulama

```sh
python3 betikler/pilot_dogrula.py
python3 -m unittest discover -s testler -v
```

Python ve Dart rota çekirdekleri ortak referans çıktılarıyla karşılaştırılır. Dart test komutları [mobil uygulama belgesinde](mobil/README.md), fiziksel ölçüm senaryoları [saha test protokolünde](mobil/saha_test_protokolu.md) bulunur.

[Hibrit pilot model](veriler/pilot/ek_bina_otomatik.json) ayrı bir veri dosyasıdır. Bilinen katlarda rota metre ağırlığıyla hesaplanır. Ölçeksiz katlarda `length_px` kullanılır. Birden çok katı kapsayan rota karşılaştırmasında ölçeksiz kenarlar 20 px/m referansıyla sıralanır. Bu değer ekranda fiziksel ölçek olarak gösterilmez. Ölçeksiz rota için mesafe ve süre gizlenir.

Yerel rota ve hareket testleri, gerçek yürüyüş denemesinden önce kontrol edilebilir. Saha denemesinde kat geçişi sonrasında QR ile başlangıç konumunun doğrulanmasını ve ölçeksiz rotalarda mesafe ile süre gösterilmemesini ayrı ayrı kontrol edin.

## Depo yapısı

| Dizin | İçerik |
|---|---|
| `mobil/` | Flutter istemcisi, Swift köprüsü ve Dart testleri |
| `sunucu/uygulama/` | Rota, hareket hesabı ve kat planı işleme |
| `betikler/` | Yerel etiketleme sunucusu ve doğrulama araçları |
| `veriler/pilot/` | Örnek graf, oda kataloğu ve kat etiketleri |
| `veriler/kaynak_kat_planlari/` | Dört katın kaynak PNG plan görselleri |
| `veriler/islenmis/muhendislik_ek_bina/` | Dört katın işlenmiş veri klasöründe tutulan plan kopyaları |
| `testler/` | Python regresyon testleri |

Yöntemler ve proje kapsamı için [geliştirme planına](proje_gelistirme_plani.md) bakabilirsiniz.
