# Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi

Balıkesir Üniversitesi Bilgisayar Mühendisliği bitirme projesi kapsamında, mevcut kat planları ve akıllı telefonun hareket sensörleri kullanılarak kapalı alan navigasyon prototipi geliştirildi. Pilot uygulama Mühendislik Ek Binası üzerinde hazırlandı; mobil uygulama iPhone 13 üzerinde denendi.

“Donanımsız” ifadesi, binaya ek BLE işaretçisi veya UWB istasyonu gibi elektronik konumlandırma donanımı kurulmaması anlamında kullanıldı. Başlangıç konumu için QR referansı, yürüyüş sırasında konum kestirimi için telefonun adım ve yön verileri kullanıldı.

## Uygulamanın çalışma akışı

1. Başlangıç katı, konumu ve bakış yönü QR koduyla tanımlandı.
2. Oda numarası veya hedef adıyla arama yapılarak graf üzerinde Dijkstra algoritmasıyla rota hesaplandı.
3. iOS hareket verilerinden PDR ile konum kestirimi yapıldı; kestirim etkin rotaya eşlenerek haritada gösterildi.
4. Rotadan sapma durumunda yakın bağlantı üzerinden yeniden rota hesaplama ve QR ile konum düzeltme akışları eklendi.
5. Kat değişiminden sonra yeni katın QR referansıyla konumun yeniden doğrulanması esas alındı.

Kat planları, oda kataloğu ve rota verileri mobil uygulamanın yerel varlıklarında tutuldu. Temel rota hesabı cihaz üzerinde çalışacak şekilde hazırlandı.

## Geliştirilen bileşenler

- **Kat Planı Atölyesi:** Oda sınırları, kapı noktaları, koridor çizgileri ve başlangıç referansları için manuel etiketleme ve plan üzerinde doğrulama araçları geliştirildi.
- **Graf ve rota hesabı:** Kat planı etiketleri bağlantılı bir modele aktarıldı. Python ve Dart rota çekirdeklerinde Dijkstra algoritması uygulandı.
- **Mobil navigasyon:** Kat planı, hedef arama, rota çizimi, dönüş talimatları ve tahmini konum gösterimi Flutter ile hazırlandı.
- **iOS hareket köprüsü:** Adım ve yön verileri Core Motion üzerinden alındı; adım uzunluğu kalibrasyonu eklendi.
- **Sesli etkileşim:** Hedef arama için Apple Speech, talimatların okunması için Türkçe sistem sesi kullanıldı. Çevrimdışı tanıma desteği cihazın olanaklarına bağlı tutuldu.
- **Saha günlüğü:** Ham ve eşlenmiş konum, sapma, yeniden rota ve varış olaylarının CSV olarak kaydedilmesi ve dışa aktarılması sağlandı.

## Pilot veri ve saha denemeleri

| Alan | Mevcut durum |
|---|---|
| Zemin, 1. ve 2. kat | Kat planları ile örnek koridor ve merdiven ağı eklendi. Ayrıntılı oda/kapı etiketlemeleri ve fiziksel ölçümler tamamlanmadı. |
| 3. kat | 45 oda hedefi ile kapı ve koridor etiketleri pilota birleştirildi. Öğretim elemanı odalarının bulunduğu bölüm ölçüldü ve bu bölümde yürüyüş denemesi yapıldı. Kalan alanlarda ölçüm ve test tamamlanmadı. |
| Gerçek yürüyüş denemesi | 10 Aralık 2026’da iPhone 13 ile G-6301 kapısı önü QR referansından G-6311 hedefine yüründü ve hedefe fiziksel olarak ulaşıldı. CSV günlükleri ve ekran kaydı alındı. |
| Gözlenen sorunlar | Konum güncellemelerinde gecikme, hedefte varış bildiriminin görünmemesi ve varış sonrasında haritadaki konumun kayması gözlendi. |
| Son düzenlemeler | 15 Aralık 2026’da konum eşleme sınırları ve varış akışı düzenlendi. “Ulaştım” düğmesi ile varışta takibin durdurulması eklendi. Dart senaryo testleri geçti; bu değişikliklerden sonra cihaz üzerinde tekrar saha testi yapılmadı. |

Üçüncü kat verisinde yatay **18,1 px/m**, düşey **30,9 px/m** ölçekleri kullanıldı. Diğer katlarda **20 px/m** geçici değerleri tutuldu. Üçüncü kattaki kısmi ölçüm ve denemeler bütün katlara genellenmedi; modeldeki `scale_verified: false` kaydı, katın tamamı için doğrulamanın tamamlanmadığını belirtmek üzere korundu.

