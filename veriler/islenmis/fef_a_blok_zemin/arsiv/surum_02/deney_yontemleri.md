> ARŞİV — Sürüm 02, sınır düzeltmesinden önceki deney. Dosya/yol adları Türkçeleştirilmiştir; sayısal bulgular bu eski sürüme aittir. Güncel yöntemler için [güncel deney belgesine](../../deney_yontemleri.md) bakın.

> ARŞİV — Sürüm 02, sınır düzeltmesinden önceki deney. Dosya/yol adları Türkçeleştirilmiştir; sayısal bulgular bu eski sürüme aittir. Güncel yöntemler için [güncel deney belgesine](../../deney_yontemleri.md) bakın.

# FEF A Blok Zemin Kat — kat planı prototipi

Güncel otomatik çıkarım aşağıdaki “Otomatik iskelet grafı” bölümündedir. İlk deney bölümleri, korunan manuel karşılaştırma grafını açıklar.

Bu deney tam bina navigasyonu, otomatik oda tanıma veya sahada doğrulanmış yönlendirme değildir. İncelenen kaynak acil durum ve yangın tahliye planıdır. README.md bulunmadığından mevcut proje_gelistirme_plani.md okunmuştur. Mevcut en_kisa_yol.py boştu; Dijkstra bu görevde uygulandı. Mobil uygulama ve canlı takip geliştirilmedi. Paket indirilmedi veya kurulmadı.

## Çalıştırma

Proje kökünde mevcut ortamla:

```sh
/opt/anaconda3/bin/python betikler/kat_plani_deneyi.py
/opt/anaconda3/bin/python -m unittest discover -s testler -v
```

Python tarafında Pillow, NumPy ve SciPy kullanılır. PDF ilk sayfası macOS'un kurulu `sips` aracıyla rasterleştirilir. Başka platformda önceden rasterleştirilmiş ilk sayfa `--raster sayfa.png` ile verilebilir. `--pdf`, `--review`, `--output`, `--start`, `--goal` seçenekleri vardır. Çok sayfalı PDF işleme bu prototipte desteklenmez. Yeni plan için kırpma, raster boyutu, koridor bölgeleri, düğümler ve bağlantılar yeniden incelenip ayrı review JSON dosyasına yazılmalıdır. Koordinatlar başka çözünürlüğe otomatik taşınmaz; uyuşmazlıkta işlem durur.

## Görsel inceleme ve kapsam

1191×842 piksellik sayfada ana plan [290,130,915,610] kutusuna kırpılmıştır (sağ ve alt sınır hariç). Başlık, logolar, lejant, talimatlar ve küçük yerleşke görseli dışarıda bırakılmış; dış acil merdiven korunmuştur. Kırpılmış plan 625×480 pikseldir. Graf koordinatlarının başlangıcı bu görselin sol üstüdür; x sağa, y aşağı artar. Sayfa koordinatına dönüş için x'e 290, y'ye 130 eklenir.

Duvarlar koyu çizgilerle, kolonlar dolu dairelerle gösteriliyor. 024, 025 ve 026 etiketli alanlar, üst merkezde WC bölmeleri, solda iç merdiven ve altta dış acil merdiven görülüyor. Oda sınırlarının tamamı ve kapı kanatları açık seçik değil. Merkezde sembolle örtülen kare çekirdek asansör adayıdır; asansör olduğu kesinleştirilmemiştir. Engelli asansörü sembolünün lejantta bulunması, planda konumunun doğrulandığı anlamına gelmez.

## Otomatik ve elle yapılan işlemler

