# Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi

> Bilgisayar mühendisliği bitirme projesi — geliştirme planı

## Projenin amacı

GPS'in güvenilir çalışmadığı kapalı alanlarda (özellikle hastaneler, üniversite binaları ve AVM'ler) kullanıcıyı hedefe yönlendiren, kat planı tabanlı ve binaya ek konumlandırma donanımı kurmayı gerektirmeyen bir navigasyon sistemi geliştirmek.

**Birinci öncelik:** Kullanıcı QR kod veya bilinen bir referans noktasıyla başlangıç konumunu belirledikten sonra, yürürken konumunun telefon sensörleriyle **canlı tahmin edilmesi** ve haritada güncellenmesi.

**İkinci öncelik:** Uygulama açıldığında kullanıcının başlangıç konumunu QR gerekmeksizin otomatik tahmin etme yöntemlerini araştırmak.

> Not: Sensör tabanlı konum kestirimi hatasız değildir. Hedef, doğruluğu ölçülen, belirsizliği yönetilen ve gerektiğinde yeniden doğrulama isteyen bir sistemdir.

## Hedef kullanıcı deneyimi

1. Kullanıcı girişte QR kodu okutur veya bilinen başlangıç noktasını seçer.
2. Hedef oda, klinik veya birimi seçer; ileride sesli/doğal dille de belirtebilir.
3. Sistem kat planından oluşturulan graf üzerinde uygun rotayı hesaplar.
4. Kullanıcı yürüdükçe konumu canlı güncellenir; koridor ve duvar kısıtlarıyla düzeltilir.
5. Yanlış yola sapıldığında rota yeniden hesaplanır.
6. Kat değişiminde sensör bilgileri ve gerektiğinde kullanıcı doğrulaması kullanılır.

## Planlanan teknik bileşenler

| Bileşen | Rolü | Öncelik |
|---|---|---|
| QR / referans noktası | Başlangıç konumu ve katı doğrulama | İlk prototip |
| PDR (adım + yön) | Hareketten konum değişimi tahmini | İlk prototip |
| İvmeölçer / jiroskop / manyetometre | Hareket ve yön verileri | İlk prototip |
| Kat planı + yürünebilir graf | Koridor, kavşak, oda ve kat bağlantıları | İlk prototip |
| Dijkstra / A* | Rota hesaplama | İlk prototip |
| Map matching | Tahmini konumu harita kısıtlarına göre düzeltme | Sonraki aşama |
| Particle filter veya benzeri | Olasılıksal konum kestirimi ve sensör füzyonu | Sonraki aşama |
| Barometre | Kat değişimi tahminini destekleme | Sonraki aşama |
| OCR / görsel referans | Tabela ve oda numarasıyla konum doğrulama | Gelişmiş aşama |
| Otomatik graf çıkarımı | Kat planından koridor/kapı/oda ve graf üretme | Araştırma bileşeni |
| Yönetim paneli | Harita düzenleme, geçici kapatma ve rota güncelleme | Gelişmiş aşama |
| Doğal dil / ses | Kullanıcının hedefini kolay belirlemesi | Gelişmiş aşama |
| Otomatik başlangıç konumu | QR olmadan ilk konumu tahmin etme | İkinci öncelik / araştırma |

## Teknoloji yaklaşımı (henüz kesin değil)

- **Mobil istemci:** Flutter (Dart), iOS ve Android hedefi.
- **İlk gerçek test cihazı:** iPhone 13.
- **iOS sensör erişimi:** Core Motion; gerekirse Swift ile platforma özgü köprü.
- **Algoritmalar / servisler:** Python; gerektiğinde FastAPI.
- **Graf ve rota:** Dijkstra / A*; Python tarafında NetworkX prototipleme için değerlendirilebilir.
- **Görüntü işleme:** OpenCV, OCR; gerekli görülürse öğrenme tabanlı segmentasyon.
- **Geliştirme ortamı:** VS Code + Codex. iOS derleme, imzalama ve cihaz testi için Xcode araçları.

Sensör verilerinin gerçek zamanlı işlenmesi mümkün olduğunca cihaz üzerinde değerlendirilecektir. Mimari ve paketler teknik denemelerden sonra kesinleştirilecektir.

## Geliştirme yol haritası

### Aşama 0 — Ortam ve fizibilite
- [ ] Flutter SDK ve Xcode kurulumunu kontrol et.
- [ ] iPhone 13'te geliştirici ayarları ve fiziksel cihaz testini hazırla.
- [ ] Sensör erişimi, izinler ve veri güncelleme hızını doğrula.

### Aşama 1 — Canlı hareket takibi (ilk deney)
- [ ] Adım sayısı, tahmini mesafe ve yön bilgisini göster.
- [ ] Bilinen bir başlangıç noktasından 2B konum tahmini yap.
- [ ] Düz koridor, dönüş ve geri dönüş testleri gerçekleştir.
- [ ] Tahmini ve gerçek mesafe/konum farklarını kaydet.

### Aşama 2 — Kat planı ve rota
- [ ] İlk kat planını temin et; gerekirse örnek/elle hazırlanmış grafla başla.
- [ ] Düğümler, kenarlar, kapılar ve kat bağlantılarını temsil et.
- [ ] Dijkstra veya A* ile hedefe rota hesapla.
- [ ] Canlı tahmini konumu kat planında göster.

### Aşama 3 — Konum düzeltme
- [ ] Map matching uygula.
- [ ] Particle filter veya alternatif filtreyi dene.
- [ ] QR / referans noktasıyla yeniden konum doğrulaması ekle.
- [ ] Yanlış yola sapınca yeniden rota oluştur.

### Aşama 4 — Katlar ve ileri özellikler
- [ ] Barometre ve merdiven/asansör geçişleriyle kat tahminini değerlendir.
- [ ] Kat planından otomatik graf çıkarımı denemeleri yap.
- [ ] OCR, yönetim paneli ve doğal dil arayüzünü aşamalı ekle.
- [ ] Otomatik başlangıç konumu yöntemlerini ayrı deneylerle araştır.

### Aşama 5 — Değerlendirme
- [ ] Mühendislik fakültesi ek binasında izin ve veri durumuna göre test yap.
- [ ] Konum hatası, rota doğruluğu, kat tespiti ve yeniden yönlendirmeyi ölç.
- [ ] Mümkünse 10–15 kişilik kullanıcı testi gerçekleştir.

## Önemli riskler

- **PDR sapması:** Zamanla konum hatası birikir; harita eşleme ve referans doğrulama gerekir.
- **Telefonun tutulma biçimi:** El/cep/çanta sensör ölçümlerini etkileyebilir.
- **Kat planı erişimi:** Ek binanın dijital planı henüz kesinleşmemiştir; fotoğraf düzeltme veya elle graf alternatifi vardır.
- **Platform farkları:** iOS ve Android sensör ve Wi-Fi erişimleri aynı değildir.
- **Otomatik başlangıç:** Ek donanım olmadan her binada kesin ilk konum garanti edilemez.

## Kaynak ve kapsam notu

Bu README, 30 Ekim 2026 tarihli *Bitirme Projesi Vize Ara Raporu* esas alınarak ve sonraki proje kararlarıyla güncellenerek hazırlanmıştır. İlk aşamada **canlı konum takibi**, otomatik başlangıç konumlandırmasından daha önceliklidir. Bu belge geliştirme planıdır; tamamlanmış özellikleri ifade etmez.
