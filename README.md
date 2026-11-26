# Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi

Balıkesir Üniversitesi Bilgisayar Mühendisliği bitirme projesi. Amaç, ek konumlandırma donanımı kurmadan kat planı ve telefon sensörleriyle kapalı alan navigasyonu sağlamaktır. Mühendislik Ek Binası pilotu, çevrimdışı çalışan bir iPhone uygulaması ve tarayıcıdan erişilebilen yerel bir Python deneyi içerir.

## Flutter konum takibi

- **Uygulandı.** QR başlangıcı ve konum düzeltme, oda arama, Dijkstra rotası, rota üzerinde konum eşleme, dönüş ve kalan mesafe kartları, sapma sonrası yeniden rota, kat QR geçişi ve saha günlüğü. Kurulum ve kullanım adımları [mobil README](mobil/README.md) dosyasında yer alıyor.
- **Derlendi ve kısmen doğrulandı.** İmzalı uygulama iPhone 13'e yüklendi ve açıldı. Kat geçişi, dönüş ve yeniden rota simüle edilen adımlarla doğrulandı. Apple Speech ve yerel seslendirme, sensör tutuşu, canlı rota ve iOS CSV paylaşımı saha doğrulaması bekliyor. Ölçüm adımları [saha test protokolünde](mobil/saha_test_protokolu.md) yer alıyor.
- **Planlandı.** Otomatik başlangıç konumlandırması, otomatik kat algılama, olasılıksal filtreleme ve kapı/koridorların saha onaylı otomatik çıkarımı [geliştirme planında](proje_gelistirme_plani.md) izleniyor.

## Ek bina navigasyon pilotu

```sh
python3 betikler/kat_plani_etiketleme.py
```