- PDF rasterleştirme, kırpma, maske üretimi, kenarların piksel kontrolü, ağırlık hesaplama, Dijkstra, JSON ve görsel çıktılar otomatik çalışır. PDF SHA-256 özeti graf dosyasında kayıtlıdır ve işlem sonunda kaynak değişmediği kontrol edilir.
- Koyu ve nötr renkli pikseller eşiklenir; 10 pikselden küçük bağlı bileşenler elenir; engeller 2 piksel genişletilir. Açık gri taramalar çoğunlukla elenir. Bu maske semantik duvar tespiti değildir: yazı ve sembol kenarları kalabilir, açık renkli engeller kaçabilir.
- Yürünebilir alan adayları, **elle sınırlandırılmış iki koridor bölgesi** içinde engel olmayan piksellerdir. Tüm beyaz pikseller yürünebilir kabul edilmez. Odalar ve dış alanlar otomatik bağlanmaz. Otomatik kapı, oda veya merdiven sınıflandırıcısı geliştirilmedi.
- Altı merkez çizgisi düğümü ve beş bağlantı plan görseli üzerinden elle seçildi. Bağlantılar piksel boyunca örneklenerek aday maskesiyle çakışma kontrolünden geçirildi. Bu nedenle graf yarı otomatik ve sınırlı bir alt graftır; otomatik topoloji çıkarımı değildir.
- `plan_reviewed`, yalnızca plan üzerinden görsel incelemeyi ifade eder; saha doğrulaması değildir. `field_verified=false`. Dijkstra yalnızca bu durumdaki bağlantıları kullanır; belirsiz bağlantıları dışlar.
- Yeşil oklar ne segmentasyon tohumu ne de graf yönü olarak kullanıldı. Örnek yatay rota, okun dönüş yaptığı yerin doğusuna uzanır. Graf çift yönlüdür; gerçek erişim kısıtları henüz doğrulanmamıştır.

## Sonuç ve dosyalar

`manuel_rota.json`: start → junction → east_mid → goal; toplam 400 crop_pixel. Gerçek ölçek yoktur ve metre mesafesi verilmez. Bu, yalnızca tanımlı koridor alt grafının en kısa yoludur; tüm binadaki en kısa yol iddiası yoktur. Başlangıç/hedef örnek koridor noktalarıdır, QR veya oda kimliği değildir.

- `pdf_ilk_sayfa.png`: orijinal ilk sayfanın rasteri.
- `kirpilmis_kat_plani.png`: açıklamalardan ayrılmış gerçek plan.
- `koyu_engel_maskesi.png`: beyaz pikseller olası engel/güvenlik payıdır.
- `manuel_bolgelerde_gecis_adaylari.png`: beyaz pikseller inceleme bölgesi içindeki geçiş adaylarıdır; doğrulanmış serbest alan değildir.
- `manuel_navigasyon_grafi.json`: düğümler, kenarlar, piksel ağırlıkları, koordinat sistemi, kaynak özeti ve belirsizlikler.
- `manuel_rota.png`: gerçek plan üzerinde mor rota, mavi START, turuncu GOAL, camgöbeği diğer graf kenarları, kahverengi U işaretleri.
- `manuel_rota_tam_sayfa.png`: aynı sonucun tam PDF sayfası üzerinde gösterimi.
- `../../floor_plans/fef_a_blok_zemin_manuel_inceleme.json`: elle yapılan incelemenin düzenlenebilir girdisi.

## Manuel doğrulama gereken noktalar

| İşaret | Konu | Graf durumu |
|---|---|---|
| U1 | 024 giriş açıklığı ve erişim yönü | Oda bağlantısı yok |
| U2 | 025 giriş açıklığı ve alan sınırı | Oda bağlantısı yok |
| U3 | 026 giriş açıklığı | Oda bağlantısı yok |
| U4 | İç merdiven erişimi ve bağlandığı kat | Kat bağlantısı yok |
| U5 | Örtülmüş çekirdeğin işlevi, olası asansör ve kapısı | Bağlantı yok |
| U6 | Dış acil merdiven eşiği, kapısı, kullanılabilirliği | Merdivene rota yok |
| U7 | WC girişleri ve erişilebilirlik | Oda bağlantısı yok |

İşaret koordinatları inceleme bölgelerini gösterir; kesin kapı koordinatları değildir. Koridorların gerçek kullanım durumu, kilitli kapılar, geçici engeller, erişilebilir genişlikler ve planın güncelliği sahada kontrol edilmelidir. Piksel güvenlik payı fiziksel insan genişliği değildir.

## Kontroller

Üç unittest testi: alternatif ağırlıklı rotada doğru seçim ve belirsiz kısayolun dışlanması; ulaşılamayan/bilinmeyen noktalar ve negatif ağırlık reddi; sentetik duvar ve sınır kontrolü; gerçek grafın maske kontrolü ve yapay engel eklendiğinde reddedilmesi. Çıktı görseli ayrıca açılıp plan üzerindeki rota incelendi. Bu kontroller fiziksel geçiş doğruluğunu kanıtlamaz.


## Otomatik iskelet grafı — ikinci deney

### Yeniden kullanım ve değişiklikler

