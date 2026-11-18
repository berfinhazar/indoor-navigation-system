> ARŞİV — Sürüm 02, sınır düzeltmesinden önceki deney. Dosya/yol adları Türkçeleştirilmiştir; sayısal bulgular bu eski sürüme aittir. Güncel yöntemler için [güncel deney belgesine](../../deney_yontemleri.md) bakın.

# FEF A Blok Zemin Kat — doğruluk ve navigasyon değerlendirmesi

Bu değerlendirme mevcut kaynak kod, otomatik_navigasyon_grafi.json/PNG, gerçek plan rasteri ve deney_yontemleri.md üzerinden yapıldı. Algoritma, kaynak kod, testler, manuel/otomatik graf ve eski çıktılar değiştirilmedi. Yeni paket kurulmadı. Yalnızca bu rapor, graf_degerlendirme_olcumleri.json ve iki analiz görseli eklendi. Sayısal analiz geçici bir Python betiği ile yürütüldü; üretim akışı çalıştırılarak eski çıktılar yeniden yazılmadı.

## Kullanılabilirlik kararı

**Mevcut graf, kontrollü geometrik deney için kullanılabilir; bina içinde güvenilir uçtan uca navigasyon için henüz uygun değil.** En kritik bulgu, gerçek alt koridorun sınır kestirimiyle silinmesi ve iki dış alanın yürünebilir aday olarak kalmasıdır. Maske içinde olmak, binada yürünebilir olmakla eşdeğer değildir. Kapılar, merdivenler ve oda/koridor kimlikleri doğrulanmamıştır. Mevcut Dijkstra matematiksel graf üzerinde çalışıyor; temel sorun yol algoritmasından önce harita/topoloji üretimindedir.

## 1. Bağlantılılık

İki farklı sayı birbirinden ayrılmalıdır: **118 kenarın tümüyle ham graf 9 bileşen**, yalnızca 116 raster_checked kenarla örnek rota grafı **11 bileşen**. uncertain etiketli 2 kenar analizde sayıldı, hiçbir rota denemesinde kullanılmadı. Dijkstra varsayılan plan_reviewed filtresiyle otomatik grafın farklı düğümleri arasında rota vermez; aşağıdaki deneyler açıkça raster_checked filtresiyle yapıldı.

### Rotada kullanılmasına izin verilen kenarlarla bileşenler

Kimlikler bu değerlendirmeye aittir; büyükten küçüğe, eşitlikte düğüm kimliğine göre sıralanmıştır.

| Bileşen | Düğüm | Kenar | Derece-1 uç | Bölge ve kopukluk nedeni |
|---|---:|---:|---:|---|
| C1 | 86 | 91 | 19 | Ana aday ag; odalar ve koridorlar karisik. Alt koridor sinir kesimi nedeniyle yok. |
| C2 | 9 | 8 | 4 | WC/renkli sembol cevresi: acma oncesi C1 ile ayni maske bileseni; morfolojik acma dar baglantiyi kesiyor. |
| C3 | 7 | 6 | 4 | 026 sol bolum; D3 belirsiz kenar filtresi ayiriyor. |
| C4 | 4 | 3 | 3 | 026 sag bolum; D1 bosluguna dokunan D1-D2 yatay kenar filtresi ayiriyor. |
| C5 | 3 | 2 | 2 | Elektrik sembolu/duvar arasindaki ince bolge; acma oncesinde de ayri. Fiziksel gecis islevi belirsiz. |
| C6 | 2 | 1 | 2 | WC bolmesi: acma oncesi C1 ile ayni bilesen; dar/ortulu gecis acmada kayboluyor. |
| C7 | 2 | 1 | 2 | WC bolmesi: acma oncesi C1 ile ayni bilesen; dar/ortulu gecis acmada kayboluyor. |
| C8 | 2 | 1 | 2 | WC bolmesi: acma oncesi C1 ile ayni bilesen; dar/ortulu gecis acmada kayboluyor. |
| C9 | 2 | 1 | 2 | Uyari sembolu/kolon yaninda ince ada; acma oncesi C1 ile ayni bilesen, morfoloji ayiriyor. |
| C10 | 2 | 1 | 2 | Sol dis duvar girintisinde dis alan: disbukey zarf kaynakli yanlis pozitif. |
| C11 | 2 | 1 | 2 | Sag dis duvar girintisinde dis alan: disbukey zarf kaynakli yanlis pozitif. |

