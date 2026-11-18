# FEF A Blok Zemin Kat — güncel deney yöntemleri (sürüm 03)

Bu deney gerçek tahliye planından aday navigasyon grafı üretir. [Sürüm 02 yöntemleri](arsiv/surum_02/deney_yontemleri.md) ve [önceki doğruluk incelemesi](arsiv/surum_02/graf_dogruluk_degerlendirmesi.md) arşivdedir; eski sayılar güncel grafı tanımlamaz.

## Girdiler ve koordinatlar

Kaynak: [FEF A Blok Zemin tahliye planı](../../kaynak_kat_planlari/fef_a_blok_zemin_tahliye_plani.pdf). [Manuel inceleme girdisi](../../kaynak_kat_planlari/fef_a_blok_zemin_manuel_inceleme.json) sayfayı, beklenen raster boyutunu, kırpmayı ve manuel karşılaştırma grafını tanımlar. Kaynak PDF değişmedi.

İlk sayfa 1191×842, kırpma [290,130,915,610], plan 625×480 pikseldir. Koordinat başlangıcı kırpılmış görselin sol üstü, x sağa ve y aşağıdır. Tam sayfaya dönüşte [290,130] eklenir. Gerçek ölçek bilinmez; uzunluklar pikseldir. Çok sayfalı PDF desteği yoktur.

## Otomatik işlemler

1. Mevcut `sips` ile PDF rasterleştirme ve tanımlı plan kırpması.
2. Koyu nötr piksellerden engel maskesi; iki piksellik genişletme. Yeşil dışındaki renkli semboller örtülü geometri nedeniyle engel kabul edilir; yeşil oklar yol/tohum/yön kuralı olarak kullanılmaz.
3. 25 piksel uzunluklu yatay/düşey çizgi çıkarımı. Ana kat sınırı her satırdaki dış düşey çizgi uçlarıyla bulunur. En az görüntü genişliğinin yarısı kadar açıklığa sahip, en uzun kesintisiz ve en az 25 satırlık destekli aralık alınır. Dışbükey zarf ve yatay çizgi yoğunluğuyla alt sınır seçimi kaldırıldı. Sınır, engelleri silmez; kapı açmaz.
4. Sınır içinde engeller çıkarılır ve 3 piksel yarıçaplı morfolojik açma yapılır. Bu, oda/koridor sınıflandırması değildir; dar geçiş kaybı olasılığı sürer.
5. Hizalı çizgilerde 35 piksellik kapama farkı ile kapı boşluğu adayları aranır. Boyut filtresi 6–34 piksel, ince boyut en çok 10 pikseldir. Kapama yalnızca aday işaretler; yürünebilir maske üzerinde duvar kaldırmaz. Adayın üç piksel çevresine dokunan kenarlar belirsizdir.
6. `skeletonize` ve komşuluk dereceleriyle uç/kavşak, 3 piksel toleranslı zincir sadeleştirmesiyle dönüş düğümleri çıkarılır. Döngüler korunur. Kenarlar tam piksel zincirini taşır; kestirme düz çizgiler kullanılmaz. Çapraz köşelerde iki yan piksel de açık olmalıdır.
7. Dijkstra yalnızca açıkça `raster_checked` filtresiyle deneysel aday rotayı hesaplar. `uncertain` kenarlar rotaya girmez. Varsayılan Dijkstra halen sadece `plan_reviewed` kenarları kabul eder.

## Manuel ve otomatik ayrımı

Sayfa/kırpma ve parametre seçimi manuel girdidir. Sınır düzeltmesinde elle çizilmiş yeni bir sınır veya koridor eklenmedi. Otomatik işlem manuel altı düğümü, bağlantıları ve koridor poligonlarını kullanmaz. Manuel graf 6 düğüm/5 kenarla karşılaştırma için korunmuştur. Güncel otomatik graf 176 düğüm/180 kenardır; iki belirsiz kenar dışlandığında 9 bileşen vardır. Bağlantı sayısındaki artış kapsama artışını yansıtır, doğruluk artışı ölçümü değildir.

## Çıktılar

| Dosya | Anlamı |
|---|---|
| `pdf_ilk_sayfa.png` | PDF ilk sayfa rasteri |
| `kirpilmis_kat_plani.png` | Başlık/lejantsız gerçek plan |
| `koyu_engel_maskesi.png` | Manuel karşılaştırma akışının engel maskesi |
| `manuel_bolgelerde_gecis_adaylari.png` | Elle tanımlı iki koridor bölgesindeki adaylar |
| `manuel_navigasyon_grafi.json` | Korunan elle incelenmiş alt graf |
| `manuel_rota.json`, `manuel_rota.png`, `manuel_rota_tam_sayfa.png` | Manuel grafın rota sonuçları |
| `otomatik_navigasyon_grafi.json` | Görüntüden çıkan düğüm/kenar ve tam geometrileri |
| `otomatik_rota.json`, `otomatik_graf_ve_rota.png` | Deneysel otomatik rota ve ağ |
| `otomatik_yurunebilir_alan_adaylari.png` | Beyaz: aday serbest alan |
| `otomatik_algilama_katmanlari.png` | Gri: aday alan; siyah: engel; mavi: çizgi; turuncu: boşluk; mor: iskelet |
| `sinir_ve_yurunebilir_alan_karsilastirmasi.png` | Eski/yeni alan farkı ve yeni sınır |
| `sinir_iyilestirme_olcumleri.json` | Sürüm karşılaştırma ölçümleri |
| `sinir_iyilestirme_raporu.md` | Gerekçe, doğrulama ve kalan sorunlar |

## Çalıştırma ve kısıtlar

Komutlar ve klasör rehberi [README.md](../../../README.md) içindedir. Kurulu Pillow, NumPy, SciPy ve scikit-image kullanıldı; yeni paket kurulmadı. On bir test geçiyor.

Yöntem eksenlere paralel dış duvar desteğini varsayar; eğimli veya eksik çizgili, birden çok blok içeren planlarda ana sınırı garanti etmez. Üst/alt sınır eksikliği ve satır profilinin iç duvarları seçmesi başka planlarda incelenmelidir. Oda/koridor sınıflandırması, kapı kanadı tanıma ve merdiven/asansör geçilebilirliği halen yoktur. WC çevresindeki kopukluklar, sembol kaynaklı adalar ve kısa dallar çözülmedi. Tam otomatik ve fiziksel doğrulanmış bina navigasyonu iddiası yoktur. Flutter/canlı takip geliştirilmedi.
