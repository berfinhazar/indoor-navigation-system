# Oda–kapı–koridor referans modeli — sürüm 05

## Çalıştırma

```sh
/opt/anaconda3/bin/python betikler/kat_plani_deneyi.py --regions
/opt/anaconda3/bin/python -m unittest discover -s testler -v
```

Mevcut `goruntu_isleme.py` ve ortak deney betiği geliştirildi; aynı işlevi yapan yeni modül veya paket eklenmedi. Kaynak, sürüm 04 iyileştirilmiş grafıdır. Yeni mod kayıtlı düğüm ve kenar geometrilerini sınıflandırır; kapı denetimi için mevcut iyileştirme fonksiyonunun güvenlik maskesini yeniden hesaplar. Kaynak PDF, kırpma ve raster özeti uyuşmazsa işlem durur. Eski graf, görsel ve raporların içerikleri korunmuştur; işlem öncesi/sonrası SHA-256 karşılaştırmasıyla denetlendi.

## Manuel referanslar

Referanslar mevcut `veriler/kaynak_kat_planlari/fef_a_blok_zemin_manuel_inceleme.json` girdisinin `region_door_reference` alanındadır. Koordinatlar kırpılmış planın sol üstüne göre piksel cinsindendir.

| Kimlik | Tür | Sınır referansı | Durum |
|---|---|---|---|
| 024 | room_candidate | [178,234]–[268,300] dikdörtgeni | Manuel, pending_review |
| 025 | room_candidate | [12,12]–[268,139] dikdörtgeni | Manuel, pending_review |
| 026 | room_candidate | [443,12]–[614,140] dikdörtgeni | Manuel, pending_review |
| K_MERKEZ | corridor_candidate | [292,15]–[322,300] | Manuel, pending_review |
| K_DOGU | corridor_candidate | [323,252]–[590,285] | Manuel, pending_review |
| K_ALT | corridor_candidate | [12,310]–[614,365] | Manuel, pending_review |

Bunlar **yaklaşık inceleme zarflarıdır**; otomatik tespit veya kesin mimari sınır ölçümü değildir. Özellikle 025 için sadece numaranın bulunduğu üst hacim zarfı tanımlandı; solda aşağı uzanan açık alanın tamamının aynı oda olduğu varsayılmadı. 026'nın iki graf parçası aynı manuel bölge kimliğini paylaşır; bu onları bağlamaz. Koridor zarfları tüm koridor alanını kaplamaz; arada kalan hacimler belirsiz bırakılır. Bir bölge içinde olmak, duvar/kolon piksellerini yürünebilir yapmaz; yalnızca mevcut graf geometrisi etiketlenir.

## Kapı modeli ve bekleyen doğrulamalar

| Kapı kimliği | Önerilen iki bölge | Yaklaşık konum | Durum |
|---|---|---|---|
| KAPI_024 | 024 ↔ K_MERKEZ | [269,245] | Manuel aday, doğrulama bekliyor |
| KAPI_025 | 025 ↔ K_MERKEZ | [269,115] | Manuel aday, doğrulama bekliyor |
| KAPI_026 | 026 ↔ K_DOGU | [468,139] | Manuel aday, doğrulama bekliyor |

Bu eşleştirmeler **önerilen ilişkidir**, keşfedilmiş geçiş değildir. KAPI_026 ile K_DOGU arasında tanımlanmamış ara hacim vardır; bağlanacağı koridor ve yaklaşım yolu ayrıca doğrulanmalıdır. KAPI_026 konumu önceki otomatik D3 adayıyla yakın/aynıdır, fakat aynı yerde olmaları kapıyı doğrulamaz. KAPI_024/025 otomatik bulunmuş kapılar olarak sunulmaz.

Model; bölge çifti, koordinat, `verification_status`, `provenance`, `approach_nodes`, `geometry` ve çalışma sonucunda `routable`/`blocking_reason` alanlarını taşır. Gerçek üç kapının yaklaşım düğümleri ve geçiş geometrisi **null** bırakılmıştır; en yakın düğüme varsayımsal kenar eklenmez.