Toplam: 121 düğüm, 116 kullanılabilir aday kenar; 44 derece-1 uç, **0 izole düğüm**. Derece-1 uçlar gerçek fiziksel çıkmaz olarak yorumlanmamalı: kısa iskelet dalları, sınır kesimi ve belirsiz kenar filtresi de uç üretir.

### Tüm kenarlarla ham bileşenler

| Ham bileşen | Düğüm | Kenar | Görüntü bölgesi / rota bileşenleri |
|---|---:|---:|---|
| H1 | 97 | 102 | C1, C3, C4 |
| H2 | 9 | 8 | C2 |
| H3 | 3 | 2 | C5 |
| H4 | 2 | 1 | C6 |
| H5 | 2 | 1 | C7 |
| H6 | 2 | 1 | C8 |
| H7 | 2 | 1 | C9 |
| H8 | 2 | 1 | C10 |
| H9 | 2 | 1 | C11 |

Ham grafta 40 derece-1 uç vardır. E35 (0 tabanlı kenar indeksi, a83–a84, 34 px) ve E38 (a85–a86, 30 px) çıkarılınca 4 yeni uç oluşur. D3 bölgesindeki E35 C3’ü ana bileşenden, D1 bölgesindeki E38 C4’ü C3’ten ayırır. D2 adayı tek başına bir ek graf kopukluğu oluşturmuyor. Kapı adayları doğrulanmadığından bu ayrımlar düzeltilmemelidir.

### Uç düğümlerin tam listesi

- C1: a13, a22, a31, a32, a36, a4, a40, a42, a46, a49, a51, a6, a64, a7, a70, a72, a73, a84, a9.
- C2: a17, a24, a3, a30.
- C3: a15, a8, a83, a85.
- C4: a10, a34, a86.
- C5: a37, a39.
- C6: a0, a5.
- C7: a1, a11.
- C8: a16, a2.
- C9: a43, a47.
- C10: a44, a61.
- C11: a45, a62.

Tüm bileşen üyeleri, kenar indeksleri, sınır kutuları ve ham graf uçları graf_degerlendirme_olcumleri.json içindedir.

### Kopuklukların kaynağını ayırma

- Morfolojik açma öncesi aday maske 17 bileşenli, sonrası 9 bileşenlidir. Bu azalma kopukluk oluşmadığı anlamına gelmez: küçük adalar silinirken büyük bir bileşen de parçalanıyor. C2, C6, C7, C8 ve C9 açma öncesinde C1 ile aynı bağlı bileşenin içindedir. Bu parçaların ayrılması iskeletleştirmeden önce meydana geliyor. Genişletilmiş sembol engelleri/duvarlar ve 3 piksel açma dar bağlantıları kesiyor; bu piksel bağlantılarının gerçekte kapı olup olmadığı ise bilinmiyor.
- Serbest maskede 4-komşuluk ve 8-komşulukla 9 bileşen, tüm kenarlı iskelet grafında da 9 bileşen var. Bu veri için ilave bileşen kopmasının iskelet izleme aşamasından geldiğine dair bulgu yok. Bu sonuç bütün iskelet geometrisinin doğru olduğunu göstermez.
- C5 açma öncesinde de ayrıdır; elektrik uyarısı, çekirdek ve duvar arasındaki ince bölgedir. Gerçek kapalı bölme ile açıklama sembolünün yarattığı engeli bu rasterden kesin ayıramıyoruz.
- C10/C11 fiziksel dış duvarın dış tarafındaki girintilerdir. Kopukluğu gidermek değil, bu adayları dışlamak gerekir. Dışbükey zarf binanın girintilerini doldurduğundan hata oluşuyor.
- Alt koridor graf içinde başka bileşen olarak bile yoktur. Uzun yatay satır filtresi y=6…304 aralığını sınır seçiyor. y=301…304 iç duvarı 578 koyu yatay piksel içerirken gerçek alt dış duvar y=370…373 yalnızca 318 piksel içeriyor. Eşik 625×0,6=375 olduğu için dış duvar eleniyor, iç duvar katın alt sınırı seçiliyor. Önceki raporda dış alanların çıkarıldığı ifadesi bu nedenle fazla geniştir: alt koridor da kaybedilmiş, yan girintiler ise kalmıştır.

