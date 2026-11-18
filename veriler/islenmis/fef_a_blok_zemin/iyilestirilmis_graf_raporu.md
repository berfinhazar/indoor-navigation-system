# Engel mesafesi ve doğrulama kontrollü aday ağ — sürüm 04

## Çalıştırma ve koruma

```sh
/opt/anaconda3/bin/python betikler/kat_plani_deneyi.py --improved
/opt/anaconda3/bin/python -m unittest discover -s testler -v
```

Yeni mod mevcut `kirpilmis_kat_plani.png`, önceki otomatik grafın kaynak bilgisi ve manuel inceleme girdisini okur. Eski manuel/otomatik graf ve görselleri yeniden yazmaz. PDF ve kırpma uyumu denetlenir; yeni graf raster SHA-256 özetini de saklar. Eski modlar karşılaştırma deneyidir: `--automatic` geçmişteki raster aday rota davranışını korur, doğrulanmış navigasyon modu değildir. Yeni mod `--automatic` ile birlikte çalıştırılamaz.

Yeni modül veya paket eklenmedi. `goruntu_isleme.py`, mevcut betik ve test dosyası geliştirildi. Manuel inceleme JSON girdisine açıkça etiketli bölgeler eklendi; eski manuel düğüm/kenarlar değiştirilmedi.

## Engel ve açıklık kontrolü

Koyu nötr duvar/kolon pikselleri geçilemeyen engel olarak kalır. Duvar ve sütunun semantik sınıfı her yerde ayrı tanınmıyor; ikisi de aynı engel maskesinde dışlanır. Koyu yazı ve sembol kenarları da maskede kalabilir. Renkli, yeşil olmayan işaretler örtülü geometri nedeniyle engel sayılır. Tespit edilemeyen duvarların bulunmadığı iddia edilmez.

Serbest aday alandan merdiven ve doğrulama bekleyen bölgeler çıkarılır. Öklid uzaklık dönüşümü bu kalan alanın sınırlarına göre hesaplanır. Merkez hattı ancak sınıra **en az 8 piksel** uzaklıktaki alanda yeniden çıkarılır. Önceden uygulanan engel genişletmesi de korunur. Bu bir piksel filtre eşiğidir; metre ölçeği ve insan geçiş genişliği doğrulanmış değildir. `physical_width_m=null`, `physical_width_verified=false` kayıtları bu ayrımı korur.

Yeni kenarlar tam iskelet geometrisi taşır; düz kestirme çizilmez. Eski grafın kenarları ayrıca denetlenir: 58 kenar eşik altında, 18 kenar doğrulama bekleyen bölgede, 4 kenar merdiven bölgesindedir. Kategoriler örtüşür; toplanarak toplam hatalı kenar sayısı çıkarılamaz. Eski kenarlarda mevcut maskeyle doğrudan engel kesişmesi bulunmadı; sorun yakınlık ve semantik yanlış sınıflandırmadır. Kenar bazlı gerekçeler `audit_of_previous_edges` alanındadır; indeksler sürüm 03 içindir.

## Otomatik ve manuel ayrımı

**Otomatik:** Mevcut koyu engeller, uzun yapısal çizgiler, ana sınır, kapı boşluğu adayları, uzaklık alanı, yeniden iskeletleştirme, düğüm/kenarlar ve risk denetimi.

**Manuel görsel inceleme:** `navigation_review_regions` içindeki dört poligon otomatik tespit değildir:

| Bölge | İşlev | Durum |
|---|---|---|
| M1 | İç merdiven ve çevresi | Ayrı `stairs` geçiş türü; giriş ve hedef kat bilinmiyor |
| M2 | Dış acil merdiven | Ayrı `stairs` geçiş türü; eşik ve kullanılabilirlik bilinmiyor |
| M3 | WC/sembolle örtülen erişimler | Aday koridor ağından dışlandı; doğrulama bekliyor |
| M4 | Sembolle örtülen çekirdek | İşlevi/asansör olup olmadığı kesin değil; dışlandı |

Merdivenler normal koridor bağlantısı değildir. `transitions` içinde `entrance=null`, `destination_floor=null`, `routable=false` olarak saklanır; kat bağlantısı uydurulmadı. Manuel bölgeler ihtiyatlı inceleme zarflarıdır, kesin mimari sınır ölçümleri değildir. Önceki U1–U7 belirsizlik noktalarının 18 piksel çevresi ve kapı adayları da kısa dal gizlemesine karşı korunur; bu nokta çevreleri kesin kapı koordinatı sayılmaz.

