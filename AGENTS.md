# Proje yönergeleri ve kararları

## Proje kimliği

- Proje adı: Kat Planı Tabanlı Donanımsız Kapalı Alan Navigasyon Sistemi.
- Balıkesir Üniversitesi Bilgisayar Mühendisliği bitirme projesidir.
- Proje kökü: `/Volumes/KINGSTON/indoor-navigation-system`.
- Amaç, binaya ek konumlandırma donanımı kurmadan kat planı ve telefon sensörleriyle kapalı alan navigasyonu sağlamaktır.

## Kesinleşen çalışma kararları

- Geliştirme ortamı: VS Code + Codex + Python.
- Mobil uygulama ileride Flutter ile geliştirilecektir.
- İlk test cihazı iPhone 13'tür.
- İnternet sınırlıdır; şimdilik paket indirmeyin veya kurmayın.
- Birinci öncelik, QR kod veya bilinen referans noktasıyla başlangıç konumu belirlendikten sonra canlı konum takibidir.
- PDR, IMU, Map Matching, Particle Filter, A* ve Dijkstra değerlendirilen yöntemlerdir; tamamı uygulanmış veya kesin seçilmiş kabul edilmemelidir.
- PDR ve IMU hareketten konum kestirimi; Map Matching ve Particle Filter konum düzeltme/filtreleme; A* ve Dijkstra rota hesaplama kapsamında değerlendirilir.
- Kat planından otomatik graf çıkarımı hedeflenmektedir.
- Çoklu bina ve çoklu kat desteği planlanmaktadır.
- QR gerektirmeyen otomatik başlangıç konumlandırması, canlı takipten sonra ele alınacak araştırma konusudur.

## Mevcut durum

- `README.md`: Projeye giriş, güncel yollar ve çalıştırma komutları.
- `proje_gelistirme_plani.md`: Amaç, araştırılan yöntemler, yol haritası ve riskler. Planlanan özellikler tamamlanmış olarak sunulmamalıdır.
- `sunucu/uygulama/algoritmalar/en_kisa_yol.py`: Uygulanmış Dijkstra; varsayılan olarak yalnızca `plan_reviewed` kenarları kullanır.
- `sunucu/uygulama/kat_planlari/goruntu_isleme.py`: Engel maskesi, ana kat sınırı, aday alan ve iskelet grafı prototipi.
- `betikler/kat_plani_deneyi.py`: Manuel karşılaştırma ve otomatik graf deneyinin ortak çalıştırıcısı.
- `testler/test_kat_plani.py`: Rota, geometri, sınır ve arşiv/PDF koruma testleri.
- `veriler/kaynak_kat_planlari/`: Değiştirilmemiş PDF kaynakları ve manuel inceleme girdisi. Sonradan eklenen farklı PDF ayrı korunur; mevcut deneyin ana kaynağı değildir.
- `veriler/islenmis/fef_a_blok_zemin/`: Sürüm 03 temel çıktıları ve `iyilestirilmis_*` sürüm 04 aday ağı; `arsiv/surum_02/` önceki sonuçları ve değerlendirmeyi korur.
- Alt koridorun kaybı ve iki dış girinti alanının yanlış kapsanması giderildi. Oda/koridor ayrımı, kapı doğrulaması ve WC çevresindeki kopukluklar halen çözülmemiştir.
- Adlandırma ASCII Türkçe snake_case; standart `README.md`, `AGENTS.md`, `.gitignore` adları korunur. Yol değişiminde importlar, betik varsayılanları, testler ve belge bağlantıları birlikte güncellenmelidir.
- `._*` dosyaları macOS yardımcı metadata dosyalarıdır; proje kaynak kodu olarak değerlendirilmemelidir.

## Sonraki çalışmalar için yaklaşım

- Çalışmaya mevcut dosyaları ve bu yönergeleri inceleyerek başlayın.
- Canlı takip önceliğini ve sınırlı internet koşulunu koruyun.
- Araştırılan yöntemleri, planlanan özellikleri ve uygulanmış işlevleri açıkça ayırın.
- Kullanıcıya çalışma sonuçlarını Türkçe özetleyin.
- Bu ilk kayıt görevinin kapsamı yalnızca inceleme ve bu dosyanın oluşturulmasıdır; mevcut dosyalarda değişiklik, kod yazımı veya paket kurulumu içermez. Gelecekteki değişiklikleri kullanıcının yeni görev kapsamına göre yapın.

## Engel denetimli aday ağ

- `--improved` eski çıktıları korur; merdivenleri ayrı, rotaya kapalı geçiş türü olarak saklar.
- Manuel M1–M4 bölgeleri otomatik tespit olarak sunulmamalıdır.
- Sekiz piksel açıklık fiziksel genişlik doğrulaması değildir. Yeni modda yalnızca `verified_walkable` kenarlar rotaya alınır; başlangıçta onay listesi boştur.
- Kısa dallar geri alınabilir biçimde görselden gizlenir; JSON geometrileri korunur.

## Oda–kapı–koridor referans deneyi

- `--regions` önceki grafı değiştirmeden manuel 024/025/026 ve üç koridor zarfına göre alt graflar üretir.
- Zarflar ve üç kapı adayı `region_door_reference` girdisinde manuel, yaklaşık ve `pending_review` durumundadır.
- Sınır aşan/atanmamış kenarlar ayrı korunur; kapı doğrulanmadan geçiş açılmaz. Gerçek modelde `door_transitions` boştur.
- Otomatik oda/kapı tespiti yapılmış kabul edilmemelidir.

## Yerel etiketleme arayüzü

- `betikler/kat_plani_etiketleme.py`: Flask ile yalnızca 127.0.0.1 üzerinde çalışan yerel düzenleyici; varsayılan port 8765.
- `sunucu/uygulama/kat_planlari/etiketleme_arayuzu.html`: Dış bağımlılık/CDN kullanmayan SVG çizim ve düzenleme arayüzü.
- Görsel ve etiketler indirilen JSON içinde birlikte saklanır; sunucu eski deney dosyalarına yazmaz.
- `etiketleri_dogrula` ve `etiketleri_referansa_cevir` mevcut görüntü işleme modülündedir. Çizgi koridorlara otomatik genişlik atanmaz; kapı referansına yaklaşım/geometri eklenmez.
- FEF verisi isteğe bağlı test örneğidir; yeni planlar için bina/kat bilgileri kullanıcı tarafından girilir.