## 2. Geometrik ve fiziksel doğruluk

### Maske tutarlılığı

- 121/121 düğüm mevcut serbest alan maskesi içindedir. 118 kenarın tüm piksel segmentlerinde maskeye aykırı geçiş bulunmadı. Kenar uçları düğüm koordinatlarıyla eşleşiyor ve ağırlıklar geometri zincir uzunluklarıyla tutarlı.
- Bu kontrol aynı algoritmanın ürettiği maske üzerinde yapıldığı için bağımsız fiziksel doğruluk testi değildir. **Tespit edilmiş koyu duvar maskesi kesilmiyor; tüm gerçek duvarların doğru algılandığı veya bütün yolların yürünebilir olduğu kanıtlanmış değil.**
- C10/C11’deki dört düğüm (a44, a61, a45, a62) ve iki kenar (E63, E64) görsel incelemede bina dışındadır. Böylece maskeye uygunluk kontrolünden geçen somut yanlış pozitifler bulunmuştur. Bu dört düğüm en azından fiziksel iç alan üyeliği bakımından reddedilmelidir; bu sayı genel hata oranı değildir.
- İç merdiven çizgileri açık gri olduğundan rota ağı bunları serbest alanın parçası sayabiliyor. C1’in merdiven içine giren döngüsü aynı düzlemde yürünebilir bir koridor gibi değerlendirilemez. Uyarı sembolleri çevresindeki ince adalar da erişilebilir alan olarak doğrulanmamıştır.

### Merkez hattı

Merkez koridorun görünen düz kısmında iskelet makul bir ekseni izliyor. Bununla birlikte kullanılan skeletonize, geometrik orta eksen/medial axis garantisi vermez; geniş hacimlerde kolonlar ve yazılar dallanmayı belirler. Oda içi dallanmalar gerçek koridor kavşakları değildir.

Önceki **manuel** merkez çizgisine göre yardımcı ölçüm: x=310, y=40…288 referansının iskelete en yakın piksel uzaklığında medyan 2 px, %95 dilim 13 px; y=270, x=310…560 doğu referansında medyan 1 px, %95 dilim 11 px. Bu ölçüm en yakın herhangi bir iskelet dalına uzaklıktır; doğru koridor eşleşmesini garanti etmez ve manuel referans gerçek ölçülmüş merkez hattı değildir. Alt referans x=310, y=305…340 için maske kapsamı %0’dır. Fiziksel ölçekte doğruluk/koridor genişliği bilinmiyor.

### Gereksiz düğümler ve şüpheli bağlantılar

16 kenar 10 pikselden kısadır; 8’i derece-1 uca dokunan kısa terminal dallardır. Bu, analiz eşiğidir, fiziksel budama kuralı değildir. Örnekler: a12–a13, a14–a15, a32–a33 ve a50–a51 ikişer piksel; a56–a59 ve a66–a67 birer piksel. Komşu iskelet piksellerinin ayrı kavşak düğümleri olması ve yazı/şekil etkileri grafı büyütüyor. Bu bağlantılar otomatik silinmedi; kapı veya gerçek dönüş kaybetmeden sadeleştirme ancak sonraki onaylı çalışmada denenmeli.

