# Kat sınırı ve yürünebilir alan iyileştirmesi — sürüm 03

Bu çalışma, [önceki doğruluk incelemesinde](arsiv/surum_02/graf_dogruluk_degerlendirmesi.md) bulunan alt koridor kaybını ve iki yan dış alan hatasını hedefler. İsimler [adlandırma tablosunda](../../../dosya_adlandirma_tablosu.md) listelendi. PDF içeriği değiştirilmedi; önceki sonuçlar arşivlendi.

## Değişiklik ve gerekçesi

Önceki yöntem dışbükey zarf ile bina girintilerini dolduruyordu. Yatay koyu piksel yoğunluğuyla alt sınır seçimi de y=304 iç duvarını dış duvar sanıyordu. Gerçek alt dış duvarın orta kısmı dış merdivene açıldığı için bu duvar yoğunluk eşiğini sağlayamıyordu.

Yeni `kat_siniri_maskesi`, görüntüden çıkarılan düşey çizgilerin her satırdaki en sol ve en sağ uçlarını kullanır. Görüntü genişliğinin en az yarısı kadar açıklık sağlayan satırlardan en uzun kesintisiz aralık seçilir; en az 25 satır destek gerekir. Destek yetersizse hata verir. Manuel sınır koordinatı eklenmedi. Yeni ana kat aralığı y=6…375'tir. Yan girintilerde profil içeri daralır; dışbükey zarf gibi girintileri doldurmaz. Sınır yalnızca aday alanı kısıtlar, engel maskesinden duvar kaldırmaz veya belirsiz bağlantı açmaz.

Engel eşikleri, 2 piksel genişletme, 3 piksel açma, kapı adayı filtresi, iskelet izleme ve Dijkstra davranışı değiştirilmedi. Bu seçim sınır düzeltmesinin etkisini ayrı gözlemlemeyi sağlar. WC geçişlerini açmak için morfoloji gevşetilmedi.

## Sonuçlar

| Ölçüm | Sürüm 02 | Sürüm 03 |
|---|---:|---:|
| Otomatik düğüm | 121 | 176 |
| Toplam kenar | 118 | 180 |
| Belirsiz kenar | 2 | 2 |
| Tüm kenarlarla bileşen | 9 | 7 |
| Belirsiz kenarlar dışlanınca bileşen | 11 | 9 |
| Kapı adayı | 3 | 3 |
| İskelet pikseli | 3191 | 4329 |

32.227 aday piksel geri kazanıldı; 2.696 dış alan adayı çıkarıldı. İki yan dış girinti bileşeni artık yoktur. Alt koridorun [310,340] örnek noktası aday maskeye dahildir ve merkez koridordan alt koridorun mevcut graf düğümlerine Dijkstra rotası bulunur. Düğüm kimlikleri otomatik yeniden üretildiği için eski a* kimlikleri yeni grafla doğrudan eşleştirilmemelidir.

Manuel karşılaştırma grafının düğüm ve kenarları önceki sürümle aynıdır: 6 düğüm, 5 kenar, örnek rota 400 piksel. Yalnızca kaynak/çıktı yol referansları yeni adlara taşındı. Otomatik örnek rota yaklaşık 882,50 pikseldir. Uç noktalar en büyük aday bileşenden otomatik seçilir; önceki rotayla uç/hedef kapsamı aynı olmadığı için uzunluk doğruluk karşılaştırması değildir. Ölçek bilinmediğinden metre verilmez.

[Eski/yeni aday alan farkını gösteren görsel](sinir_ve_yurunebilir_alan_karsilastirmasi.png): yeşil geri kazanılan alan, kırmızı çıkarılan alan, mavi yeni sınır. [Güncel graf ve rota](otomatik_graf_ve_rota.png). Tam sayısal kayıt [ölçümler JSON](sinir_iyilestirme_olcumleri.json) içindedir.

## Korunanlar ve dosya uyumluluğu

- Python importları, varsayılan giriş/çıkış yolları, dinamik JSON çıktı adları, test yolları ve belge referansları Türkçe isimlere güncellendi.
- JSON şema anahtarları, fonksiyon adları, Dijkstra filtreleri ve CLI seçenekleri korunarak gereksiz arayüz değişikliği önlendi.
- Önceki bütün deney/değerlendirme çıktıları `arsiv/surum_02/` içinde korundu. PNG içerikleri değişmedi; arşiv JSON/Markdown dosyalarında yol referansları güncellendi. Arşivdeki tarihsel SHA kayıtları güncel kaynak kodu için bütünlük doğrulaması olarak kullanılmamalı.
- İşlem sırasında eski PDF yolunda sonradan oluşan, SHA-256 değeri farklı 3,2 MB dosya ayrı korundu: `veriler/kaynak_kat_planlari/fef_a_blok_zemin_sonradan_eklenen_plan.pdf`. Kullanıcı talimatıyla bu deneyin kaynağına dönüştürülmedi. Deney kaynağının SHA-256 değeri `9b153d7176d3dd915130a8245b477f70a28dd40d80168b9c1e79870bb1c56ede` olarak kaldı.

## Doğrulama

Mevcut 7 test korundu; 4 regresyon testi eklendi, **11 test geçti**:

1. Sentetik girintili planda iç duvarın alt katı kesmemesi ve yan dış bölgelerin dışlanması.
2. Gerçek planda alt koridorun maskede ve graf rotasında bulunması; iki yan dış alanın ve dış merdiven alt bölgesinin kapsanmaması.
3. Dış sınır desteği yoksa veya çok kısaysa varsayım üretmek yerine hata verilmesi.
4. Arşiv manuel graf düğüm/kenarlarının ve orijinal PDF özetinin korunması.

Önceki testler ağırlıklı Dijkstra, belirsiz kenar reddi, kapalı köşe/duvar geçişi, döngüler, otomatik grafın tekrar üretilebilirliği, tam kenar geometrisi ve manuel graf karşılaştırması kontrollerini sürdürür. Manuel ve otomatik CLI ayrı ayrı çalıştırıldı; `--help` ve farklı çıktı dizininde `--raster` yolu ayrıca denetlendi. Belgelerin yerel Markdown bağlantıları ve dosya isimlerinin ASCII uyumu kontrol edildi.

## Kalan sınırlar

Düşey çizgi destekli satır profili, eksenlere paralel ve tek ana bloklu bu plan için prototiptir. Başka planlarda dış duvar eksikliği, eğim veya ayrı bloklar yine hataya neden olabilir; bütün kat planları için güvenilir sınır tespiti iddiası yoktur. Bu aşamada bağımsız elle etiketlenmiş tam bir doğruluk veri seti oluşturulmadı. Testlerdeki elle seçilmiş örnek noktalar regresyon referansıdır, otomatik tespit olarak sunulmaz.

WC çevresindeki kopukluklar, sembol kaynaklı engeller, merdiven çizgilerine uzanan adaylar, kısa dallar ve oda/koridor semantiği devam ediyor. Kapılar doğrulanmadı; 2 belirsiz kenar rotalara dahil edilmiyor. Maskedeki bir yolun fiziksel kullanılabilirliği henüz garanti edilmez. Sonraki öncelik sembol/duvar ayrımı ve gerçek kapı/koridor doğrulamasıdır; bunları bu isimlendirme ve sınır düzeltmesi kapsamında varsayımsal bağlamadım.