## Kısa dalların temizlenmesi

Terminal kenarlarda 12 piksel altı kısa dal adayları işaretlenir. Korunan belirsizlik bölgesine dokunmayan ve onaylanmamış 7 kısa terminal kenar `display_suppressed=true` ile ana görselden gizlenir. **Graf topolojisinden veya JSON geometrilerinden silinmez.** Böylece otomatik kapı tespitinin kaçırdığı gerçek bir bağlantı geri alınamaz biçimde kaybolmaz. Gizleme, bu dalın fiziksel olarak gereksiz olduğunun kanıtı değildir. Onaylı bir dal kısa olsa da gizlenmez. Merdiven/belirsiz bölge çıkarımı ve açıklık filtresi nedeniyle kaybolan eski kenarlar da önceki graf ve yeni denetim kayıtları üzerinden izlenebilir.

## Rota yetkisi ve sonuç

| Ölçüm | Önceki aday graf | Yeni aday graf |
|---|---:|---:|
| Düğüm | 176 | 141 |
| Kenar | 180 | 136 |
| Yeni grafın açıkça onaylı kenarı | — | 0 |
| Yeni grafın inceleme bekleyen kenarı | — | 136 |
| Görselden gizlenen kısa kenar | — | 7 |

Sadece maske veya açıklık kontrolünden geçmek `verified_walkable` etiketi vermez. Yeni mod Dijkstra'yı yalnızca `allowed_statuses=('verified_walkable',)` ile kullanır. `verified_edge_geometry_sha256` girdisi başlangıçta boştur; onay verilmeyen bir kenar `pending_review` kalır. Bu nedenle `iyilestirilmis_rota.json` şu anda boş yollu `awaiting_manual_verification` sonucudur. Tahmini bir alan kullanılarak rota çizilmedi.

İleride görsel/plan üzerinden gerçekten incelenen bir kenarın tam geometri özeti bu onay listesine eklenebilir. Onay süreci otomatik yürütülmez; fiziksel genişlik veya saha doğrulamasını kanıtlamaz. Değişmiş geometriye eski bir onay taşınmaz; korunan belirsiz bölgelerden geçen bir kenar yalnızca bu listeyle açılamaz. Gerçek kullanım için ölçek ve kapı/erişim durumu ayrıca doğrulanmalıdır.

## Çıktılar ve görsel anahtarı

- [İyileştirilmiş ağ görseli](iyilestirilmis_navigasyon_grafi.png): mavi otomatik adaylar; yeşil varsa açıkça onaylı bağlantılar; kırmızı engel sınırları; mor manuel merdiven bölgeleri; turuncu manuel inceleme bölgeleri ve kapı adayları. Şu anda yeşil bağlantı ve rota yoktur. Lejant, gerçek planın altına eklenmiştir; koordinatlar plan alanında değişmemiştir.
- [Graf ve denetim kayıtları](iyilestirilmis_navigasyon_grafi.json): tam geometri, piksel açıklıkları, gizlenen dallar, geçiş türleri ve eski kenar riskleri.
- [Rota durumu](iyilestirilmis_rota.json).

## Testler ve kalan sınırlar

**15 test geçti.** Önceki 11 teste eklenen dört test: yeni kenarlarda engel/merdiven/belirsiz bölge kesişmesi olmaması ve açıklık eşiği; onaysız adayların rotaya alınmaması; geometriye bağlı onay ve kısa dal verisinin korunması; geliştirilmiş mod çalışınca eski çıktıların SHA-256 değerlerinin değişmemesi. Test içinde oluşturulan geçici onay gerçek inceleme girdisine yazılmaz.

Bu prototip hâlâ oda/koridorları güvenilir sınıflandırmıyor. Açıklık filtresi dar ama gerçek geçişleri de kaldırabilir. Sekiz piksel eşiği fiziksel güvenlik sertifikası değildir. Sütunların koyu sınırları dışlanır, fakat bütün plan için bağımsız etiketli duvar/sütun doğruluk ölçümü yapılmadı. Açıklık filtresinden dolayı düğüm sayısının azalması tek başına navigasyon doğruluğu artışı anlamına gelmez. Sonraki ihtiyaç gerçek koridor/kapı ve ölçek doğrulamasıdır.
