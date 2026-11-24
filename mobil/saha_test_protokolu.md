# iPhone 13 saha test protokolü

Bu protokol Mühendislik Ek Binası pilotunun konum ve rota performansını
ölçmek içindir. Tablo hücreleri saha ölçümüyle doldurulur. Pilot QR
konumlarını, fiziksel geçişleri ve kapıları yürüyüşten önce yerinde kontrol
edin. Üç katta kullanılan 20 piksel/metre değerini ölçüm varsayımı olarak
kaydedin.

## Hazırlık ve veri toplama

1. iPhone ve uygulama sürümünü, katı, başlangıç QR'sını, hedefi, telefon
   tutuşunu ve çalışma koşullarını kaydedin. Mesafeleri şerit metreyle ölçün.
2. Hareket öncesinde uygulamanın sağ üstündeki **Saha günlüğü** düğmesinden
   **Kaydı başlat** seçeneğini kullanın. Her senaryoyu aynı fiziksel
   işaretlerle en az üç kez deneyin. Karşılaştırma için telefonu yaklaşık
   aynı açıda tutun ve yönünüzü QR referansındaki yönle hizalayın.
3. Her kontrol noktasında gerçek konumu aynı kat rasterında işaretleyin.
   CSV'den aynı anda kaydedilen ham tahmini ve rota eşlemesini alın. Ham
   ve eşlenmiş konum için ayrı ayrı hata hesaplayın.
4. **Kaydı durdur → CSV dışa aktar → Dosyalara Kaydet** yolunu kullanın.
   Her deneme için cihazda ayrı bir dosya saklayın. Uygulama kapatılmadan
   önce dosyayı dışa aktarın, ardından yeni deneme için günlüğü temizleyin.

CSV zamanları UTC'dir. Tahmini ve eşlenen koordinatlar sol üstü başlangıç
olan aynı kat rasterında pikseldir. Yön, hizalamadan önce plan yukarısından
saat yönünde derecedir. Güven yarıçapı ve sapma metre cinsindendir. Toplu
iOS adımlarında zaman ve yön, ayrı ayrı ölçülen adım zamanları ve açıları
yerine uygulamanın bildirim sırasındaki kestirimini gösterir. Kat QR'ında
adım sayacı yeniden başlar. Boş eşlenmiş koordinat, o anda rota üzerinde
eşleme olmadığını belirtir.

Aynı kat için konum hatasını iki noktanın Öklid piksel mesafesini o katın
ölçülmüş piksel/metre değerine bölerek hesaplayın. Katlar arası
koordinatları doğrudan karşılaştırmayın. Ölçülen gerçek kat ile uygulamanın
gösterdiği katı ayrıca yazın.

## Senaryolar

1. **20 m düz yürüyüş.** Başlangıç ve bitiş noktalarını işaretleyin. Raster
   üzerindeki çizgi uzunluğunu 20’ye bölerek ölçülen piksel/metreyi, 20’yi
   iOS adım sayısına bölerek adım boyunu bulun. Kalibrasyon öncesi ve
   sonrasında ayrı yürüyüşleri karşılaştırın.
2. **L dönüş.** Dönüşten önce ve sonra ayrı ölçüm noktaları belirleyin.
   Dönüşün söylendiği veya gösterildiği konumu, dönemeçteki gerçek mesafeyi,
   iki kontrol noktasındaki hatayı ve işlenemeyen adımları kaydedin.
3. **Tam rota.** Başlangıç QR’sından kayıtlı bir kapıya yürüyün. En az bir
   ara kontrol noktası ve bitiş konumu alın. Varış bildiriminin gerçek
   kapıya uzaklığını kaydedin. Ayrı denemede güvenli bir koridora bilinçli
   sapıp sapma ve yeniden rota olaylarını inceleyin.
4. **Merdiven geçişi.** Sahanlıktaki kat uyarısını, bir sonraki kattaki QR
   okutma anını ve hedefin korunup korunmadığını kaydedin. Her katı kendi
   rasterında ölçün. Yerinde doğrulanmış ve kullanıma açık merdiven seçin.

## Ölçüm tablosu

| Deneme / tekrar | Kontrol noktası | Gerçek kat | Uygulama katı | Gerçek konum (x, y px) | Ham tahmin (x, y px) | Eşlenen konum (x, y px) | Ham hata (m) | Eşlenen hata (m) | CSV / not |
|---|---|---|---|---|---|---|---:|---:|---|
| 20 m düz | Başlangıç | | | | | | | | |
| 20 m düz | Bitiş | | | | | | | | |
| L dönüş | Dönüşten önce | | | | | | | | |
| L dönüş | Dönüşten sonra | | | | | | | | |
| Tam rota | Ara kontrol | | | | | | | | |
| Tam rota | Kapı / varış | | | | | | | | |
| Tam rota / sapma | Sapma noktası | | | | | | | | |
| Merdiven | Önceki kat sahanlığı | | | | | | | | |
| Merdiven | Yeni kat QR noktası | | | | | | | | |

| Düz yürüyüş tekrarı | Ölçülen mesafe (m) | Raster mesafesi (px) | Ölçülen px/m | iOS adım sayısı | Kalibre adım boyu (m) | Telefon tutuşu |
|---|---:|---:|---:|---:|---:|---|
| | 20 | | | | | |

| Olay | Zaman (UTC) | Beklenen davranış | Gözlenen davranış |
|---|---|---|---|
| Sapma | | 4 m üstü üç ardışık tahminden sonra olay | |
| Yeniden rota | | Bağlı koridor bulunduğunda hedef korunur | |
| Kat QR uyarısı | | Sonraki kat gösterilir | |
| Kat QR kabulü | | Yeni katta aynı hedefle devam edilir | |
| Varış | | Pilot kapıya yaklaşınca bildirim | |