Yeni kaynak kod dosyası veya klasör eklenmedi. `goruntu_isleme.py` içine `automatic_space` ve `skeleton_graph` eklendi; mevcut betiğe `--automatic` dalı eklendi. PDF okuma, kırpma, maske yardımcıları ve Dijkstra yeniden kullanılıyor. Önceki `manuel_navigasyon_grafi.json`, `manuel_rota.json`, `manuel_rota.png`, `manuel_rota_tam_sayfa.png` ve review JSON otomatik dal tarafından değiştirilmez. Grafın SHA-256 özeti otomatik grafın `comparison` alanında saklanır ve testte denetlenir. Otomatik dal ortak `pdf_ilk_sayfa.png` ve `kirpilmis_kat_plani.png` rasterlerini yeniden üretir.

```sh
/opt/anaconda3/bin/python betikler/kat_plani_deneyi.py --automatic
/opt/anaconda3/bin/python -m unittest discover -s testler -v
```

Mevcut Anaconda ortamında scikit-image bulundu; paket kurulmadı. Manuel `--start` ve `--goal` seçenekleri yalnızca önceki akış içindir; otomatik deney başlangıç/hedefini görüntüden çıkan en büyük bağlı bileşenin koordinat toplamı uçlarından kendisi seçer. Bunlar gerçek giriş/oda hedefi değildir.

### Görüntüden yapılan işlemler

1. Koyu nötr piksellerden 25 piksel uzunluklu yatay/dikey morfolojik açma ile yapısal çizgi adayları çıkarılır. Mevcut koyu engel maskesi korunur; yeşil dışındaki renkli semboller, altında geometri gizleyebileceğinden engel sayılır. Yeşil tahliye okları yön veya geçiş tohumu olarak kullanılmaz.
2. Yapısal çizgilerin dışbükey zarfı olası ana plan alanını verir. Görüntü genişliğinin %60'ından fazla yatay çizgi içeren ilk/son satırla dikey sınırlandırılır. Böylece çıkıntı yapan dış merdivenin iki yanındaki üçgen dış alanlar çıkarılır. Bu yöntem genel bir iç mekân sınıflandırıcısı değildir; girintili veya farklı planlarda zarf dış alan içerebilir.
3. Zarf içindeki engel olmayan alanlara 3 piksel yarıçaplı morfolojik açma uygulanır. Dar boşluklar ve gürültü azaltılır; engeller sonrasında tekrar çıkarılır. Açma gerçek dar kapıları da kaybettirebilir. Bu bir **serbest alan adayı** maskesidir; oda/koridor sınıfları ayrı tanınmıyor.
4. Hizalı duvar parçaları arasındaki boşluklar, 35 piksellik yatay/dikey kapama farkıyla aranır. Boyutu 6–34 piksel ve ince boyutu en çok 10 piksel olan bileşenler kapı **adayıdır**. Kapama yalnızca boşluk önermek için kullanılır; rota maskesinde duvar silmez veya bağlantı açmaz. Aday çevresindeki 3 piksellik bölge belirsizdir.
5. scikit-image `skeletonize` ile serbest alan tek piksel kalınlığına indirilir. İskelet komşuluk derecesi 1 olan noktalar uç, 2'den büyük olanlar kavşak olur. Zincirlerin 3 piksel toleranslı geometrik sadeleştirmesinden dönüş düğümleri çıkarılır. Kapalı döngüler için otomatik bir çevrim düğümü eklenir. İzole noktalar ve ayrı bileşenler kaybolmaz.
6. Kenarlar, düğümler arasındaki **tam iskelet piksel zincirini** `geometry` alanında taşır. Çizim ve ağırlık bu zincire dayanır; düğümler arasına duvarı kesebilecek düz kestirme çizilmez. Çapraz köşe geçişinde iki yan pikselin de açık olması gerekir. Her kenar segmenti maskeye karşı kontrol edilir; çakışma varsa işlem hata verir.
7. Aday boşluk bölgesine dokunan kenarlar `uncertain` olur; örnek rotada kullanılmaz. Diğerleri `raster_checked` olur. Dijkstra'nın varsayılanı halen yalnızca `plan_reviewed`; otomatik deney açıkça `allowed_statuses=('raster_checked',)` ile aynı algoritmayı çağırır. Otomatik bir kenar hiçbir zaman `plan_reviewed` etiketi almaz.

### Gerçek sonuçlar ve karşılaştırma