Otomatik kat algılama, QR olmadan otomatik başlangıç, A* ve parçacık filtresi mevcut prototipin uygulanmış özellikleri arasında yer almadı. İlk FEF planı yalnızca graf çıkarımı denemelerinde kullanıldı; mobil pilot ve saha denemeleri Mühendislik Ek Binası ile sınırlandırıldı.

## Kullanılan teknolojiler

| Teknoloji | Projedeki kullanımı |
|---|---|
| Flutter / Dart | Mobil arayüz, oda araması, graf, rota ve konum mantığı |
| Swift / Core Motion | iOS adım ve yön verilerinin mobil uygulamaya aktarılması |
| Apple Speech ve sistem seslendirmesi | Sesle hedef arama ve yönlendirme talimatları |
| Python / Flask | Yerel etiketleme arayüzü, veri hazırlama ve doğrulama araçları |
| Pillow / NumPy / SciPy | Plan görsellerinin işlenmesi ve graf çıkarımı deneyleri |
| JSON / CSV | Kat planı ve graf verileri ile saha günlükleri |

## Yerel arayüzü çalıştırma

Flask, Pillow, NumPy ve SciPy bulunan bir Python ortamında, depo kökünden:

```sh
python3 betikler/kat_plani_etiketleme.py
```

Sunucu başlatıldıktan sonra:

- [Kat Planı Atölyesi](http://127.0.0.1:8765/)
- [Navigasyon pilotu](http://127.0.0.1:8765/navigasyon)

Üçüncü katın kayıtlı etiketlerini görüntülemek için **Ek bina planı → 3. kat → Ek bina planını aç** seçilir. Bu adresler yalnızca sunucunun çalıştırıldığı bilgisayarda açılır.

Mobil hazırlık, iPhone kurulumu ve Dart test komutları [mobil uygulama belgesinde](mobil/README.md) açıklandı.

## Veri dosyaları

- [Dört katlı pilot model](veriler/pilot/ek_bina.json)
- [3. kat etiketleri](veriler/pilot/etiketler_kat_3.json)
- [3. kat kaynak planı](veriler/kaynak_kat_planlari/kat_3.png)
- [Katlar arası bağlantı eşleştirmeleri](veriler/pilot/baglanti_esleme.json)
- [Ayrı hibrit graf modeli](veriler/pilot/ek_bina_otomatik.json)

Hazır pilot model üçüncü kat kayıtlarını içerdiği için uygulamayı açmadan önce yeniden birleştirme yapılması gerekmez. Yerel saha verisinden modelin yeniden üretilmesi için aşağıdaki betik hazırlandı:

```sh
python3 betikler/kat3_etiketlerini_birlestir.py
```

Bu betikte, sürüm kontrolü dışında tutulan `veriler/yerel/ek_bina_kat_3_saha.json` dosyası girdi olarak kullanıldı. `mobil/hazirla.sh`, seçilen pilot modeli mobil varlıklara kopyalayacak şekilde hazırlandı; saha birleştirmesi bu betikte otomatik çalıştırılmadı.

## Doğrulama araçları

```sh
python3 betikler/pilot_dogrula.py
python3 -m unittest discover -s testler -v
```

Veri tutarlılığı, rota ve hareket davranışları için yazılım kontrolleri hazırlandı. Python ve Dart rota sonuçları ortak referans verileriyle karşılaştırıldı. Bu kontroller gerçek yürüyüşteki konum doğruluğunun ölçümü yerine kullanılmadı. Deney senaryoları ve günlük alanları [saha test protokolünde](mobil/saha_test_protokolu.md) açıklandı.

## Depo yapısı

| Dizin | İçerik |
|---|---|
| `mobil/` | Flutter uygulaması, iOS köprüsü ve Dart testleri |
| `sunucu/uygulama/` | Rota, hareket hesabı ve kat planı işleme modülleri |
| `betikler/` | Etiketleme sunucusu, veri hazırlama ve doğrulama araçları |
| `veriler/pilot/` | Pilot graf, oda kataloğu, kat etiketleri ve bağlantı kayıtları |
| `veriler/kaynak_kat_planlari/` | Dört katın kaynak PNG plan görselleri |
| `veriler/islenmis/muhendislik_ek_bina/` | İşlenmiş veri klasöründe tutulan kat planı kopyaları |
| `testler/` | Python ve etiketleme arayüzü testleri |