Kısa kenarların tamamı ve terminal işaretleri graf_degerlendirme_olcumleri.json içinde. Görselde pembe halkalar bunları, siyah X işaretleri derece-1 uçları gösterir. Kapı adayları çevresindeki E35/E38 kırmızı; C10/C11 fiziksel konum açısından hatalı; merdiven içi ve sembol çevresi ağ parçaları anlamsal açıdan şüphelidir.

### Oda, koridor, kapı

024/025/026 yazıları yalnızca görsel bağlam sağlar; graf oda kimliği taşımaz. Geniş oda alanları ve koridorlar aynı serbest maskede birleşebilir. D1 [528,115], D2 [558,137], D3 [468,139] sadece hizalı çizgi boşluğu adaylarıdır. D1 bir iç bölücü çizginin bitimindeki açık hacim de olabilir; D2 kolon/çizgi maskesi kaynaklı yanlış pozitif olabilir. D3 oda erişimi adayıdır, doğrulanmış kapı değildir. Geniş 024/025 girişleri bu dar boşluk filtresince güvenilir etiketlenmez; dolayısıyla uncertain etiketi olmayan kenar, kapı geçişi içermediği anlamına gelmez.

## 3. Rota deneyleri

Yeni düğüm veya bağlantı eklenmedi; mevcut düğümler görsel bağlama göre **manuel test uçları** olarak seçildi. Bu uç seçimi otomatik tespit sonucu olarak sunulmuyor. Hiçbir uncertain kenar açılmadı.

| Test | Uçlar | Sonuç | Değerlendirme |
|---|---|---|---|
| T1 | a41 → a60 | 60.49 px | Ayni merkez koridor: maskede basarili; saha dogrulamasi degil. |
| T2 | a48 → a69 | 253.30 px | Merkezden dogu yatay koridor adayina gecis; geometrik aday rota. |
| T3 | a83 → a84 | Rota yok | D3 kapisi gerektiren gecis; belirsiz kenar dislandigi icin rota yok. |
| T4 | a85 → a86 | Rota yok | D1 bolgesi yatay gecis; belirsiz kenar dislandigi icin rota yok. |
| T5 | a48 → a24 | Rota yok | WC bolgesine gecis; acma kaynakli maske kopuklugu. |
| T6 | a44 → a61 | 59.83 px | Matematiksel rota var ancak bina disi yanlis pozitif; navigasyonda reddedilmeli. |

T1 yolu: a41 → a48 → a54 → a60. T2 yolu: a48 → a54 → a55 → a105 → a106 → a63 → a68 → a69. İki rota da maske içinde; T1 merkez koridor üzerinde görsel olarak makul, T2 orta açık hacimden doğu tarafına geçiyor ve oda/koridor sınırları doğrulanmadığından fiziksel kullanılabilirliği koşulludur. T6, yalnızca Dijkstra başarısının navigasyon doğruluğu olmadığını gösteren olumsuz kontroldür: **hesaplanabilir ama geçersiz dış alan rotası**.

T3/T4’te kapı adayları geçilebilir sayılmadı. T5’te bağlantı açma/engel üretimi aşamasında kaybolmuş; fiziksel WC erişimi yeniden doğrulanmalı. Alt koridor için seçilecek [310,340] noktası serbest maskede değildir; en yakın a73 düğümüne uzaklığı yaklaşık 52 pikseldir. Bu noktayı otomatik olarak a73’e yapıştırmak eksik koridoru gizler; böyle bir işlem yapılmadı.

## 4. Görseller ve kayıtlar

- degerlendirme_bagli_bilesenler.png: gerçek plan üzerinde C1–C11 renkleri, E35/E38 şüpheli kenarları, 44 derece-1 uç, 3 kapı adayı, kısa kenarlar ve kayıp alt koridor kutusu. İzole düğüm bulunmadığından izole düğüm işareti yok.
- degerlendirme_test_rotalari.png: T1–T6 uçları ve hesaplanabilen rotaların gerçek kenar geometrileri. Rota bulunamayan çiftler sadece uç işaretleriyle gösterilir; aralarına varsayımsal çizgi çekilmez.
- graf_degerlendirme_olcumleri.json: bileşenlerin bütün üyeleri, kenar indeksleri, uçlar, kısa kenarlar, senaryolar, tutarlılık bulguları ve önceden mevcut dosyaların SHA-256 özetleri.
- Bu rapor: graf_dogruluk_degerlendirmesi.md. Mevcut deney_yontemleri.md tarihsel yöntem kaydı olarak korundu.