Geçiş açılması için kapı ve iki bölgenin durumu açıkça `verified` olmalı; yaklaşım düğümleri doğru bölgelere atanmış olmalı; geometri bu düğümlerde başlayıp bitmeli, kapı koordinatını içermeli ve sağlanan yürünebilir maskede tüm segmentleri açık olmalıdır. Kapı etiketi tek başına yeterli değildir. Maske kontrolü fiziksel/saha genişlik doğrulamasının yerine geçmez; CLI geçiş denetiminde önceki merdiven/belirsiz alan ve en az 8 piksel açıklık kısıtlarını taşıyan güvenlik maskesini kullanır. Mevcut gerçek modelde hiçbir kapı onaylı değildir.

## Otomatik bağlantılar ve mantıksal ayrım

Düğüm ve kenarların geometrileri önceki otomatik iskeletten gelir. Manuel poligonlara üyelik **otomatik hesaplanır**. Bu işlem poligonların otomatik bulunduğu anlamına gelmez.

| Bölge | İçindeki düğüm | Tamamen içinde kalan kenar |
|---|---:|---:|
| 024 | 3 | 2 |
| 025 | 15 | 14 |
| 026 | 9 | 7 |
| K_MERKEZ | 11 | 10 |
| K_DOGU | 12 | 11 |
| K_ALT | 52 | 48 |

Her kenarın yalnızca uçlarına değil, **tam piksel geometrisine** bakılır. Geometri tek bir referans bölgesinde kalıyorsa o bölgenin alt grafına alınır. Bölge sınırını aşan veya tanımlanmamış alana giren kenarlar `boundary_or_unassigned_edges` altında korunur; oda–koridor bağlantısı sayılmaz. Birden çok poligonun örtüştüğü piksel de belirsiz kabul edilir.

**39 düğüm atanmadı; 44 kenar sınır aşan/atanmamış kaydına ayrıldı.** Bunlar silinmedi. Alt graflardaki 92 kenar ile ayrılan 44 kenar, kaynak grafın 136 kenarını kayıpsız temsil eder. Kaynak 141 düğüm de alt graflar ve atanmamış düğümlerle korunur. Odaların içindeki aday geometriler ayrı `region_graphs` kayıtlarındadır; koridor grafına otomatik sızmaz. Bölgeler arasında hiçbir kenar kendiliğinden oluşturulmaz; koridor zarflarının birbirine bağlantıları da henüz doğrulanmış değildir.

`door_transitions` şu anda **boştur**. Oda/koridor alt grafları da önceki `pending_review` kenar durumlarını korur. Bu deney 024'e doğrulanmış kullanıcı rotası üretmiş değildir; hedef kimliği ve kapı ilişkisini açıkça temsil edecek veri modelini başlatır.

## Çıktılar

- [Açıklamalı görsel](oda_kapi_koridor_modeli.png): pembe/mor/turuncu manuel oda zarfları ve oda içi aday ağ; mavi manuel koridor zarflarındaki otomatik aday ağ; kırmızı kapı adayları; gri sınır aşan veya atanmamış geometri. Gri çizgiler geçerli koridor bağlantısı değildir. Lejant planın altında bulunur.
- [Bölge/kapı modeli ve alt graflar](oda_kapi_koridor_modeli.json): bölgeler, kapılar, üyelikler, ayrı alt graflar, korunmuş sınır aşan kenarlar ve boş kapı geçiş listesi.

## Testler ve kısıtlar

Önceki 15 test korundu; 4 test eklendi, **19 test geçti**. Yeni testler:

1. Kaynakta onaylı bir sınır aşan kenar bulunsa bile onaysız kapıdan oda–koridor geçişi açılmaması.
2. Sentetik doğrulanmış kapıda doğru yaklaşım ve açık geometriyle Dijkstra bağlantısı; araya duvar eklendiğinde, maske verilmediğinde veya bölge onaysızken geçişin reddi.
3. Var olmayan bölgeye kapı referansının reddi.
4. Gerçek grafın düğüm/kenar sayılarının kayıpsız ayrılması, üç gerçek kapının kapalı kalması ve önceki çıktıların değişmemesi.

Sentetik testteki onaylar gerçek inceleme girdisine yazılmaz. Otomatik oda sınırı çıkarımı, OCR ile numara tanıma, kapı kanadı tanıma ve otomatik güvenilir oda–kapı–koridor ilişkisi henüz uygulanmamıştır. Yeni model manuel referans ve ihtiyatlı geometrik ayrım prototipidir.