Tarayıcıdan [Navigasyon pilotu](http://127.0.0.1:8765/navigasyon) sayfasını açın. Zemin referansından ikinci kat örnek hedefine rota oluşturun. Katları ayrı ayrı görüntüleyebilir ve okla yürüyüşü oynatabilirsiniz. `?anchor=zemin_demo` adres parametresi, başlangıç referansını bağlantıdan yüklemek için kullanılabilir. Konumu ayrı denemek için **Adım ve yön deneyi** bölümünü açın, **Referanstan başlat** düğmesine basın ve bir yön ile adım uzunluğu girin.

Ek Bina pilotu zemin, 1., 2. ve 3. kat planlarını gösterir. Zemin, 1. ve 2. katın koridor ve merdiven bağlantıları ile 20 piksel/metre ölçeği saha onayı bekleyen deney girdileridir. 3. kat etiketlemeye hazırdır. Grafı, QR referansı, kat geçişi ve ölçeği henüz tanımlanmadığı için bu katta konum takibi veya rota üretilmez. Tam plan olarak beş sayfalı yerel 3. kat kaynak PDF’sinin 1. sayfasından üretilen 3400 × 2405 piksel [kat görseli](veriler/kaynak_kat_planlari/kat_3.png) kullanılır.

**Oda arama ve rota:** `G-6101` ve `H-7210` kapıları pilot rotaya bağlıdır. `H72-10` gibi tire veya boşluk farkları oda numarası aramasını etkilemez. Taramadan okunup eklenen diğer numaralar, kapı bağlantıları oluşturulana kadar planda işaretlenir.

**Pilot veri sözleşmesi (sürüm 2).** `nodes[].kind` için `corridor`, `junction`, `door`, `stairs`, `elevator` ve `anchor` kullanılır. Oda hedefleri `targets` içinde `room_number`, `aliases` ve koridora bağlı `door` türünde bir `node_id` taşır. Kapı bağlantısı olmayan 83 katalog kaydı `rooms` içinde `routable: false` olarak aranabilir. Beş hedefin ikisi oda, üçü örnek koridor noktasıdır.

`floor_connections`, `edges` içindeki merdiven ve asansör bağlantılarının `source`, `target` ve `kind` alanlarını listeler. Rota ağırlığı ve yürünebilirlik durumu için kaynak `edges` listesidir. `pilot_candidate` kenarları demo modunda, `verified_walkable` kenarları normal rotada kullanılabilir. `north_offset_deg`, raster yukarısından saat yönünde referans kuzey açısıdır. Pilotta bu değer 0° varsayılmıştır ve kat ölçekleri `scale_verified: false` olarak işaretlidir. Sürüm alanı olmayan eski rota girdileri de Python tarafından okunur.

**Yeni oda ekleme:** [Etiketleyicide](http://127.0.0.1:8765/) ek bina katını açın. Numarası katalogda olan bir odayı mavi noktadan veya **Plandaki oda** listesinden seçin. **Bu odayı etiketle** düğmesi numarayı çizim formuna taşır. Odayı, yürünebilir koridor çokgenini ve kapı açıklığının koridor tarafındaki noktayı çizin. Kapıyı oda ve koridorla eşleştirin, kontrol ettiğiniz üç işarette **Plan üzerinde manuel doğruladım** seçeneğini uygulayın. **Oda etiketlerini navigasyona aktar** düğmesi kat etiketlerini kaydeder. Bir kapının rota hedefi olması için kapıdan mevcut rota ağına çizilen bağlantının tamamı o eşleştirilmiş koridor çokgeninde kalmalıdır. Diğer etiketler aramada harita işareti olarak görünür.

3. katı etiketlerken koridor çokgenlerini, oda numaralarını ve oda-koridor
eşleşmeli kapı noktalarını işaretleyin. Merdiven sahanlığını ve asansörü
ayrı bölgeler olarak çizin. Plandan veya sahadan biliniyorsa bağlı olduğu
katı etiketin adına yazın. **JSON kaydet**,
görselle birlikte yeniden açılabilir bir çizim yedeği indirir.
**Oda etiketlerini navigasyona aktar**, kat etiketlerini yerel sunucuda saklar.
Bir sonraki graf çalışması için **Graf referansını indir** ile sadeleştirilmiş
bölge ve kapı geometrilerini alın. Bu adımlar katın koridor grafını ve kat
bağlantısını otomatik oluşturmaz.

```sh
python3 betikler/pilot_dogrula.py
python3 -m unittest testler.test_pilot_veri testler.test_pilot_api testler.test_pilot_rota testler.test_pdr -v
```

Pilot doğrulayıcısı aynı kattaki kenarları ±0,1 m toleransla ve QR referans yönlerini aynı kattaki komşulara göre ±25° toleransla denetler. Kat geçişi ağırlıkları ayrı rasterların piksel mesafesinden hesaplanamaz. Veri denetimi saha doğrulamasının yerini tutmaz.

FEF arşiv regresyonları işlenmiş PNG’leri kullanır. Yerel `fef_a_blok_zemin_manuel_inceleme.json` eksikse bu girdiye bağımlı testler gerekçeleriyle atlanır.

Yeni: [Engel mesafesi ve doğrulama kontrollü graf raporu](veriler/islenmis/fef_a_blok_zemin/iyilestirilmis_graf_raporu.md). Önceki sonuçlar korunmuştur.

Yeni: [Manuel oda–kapı–koridor referans modeli](veriler/islenmis/fef_a_blok_zemin/oda_kapi_koridor_raporu.md). Çalıştırma: `python3 betikler/kat_plani_deneyi.py --regions`.

## Yerel kaynaklar ve kişi dizini

Etiket belgesinde merdiven ve asansör bölgelerine `baglanti_grubu` verilebilir. Örneğin iki kattaki aynı asansörü `asansor_1` ile işaretleyin. **QR referansı** ile konum ve rasterın yukarısından saat yönünde bakış açısı saklanır. Bu işaretler henüz otomatik graf ve QR çıktısı üretmez.

Oda kimliğine bağlı kişi listeleri Git tarafından izlenmeyen `veriler/yerel/kisiler_kat_3.json` dosyasında tutulur. Etiketin **İsim** alanını oda veya bölüm adı için kullanın. Unvanlı eski kayıtlar `python3 betikler/kisi_etiketlerini_ayir.py` ile yerel dizine taşınabilir. Ünvan içermeyen kişi adlarını doğrudan yerel dizine yazın. Numarası eksik odaları listelemek için:

```sh
python3 betikler/numarasiz_odalari_listele.py veriler/pilot/etiketler_kat_3.json
```

Kaynak PDF’ler yerel olarak saklanır ve Git indeksine eklenmez. Hazırlık betiği ve testler depodaki PNG’leri kullanır. Yerel kopya yaklaşımı ek araç ve indirme gerektirmez. PDF’ye ihtiyaç duyan ekip üyelerine dosya ayrıca sağlanır. Git LFS büyük PDF’leri merkezi olarak dağıtabilir, ancak LFS kurulumu ve indirme gerektirir. Önceden yayımlanan PDF’ler ve kişi adları eski Git commit’lerinde kalır.

## Çizim kılavuzu

- **Oda:** Plandaki veya kapı tabelasındaki numarayı **Oda numarası** alanına yazın. Aramanın ana anahtarı oda numarasıdır. 3. kat taslağında 19 oda numarası eksik.
- **Koridor:** **Koridor çizgisi** aracıyla yürünebilir hattın ortasını çizin. Dönüşte köşe ekleyin. Birleşmesi gereken çizgileri birbirine değdirin ya da kesiştirin. T bağlantısında yan çizginin ucunu ana çizginin üstüne koyun. Varsayılan `snap_px` değeri 15 pikseldir. Yakın uçlar birleştirilebilir ve yakın uç ana çizgiye izdüşürülebilir. Birleşmemesi gereken çizgileri ayrı tutun.
- **Kapı:** Tek noktayı açıklığın koridora bakan tarafına koyup odaya ve varsa çizilmiş koridor çokgenine bağlayın. Bir oda için birden fazla kapı çizilebilir. Her kapıyı ayrı işaretleyin.
- **Merdiven ve asansör:** Sahanlığı veya asansör alanını türüne göre çokgen olarak çizin. Graf üreticisi alanı koridora bağlamayı dener. Ayrı kapı etiketi zorunlu değildir. Fiziksel bir kapıyı göstermek gerektiğinde ayrıca işaretleyin. Katlar arası eşleşme için iki katta aynı **Bağlantı grubu** adını kullanın, örneğin `merdiven_a` veya `asansor_1`.
- **QR:** **QR referansı** aracından plan üzerindeki okutma konumunu ve bakış yönünü girin. Yukarı 0°, sağ 90°. Noktayı koridor çizgisine yakın yerleştirin ve yürüyüş doğrultusuna bakacak şekilde işaretleyin.
- **Kaydet:** **Çizimi denetle**, kapısız odaları ve 15 piksel içinde başka çizgiye yaklaşan açık uçları gösterir. Uyarılar kaydı engellemez. **JSON kaydet** ile tam belgeyi indirin. Sayfayı kapatmadan önce son çizimlerinizi kaydedin.

Graf üreticisi aday kat grafını ve varsa kat bağlantılarını ayrı bir JSON olarak verir. Örnek komut:

```sh
python3 betikler/graf_uret.py kat_etiketi.json --cikti aday_graf.json
```

Birden fazla etiket dosyası verildiğinde kat geçişleri aynı bağlantı grubuyla eşleştirilir. `--snap-px` ile piksel toleransı değiştirilebilir. `--olcek kat_3=20` gibi bir değer verilirse kat içi ağırlık metreye çevrilir. Ölçek verilmediğinde kat içi uzunluk `length_px` olarak kalır. Yeni kenarlar saha onayı gerektiren `pilot_candidate` durumundadır.

## Nereden başlamalı?

- [Geliştirme planı ve araştırılan yöntemler](proje_gelistirme_plani.md)
- [Proje yönergeleri](AGENTS.md)
- [Güncel kat planı deneyi ve kısıtları](veriler/islenmis/fef_a_blok_zemin/deney_yontemleri.md)
- [Sınır düzeltmesinin sonuçları](veriler/islenmis/fef_a_blok_zemin/sinir_iyilestirme_raporu.md)
- [Eski → yeni dosya isimleri tablosu](dosya_adlandirma_tablosu.md)
- [Güncel plan üzerinde otomatik graf ve rota](veriler/islenmis/fef_a_blok_zemin/otomatik_graf_ve_rota.png)
- [Önceki sürümün doğruluk değerlendirmesi](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_dogruluk_degerlendirmesi.md)

## Klasörler

| Yol | İçerik |
|---|---|
| `sunucu/uygulama/algoritmalar/` | Dijkstra ile en kısa yol |
| `sunucu/uygulama/kat_planlari/` | Görüntü işleme, sınır ve iskelet grafı |
| `betikler/` | Deneyi çalıştırma |
| `testler/` | Rota, geometri ve sınır regresyon testleri |
| `mobil/` | Flutter istemcisi, Swift sensör köprüsü, Dart testleri ve saha protokolü |
| `veriler/kaynak_kat_planlari/` | Depodaki kat PNG’leri ve yerel PDF kopyaları |
| `veriler/islenmis/fef_a_blok_zemin/` | Güncel görseller, JSON graf ve raporlar |
| `veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/` | Sınır düzeltmesinden önceki deneyler |

## Çalıştırma

Proje kökünden, mevcut Anaconda ortamıyla; kurulum/indirme gerekmez:

```sh
python3 betikler/kat_plani_deneyi.py
python3 betikler/kat_plani_deneyi.py --automatic
python3 betikler/kat_plani_deneyi.py --improved
python3 -m unittest discover -s testler -v
```

İlk komut manuel karşılaştırma grafını, ikincisi tarihsel otomatik aday grafı üretir. `--improved` eski çıktıları yazmadan engel açıklığı denetimli yeni aday ağı üretir; yalnızca açıkça onaylı kenarlarla rota yetkisi verir. Şu anda onaylı kenar yoktur. Standart `--help`, `--pdf`, `--review`, `--output`, `--raster`, `--start`, `--goal`, `--automatic` seçenekleri korunmuştur. `--start` ve `--goal` manuel akış içindir. PDF ilk sayfası macOS `sips` ile rasterleştirilir; diğer platformda mevcut raster `--raster` ile verilebilir. Çözünürlük ve kırpma inceleme girdisiyle uyuşmalıdır. `--output` kullanıldığında manuel karşılaştırma istatistiği için o dizinde manuel graf da bulunmalıdır; bulunmazsa otomatik graf yine üretilir, karşılaştırma alanı eklenmez.

Otomatik graf **yürünebilir alan adayıdır**, fiziksel geçiş doğrulaması değildir. Kapılar ve kat geçişleri doğrulanmamıştır; belirsiz kenarlar örnek rotaya alınmaz. Ölçek bilinmediğinden bütün uzunluklar pikseldir. JSON alan adları, Python fonksiyonları ve CLI seçenekleri uyumluluk için korunmuştur; dosya ve klasörler ASCII Türkçe snake_case adlandırılmıştır.

İşlem sırasında eski kaynak yolunda yeniden oluşan farklı PDF, `veriler/kaynak_kat_planlari/fef_a_blok_zemin_sonradan_eklenen_plan.pdf` adıyla ayrı korunmuştur. Kullanıcı tercihiyle mevcut deneyin ana kaynağı değiştirilmemiştir.

## Yerel kat planı etiketleme arayüzü

```sh
python3 betikler/kat_plani_etiketleme.py
```

Tarayıcıda **http://127.0.0.1:8765** adresini açın. Port doluysa `--port 8766` kullanabilirsiniz. Sunucuyu terminalde `Ctrl+C` ile durdurun. Flask geliştirme sunucusu yalnızca yerel bilgisayara bağlanır; yayınlama veya internet bağlantısı gerekmez. Kurulu Flask/Pillow/NumPy/SciPy kullanılır; paket indirilmez. Bu, mobil uygulama veya çok kullanıcılı bir sunucu değildir.

**Ek bina pilotu:** “Ek bina planı” listesinden Zemin, 1. kat veya 2. katı seçip “Ek bina planını aç” düğmesine basın. Araç ilgili PNG'yi açar ve varsa navigasyona aktarılmış kat etiketlerini yükler. Bilgisayarınıza indirdiğiniz etiket belgesini “JSON aç” ile açabilirsiniz.

1. **Görsel yükle:** PNG, JPEG veya WebP açın. PDF için önce raster görsel hazırlayın; arayüzde PDF rasterleştirme yoktur. Bina ve katı yazın. Araç bu alanları herhangi bir fakülteye sabitlemez.
2. **Oda/koridor çokgeni:** Köşeleri tıklayın; “Çizimi bitir” veya Enter ile tamamlayın. Koridor merkez çizgisi için “Koridor çizgisi” seçin. “Son noktayı geri al” çizim sırasında son köşeyi kaldırır; Esc çizimi iptal eder.
3. **Kapı noktası:** Konumu tıklayın. “Seç / kaydır” ile işareti seçip ilişkili oda/alan ve koridor **çokgenini** seçin. Çizgi koridora otomatik genişlik verilmediğinden kapı bölge eşleştirmesinde çokgen gerekir. Henüz eşleşmeyen kapı da aday olarak kaydedilebilir.
4. **Bilgileri uygula:** Kimlik, oda numarası, isim, tür ve manuel doğrulama durumunu düzenleyin. Değişiklikleri bu düğmeyle uygulayın. Bina/kat belgeye aittir ve kayıtta etiketlere aktarılır. Odalar, açık alanlar ve merdivenler farklı türler olarak saklanabilir.
5. **Düzenleme:** “Seç / kaydır” modunda şekli seçin; beyaz köşe tutamaçlarını sürükleyin. Kapı noktasını aynı şekilde taşıyabilirsiniz. Geometri değişince manuel onay kaldırılır. Seçileni silmek, o bölgeye bağlı kapı eşleşmesini de kaldırır. Fare tekerleği yakınlaştırır; boşluk + sürükle veya seçim modunda boş zemini sürükleme kaydırır. “Plana sığdır” görünümü sıfırlar.
6. **JSON kaydet / JSON aç:** JSON tarayıcının indirme klasörüne kaydedilir; görselin tamamı dosyanın içindedir. Aynı dosya açıldığında plan, metadata ve etiketler birlikte geri gelir. Tam etiket belgesini saklayın; yalnızca graf referansı düzenleyicide yeniden açılacak belge değildir. Sayfa kapanınca kaydedilmeyen çalışma kaybolur; otomatik kalıcı kayıt yoktur.

**Renkler:** Otomatik aday mavi, manuel inceleme bekleyen turuncu, manuel doğrulanmış yeşildir. FEF test düğmesi eski deneyden manuel zarflar ile otomatik kapı boşluğu adaylarını birlikte açar; kullanılması zorunlu değildir. Yeni görsel açmak mevcut etiketleri yeni plana taşımaz. Otomatik alan tanıma bu arayüz tarafından çalıştırılmaz; dışarıdan gelen `provenance='automatic'` etiketleri gösterilebilir.

**Graf uyumluluğu:** Tam belgenin `regions`, `doors`, `corridor_lines` koleksiyonları vardır. Bölge `polygon`, kapı `xy` ve `regions`, doğrulama `verification_status`, kaynak `provenance` alanları mevcut modele karşılık gelir. Koordinatlar yüklenen rasterin sol üstünden, orijinal boyutta tam sayı pikseldir. Yakınlaştırma koordinatları değiştirmez. Poligonların sıfır alanlı veya kendiyle kesişiyor olması, görsel dışı noktalar ve bozuk kapı ilişkileri kayıtta reddedilir. Oda–koridor sınırlarının mimari doğruluğu otomatik doğrulanmaz.

“Graf referansını indir” mevcut `bolge_kapi_modeli(graph, reference, image_size, walkable)` fonksiyonuna uygun referans üretir. Çizgi koridorlar `corridor_lines` içinde ayrı kalır; poligona dönüştürülmez. Eşleştirilmemiş kapılar ayrı tutulur. Görsel boyutu ve SHA-256 özeti referansa eklenir; farklı bina/katın grafı veya farklı kırpma ile karıştırılmamalıdır. Çıktı, mevcut deneyin tam `--review` yapılandırmasının yerine doğrudan geçmez; uygun görsel/graf ile `region_door_reference` alanına bilinçli olarak aktarılabilir. Mevcut proje girdileri otomatik değiştirilmez.

Arayüzde “manuel doğruladım” seçmek **graf kenarı açmaz**. Dışa aktarılan kapılarda `approach_nodes=null`, `geometry=null`, `routable=false` tutulur; mevcut kapı/alan onayı, yaklaşım geometrisi ve engel kontrolü hâlâ gerekir. Fiziksel genişlik ve saha durumu bu araç tarafından doğrulanmaz.

Testler:

```sh
python3 -m unittest discover -s testler -v
node testler/test_etiketleme_arayuzu.js
```

Python testleri sunucu, görsel/JSON doğrulama, eşleştirme, örnek veri ve onaylı kapının dahi otomatik graf geçişi açmaması dahil 24 testi kapsar. Node testi paket gerektirmeyen bir DOM taklidiyle çizim, ardışık işaretleme, eşleştirme, onay, zoom koordinatları ve silmeyi denetler. Gerçek tarayıcıda görsel/dokunmatik uyumluluk testi bu oturumda yapılamadı; DOM testi tarayıcı render kontrolünün yerine geçmez.