| Ölçüm | Korunan manuel graf | Otomatik aday graf |
|---|---:|---:|
| Düğüm | 6 | 121 |
| Kenar | 5 | 118 |
| Belirsiz kenar | 0 (dar koridor alt grafı) | 2 |
| Önerilen kapı boşluğu | Otomatik tespit yok | 3 |

İskelet 3191 pikseldir. Belirsiz kenarlar dışlandığında izole düğümler dahil 11 graf bileşeni vardır. Bunların arasına tahmini kenarlar eklenmez. Otomatik örnek Dijkstra rotası yaklaşık **704,68 piksel**; metre ölçeği yoktur. Manuel rotadan farklı alanları ve uç noktaları kapsadığı için 400 pikselle uzunluk karşılaştırması bir doğruluk ölçümü değildir. Fazla düğüm de daha iyi doğruluk anlamına gelmez; yazılar, kolonlar, semboller ve geniş oda alanları gereksiz dallar oluşturur.

**Otomatik topoloji manuel koordinatlardan üretilmedi.** Otomatik fonksiyonlar review düğümlerini, bağlantılarını veya koridor poligonlarını almaz. Manuel kalan ortak ön işlem önceki sayfa seçimi ve plan kırpmasıdır. Eşikler/filtre parametreleri geliştirici tarafından seçilmiştir. Önceki graf yalnızca çıktı istatistiği ve karşılaştırma özeti için okunur.

### Çıktılar ve görsel anahtarı

- `otomatik_navigasyon_grafi.json`: otomatik düğümler, tam kenar geometrileri, durumları, piksel ağırlıkları, parametreler, 3 kapı adayı ve karşılaştırma bilgileri.
- `otomatik_rota.json`: yalnızca raster kontrolünü geçen kenarlardan hesaplanan deneysel rota.
- `otomatik_graf_ve_rota.png`: gerçek plan üzerinde mavi ağ/düğümler, kırmızı belirsiz kenarlar, kahverengi kapı adayı kutuları, mor rota, mavi başlangıç ve turuncu hedef.
- `otomatik_yurunebilir_alan_adaylari.png`: beyaz serbest alan adayları; siyah dışlanmış alanlar.
- `otomatik_algilama_katmanlari.png`: gri serbest alan adayı, siyah engel, beyaz dışlanan alan, mavi yapısal çizgi, turuncu belirsiz boşluk çevresi ve mor iskelet.

### Belirsizlikler ve sınırlar

D1 [528,115], D2 [558,137], D3 [468,139] otomatik hizalı çizgi boşluğu adaylarıdır. D2 gibi bir aday kolon/çizgi çıkarımı kaynaklı yanlış pozitif olabilir; kapı kabul edilmemiştir. Geniş 024/025 açıklıkları, çizgi ucu olmayan kapılar ve sembolle örtülen girişler bu dar boşluk filtresince güvenilir bulunamaz. Önceki U1–U7 inceleme notları halen geçerlidir; otomatik tespit sayılmazlar.

Bazı dallar merdiven çizgileri veya WC bölmelerine uzanabilir; bu, o bölümlerin erişilebilirliğini kanıtlamaz. Dış acil merdiven bu ana kat grafında kapsanmaz. Otomatik oda isimlendirme, kapı kanadı tanıma, merdiven/asansör sınıflandırma ve güvenilir koridor semantiği henüz yoktur. Yeşil ok bir duvarı örtüyorsa alttaki gerçek geometri bu rasterden garanti edilemez. Maske kontrolü, **tespit edilen** engellerin kesilmediğini doğrular; kaçırılmış bir duvarın bulunmadığını kanıtlamaz. Bu nedenle tüm otomatik graf adaydır ve saha/plan incelemesi yapılmadan geçerli bina yönlendirmesi sayılmaz.

### Test ve görsel kontrol

Toplam **7 test geçti**. Önceki üç teste ek olarak otomatik kavşak/dönüş ve belirsiz kenarlar, kapalı döngünün korunması, ayrı alanların duvar üzerinden birleştirilmemesi, çapraz kapalı köşenin geçilmemesi, gerçek grafın yeniden üretilebilirliği, tüm kenar geometrilerinin engel maskesi kontrolü, kenar uzunlukları, Dijkstra sonucu, varsayılan rotalamada otomatik adayların reddi ve manuel graf özetinin korunması sınandı. Son otomatik graf görseli açılıp incelendi. Testler geometrik/algoritmik kontrollerdir; kapı tespitinin hassasiyetini ölçen etiketli bir saha veri seti henüz yoktur.