## 5. İyileştirme sırası — uygulama yapılmadı

1. **Doğrulama referansı oluşturma:** Ana bina dış sınırı, gerçek koridorlar, girişler, kapılar ve merdiven/asansör erişimleri plan/saha bilgisiyle ayrı bir referans olarak işaretlenmeli. Bunlar açıkça manuel doğrulama olmalı. Bağımsız referans olmadan maske testi kendi çıktısını doğrular; duyarlılık/yanlış pozitif ölçülemez.
2. **Dış sınır ve kapsam hatasını giderme:** y=304 kesimini ve C10/C11 dış alanlarını ele almak birinci algoritma önceliği. Aksi halde alttaki gerçek koridor hiç değerlendirilmez, dış alanlar rota alır. Dış kontur ve iç duvar ayrımı, girintileri koruyan iç alan sınırıyla test edilmeli.
3. **Sembol/yazı ile fiziksel engelleri ayırma:** WC sembolleri, uyarılar, merdiven taramaları ve yeşil okların örttüğü geometri ayrı belirsizlik katmanı olmalı. Morfolojik açmanın dar geçişleri yok edip etmediği kapı genişlikleri ve çözünürlüğe göre denetlenmeli. Sadece eşikleri gevşetmek duvar geçişi yaratabilir.
4. **Oda/koridor bölgeleri ve doğrulanabilir kapı bağlantıları:** Kapı adayı ile doğrulanmış kapıyı ayıran model kurulmalı; geniş açıklık ve bölücü duvar bitişleri de değerlendirilmeli. Belirsiz geçişler otomatik bağlanmamalı. D1/D2 yanlış pozitif, 024/025 kaçırma örnekleri regresyon kapsamına alınmalı.
5. **İskelet/topoloji sadeleştirme:** Önce güvenilir serbest alan, sonra bitişik kavşakları birleştirme, kısa dalları semantik korumayla budama, merdiveni normal koridordan ayırma. Bütün kenar geometrileri ve döngüler korunmalı; düz çizgi kestirmeleri duvar kontrolünden geçmeli. Fazla düğümü azaltmak kayıp alt koridor sorununu çözmez.
6. **Navigasyon kabul testleri:** Aynı koridor, farklı koridor, doğrulanmış kapı, kapalı/şüpheli kapı, alt koridor, dış alan reddi ve kat geçişi senaryoları bağımsız referansa karşı ölçülmeli. Düğüm başına geçiş durumu, bağlantı kapsaması, yanlış duvar geçişi ve fiziksel koridor içinde rota oranı raporlanmalı. Sonraki adım ancak bunlardan sonra fiziksel ölçek ve kullanılabilir genişlik değerlendirmesidir. Dijkstra değişimi öncelikli değildir.

## Doğrulama ve koruma

Mevcut 7 unittest testi tekrar çalıştırıldı ve geçti. Düğüm/kenar maskesi, ağırlık ve uç tutarlılığı ayrıca analiz edildi; ihlal bulunmadı. Bu testlerin geçmesi fiziksel doğruluk iddiasını desteklemiyor: C10/C11 ve kayıp alt koridor somut karşı örnekler. Mevcut kaynaklar ve önceden mevcut çıktıların SHA-256 özetleri işlem öncesi/sonrası karşılaştırıldı; değişiklik bulunmadı. Kaynak kodu iyileştirme veya yeni test kodu ekleme işlemi yapılmadı. Sonraki kod değişiklikleri kullanıcı onayı bekliyor.
