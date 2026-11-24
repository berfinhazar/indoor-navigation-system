# Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi

> Bilgisayar mühendisliği bitirme projesi — geliştirme planı

## Projenin amacı

GPS'in güvenilir çalışmadığı kapalı alanlarda (özellikle hastaneler, üniversite binaları ve AVM'ler) kullanıcıyı hedefe yönlendiren, kat planı tabanlı ve binaya ek konumlandırma donanımı kurmayı gerektirmeyen bir navigasyon sistemi geliştirmek.

**Birinci öncelik:** Kullanıcı QR kod veya bilinen bir referans noktasıyla başlangıç konumunu belirledikten sonra, yürürken konumunun telefon sensörleriyle **canlı tahmin edilmesi** ve haritada güncellenmesi.

**İkinci öncelik:** Uygulama açıldığında kullanıcının başlangıç konumunu QR gerekmeksizin otomatik tahmin etme yöntemlerini araştırmak.

> Not: Sensör tabanlı konum kestirimi hatasız değildir. Hedef, doğruluğu ölçülen, belirsizliği yönetilen ve gerektiğinde yeniden doğrulama isteyen bir sistemdir.

## Hedef kullanıcı deneyimi

1. Kullanıcı kayıtlı QR kodla başlangıç konumunu ve katı belirler.
2. Hedefi metinle seçer veya iPhone'da Türkçe söyler. Sesle bulunan oda ekranda onaylanır.
3. Uygulama yerel graf üzerinden rotayı hesaplar. Kapı bağlantısı eksik odaları planda gösterir.
4. Yürürken tahmini konum, sıradaki dönüş ve kalan mesafe güncellenir. Yön bilgisi uygun olduğunda koridor açısına hizalanır.
5. Sapmada, konum uygun bir koridor bağlantısına yakınsa yeniden rota hesaplanır. Kat değişiminde yeni katın QR kodu okutulur.

## Uygulama ve doğrulama durumu

| Bileşen | Durum | Doğrulama |
|---|---|---|
| Flutter ve Swift iOS köprüsü | Uygulandı | İmzalı derleme iPhone 13'e kuruldu ve açıldı. |
| Pilot graf, hedef arama ve Dijkstra | Uygulandı | Zemin, 1. ve 2. katta Python ve Dart referans testleri geçti. 3. kat planı etiketlemeye hazır, rota grafı ve ölçeği hazırlanacak. |
| QR konum düzeltme ve kat geçişi | Uygulandı | Dart akış testleri ve tarayıcı simülasyonu geçti. Gerçek kat QR yerleşimi sahada kontrol edilecek. |
| Core Motion yönü, adım sayımı ve adım uzunluğu kalibrasyonu | Kısmen doğrulandı | Sentetik Swift hesap kontrolleri ve iOS derlemesi geçti. iPhone 13 ile farklı tutuşlarda doğrulama bekliyor. |
| Rota izdüşümü, sapma tespiti ve yeniden rota | Uygulandı | Sentetik düz koridor, L dönüşü ve sapma testleri geçti. Fiziksel doğruluk ölçülecek. |
| Apple Speech ve Türkçe sesli talimat | Kısmen doğrulandı | Oda kodu eşleştirmesi ve imzalı iOS derlemesi geçti. Mikrofondan Türkçe tanıma ve seslendirme uçak modunda doğrulanacak. |
| Saha günlüğü ve iOS CSV aktarımı | Kısmen doğrulandı | CSV/olay sırası testleri ve iOS derlemesi geçti. iPhone'da dosyaya kaydetme ve gerçek yürüyüş kaydı denenecek. |
| Otomatik graf çıkarımı | Deneysel | FEF planında aday ağ prototipi var. Kapı, oda sınırı ve fiziksel geçiş onayı bekleniyor. |
| A*, particle filter, barometre, OCR ve otomatik başlangıç | Planlandı | Yöntemler ayrı deneylerde değerlendirilecek. |

## Teknoloji yaklaşımı

- **Mobil istemci:** Flutter ve Dart. Pilot kat planları, graf ve rota hesabı telefonda bulunur.
- **iOS köprüsü:** QR için VisionKit, adım ve yön için Core Motion, ses için Apple Speech ve AVFoundation.
- **Yerel geliştirme araçları:** Python rota referansı, Flask etiketleyici ve kat planı deneyleri. Dart rota, konum ve günlük testleri telefon gerektirmez.
- **İlk fiziksel test cihazı:** iPhone 13. Android uygulama ve sensör erişimi ayrıca değerlendirilecek.

## Gerçekleştirme aşamaları

| Aşama | Çıktı |
|---|---|
| 1. Test ve veri doğrulama | Pilot veri doğrulayıcısı ve eksik FEF girdisine bağlı test mesajları |
| 2. Veri sözleşmesi | Sürüm 2 grafı, kapı bağlantısı ve rota hedefi kuralları |
| 3. Dart rota çekirdeği | Graf yükleme, arama, Dijkstra ve Python referans çıktıları |
| 4. Konum motoru | Rota izdüşümü, yön hizalama, güven yarıçapı ve sapma olayı |
| 5. iOS hareket | Eğimli tutuş yön hesabı, toplu adım yönü ve adım boyu kalibrasyonu |
| 6. Navigasyon ekranı | Harita, hedef arama, yönlendirme kartları, kat QR akışı ve ses köprüsü |
| 7. Saha test altyapısı | Olay günlüğü, CSV aktarımı ve ölçüm protokolü |
| 8. Belgeler | Kullanım, uygulama durumu ve doğrulama sınırları |

## Sonraki saha çalışması

1. Pilot QR konumlarını, kapı ve merdiven geçişlerini yerinde işaretleyin. Her kat için piksel/metre ölçeğini ölçün.
2. iPhone 13'te 20 m düz yürüyüş, L dönüş, tam rota ve merdiven geçişini uygulayın. Ham ve eşlenmiş konum hatasını ayrı hesaplayın. [Saha test protokolü](mobil/saha_test_protokolu.md)
3. iOS CSV dosyasını Dosyalar'a kaydedip sütunları ve olay sırasını kontrol edin. Türkçe tanıma ve sesli talimatı uçak modunda deneyin.
4. Kullanıcı testi yapılabilirse varışın, kat QR uyarısının ve rota bulunamadığında gösterilen geri bildirimin anlaşılabilirliğini ölçün.

## Önemli riskler

- **PDR sapması:** Zamanla konum hatası birikir; harita eşleme ve referans doğrulama gerekir.
- **Telefonun tutulma biçimi:** El/cep/çanta sensör ölçümlerini etkileyebilir.
- **Pilot geometri:** Ek bina taramaları mevcut. Ölçeğin, kapı ve merdiven bağlantılarının saha onayı bekleniyor.
- **Platform farkları:** iOS ve Android sensör ve Wi-Fi erişimleri aynı değildir.
- **Otomatik başlangıç:** Ek donanım olmadan her binada kesin ilk konum garanti edilemez.

## Kaynak ve kapsam notu

Bu plan 30 Ekim 2026 tarihli *Bitirme Projesi Vize Ara Raporu* ve sonraki proje kararlarına dayanır. Canlı konum takibi, otomatik başlangıç konumlandırmasından önce değerlendirilir.
