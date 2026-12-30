# Kapalı alan konum takibi

Flutter prototipi, Mühendislik Ek Binası'nın dört kat planını ve pilot
referans noktalarını yerel varlık olarak açar. 3. katın oda, kapı ve koridor etiketleri ile rota ağı pilota eklendi.
Öğretim elemanı odalarının bulunduğu bölüm ölçüldü ve bu bölümde yürüyüş denemesi yapıldı; kalan alanların ölçümü ve testleri planlandı. Kat planı, metin arama, rota ve hareket
takibi telefon üzerinde işler. Sesle hedef arama, iOS'un cihazda Türkçe
tanımayı desteklemesine bağlıdır.

İmzalı iOS derlemesinin iPhone 13'e kurulup açıldığı doğrulandı. Aşağıdaki
testler sensörsüz rota ve konum davranışını denetler. 10 Aralık 2026’da gerçek
yürüyüş denemeleri yapıldı; CSV günlükleri ve ekran kaydı alındı. Gecikme,
konum kayması ve varış bildirimi sorunları gözlendi. 15 Aralık’taki konum ve
varış düzenlemelerinin ardından cihazda tekrar saha testi henüz yapılmadı.
Çevrimdışı Türkçe ses tanıma ayrıca doğrulanacak.

## iPhone 13 deneyi

Flutter 3.41+, tam Xcode ve iOS 16+ hazır olduğunda proje kökünden:

```sh
bash mobil/hazirla.sh
cd mobil
flutter pub get --offline
flutter devices
flutter run -d <iphone-cihaz-kimliği>
```

`hazirla.sh` platform iskeletini yerel Flutter şablonundan üretir, planları
kopyalar ve iOS köprüsünü Runner'a yerleştirir. iOS değişikliklerini
`ios_kaynak/AppDelegate.swift` dosyasında yapıp betiği yeniden çalıştırın.
İlk cihaz kurulumunda iPhone'da Geliştirici Modu ve Xcode'da Runner için
imzalama gerekir. Çevrimdışı paket çözümleme yerel Flutter önbelleğine bağlıdır.
Sensörsüz örnek yürüyüş için `flutter run -d chrome` kullanılabilir.

1. [Pilot QR kartlarını](pilot_qr_kodlari.html) açın. Kartları kullanmadan önce
   başlangıç noktalarının ve yönlerinin gerçek koridordaki karşılığını
   doğrulayın. Kat planında zemin başlangıcı sağa, 1. ve 2. kat sahanlıkları
   aşağıya bakacak şekilde tanımlıdır. Kartı doğru başlangıç noktasından,
   tanımlı yöne bakarken okutabileceğiniz şekilde yerleştirin.
2. iPhone'da **Başlangıç QR kodunu okut** düğmesine basın. İlk kullanımda kamera
   ve Hareket ve Fitness izinlerini verin. Uygulama QR kimliğinden katı,
   başlangıç koordinatını ve başlangıç yönünü yükler.
3. Karttaki yöne bakarken telefonu önünüzde sabit tutun. Dik tutuşta ekran
   size dönük, öne eğik tutuşta üst kenar yürüyüş yönünüzle hizalı olsun.
4. Düz yürüyüş ve 90° dönüş deneylerinde gerçek bitiş noktasını plan üzerindeki
   izle karşılaştırın. Takip sırasında başka bir kayıtlı noktaya ulaşırsanız
   **QR ile konumu düzelt** düğmesiyle o noktadan yeni bir takip başlatın.

## Konum hesabı

Core Motion telefon yönünü ve toplam adımı okur. Yön oku, adım sayımı
beklenmeden yaklaşık 10 Hz sıklıkta güncellenir. Yerçekimi vektörü, cihazın
sağ ekseniyle birlikte yatay ileri yönü belirler. Bu hesap dik ve öne eğik
tutuş arasında sürekli değişir. Telefon yana yatıp sağ ekseni yerçekimine
yaklaştığında yön belirsizleşir. QR başlangıcındaki yön, sensörün göreli
yönünü kat planına bağlar.

Tek adımda bildirimin bitişine yakın yön kullanılır. Toplu bildirimde önceki
adım güncellemesinden itibaren alınan geçerli açıların dairesel ortalaması
kullanılır. Böylece 359° ve 1° gibi örnekler 0° çevresinde birleşir. Örnekler
yetersiz veya birbirine zıtsa ilgili adımlar işlenemeyen adım sayısına eklenir.

**Anında adım algılama (deneysel):** iPhone'un adım sayacı bildirimleri toplu
gelir. Bu seçenek açıkken adımlar düşey ivmenin 50 Hz örneklerinden anında
bulunur. Yanlış saymayı azaltmak için ilk üç düzenli adım birlikte gösterilir.
Her sayaç bildirimi toplamı düzeltir: eksik adım eklenir, fazla adımda konum
sayaç yetişene kadar bekler. Eşikler gerçek yürüyüşle ayarlanmadı. Seçenek
**Kalibrasyon ayarları** menüsündedir ve takip kapalıyken değiştirilir. Saha
günlüğündeki `sayac` satırı ile aynı `adim_no` değerini taşıyan `adim` satırının
zaman farkı, kazanılan süreyi gösterir.

```sh
dart --enable-asserts mobil/test/adim_algilayici_test.dart
```

Adım uzunluğu varsayılan olarak 0,70 m’dir. Ölçek kat verisinden alınır:
zemin, 1. ve 2. katta geçici 20 px/m; 3. katta yatay 18,1 px/m ve
düşey 30,9 px/m değerleri tanımlıdır. Üçüncü kattaki kısmi ölçüm,
bütün katların ölçek doğrulamasının tamamlandığı anlamına gelmez.
Takip ön planda ve QR ile belirlenen katta çalışır. Kat değiştirdiğinizde yeni
katın QR kodunu okutun. QR bulunmayan noktadan otomatik başlangıç, sensörle kat
değişimi algılama ve duvar geometrisiyle konum düzeltme araştırma konularıdır.

Adım uzunluğunu ölçmek için takip kapalıyken düz bir hatta ölçtüğünüz mesafeyi
girin. Başlangıç çizgisinde **Adım kalibrasyonunu başlat** düğmesine basın,
başlangıç mesajından sonra yürüyün ve bitiş çizgisinde **Ölçümü bitir**
düğmesine basın. Uygulama mesafeyi iOS adım sayısına böler ve sonucu cihazda
saklar. Sonraki açılışta bu değer adım uzunluğu alanına yüklenir.

iPhone 13 üzerinde dik ve eğik tutuşta yönün işareti ve kararlılığı, tutuş
değiştirirken okunamayan adım sayısı, toplu bildirimin L dönüşteki hatası ve
20 m ölçümünün tekrarlanabilirliği ile uygulama yeniden açıldığında kaydın
yüklenmesi doğrulanmalıdır. Toplu bildirim her adımın açısını ayrı vermediği
için keskin dönüşlerde ortalama yön hâlâ konum hatası üretebilir.

## Rota çekirdeği testleri

Mobil ekranın kullandığı saf Dart graf yükleme, rota hesabı ve oda araması
depo kökünden aşağıdaki komutla ek paket kurmadan test edilebilir.

```sh
dart --enable-asserts mobil/test/rota_test.dart
```

Test, şema sürümü 3 olan dört katlı pilot verisini ve Python rota servisinin
[`test/veri/rota_referans.json`](test/veri/rota_referans.json) çıktısını okur.
Düğüm sırasını, mesafeyi, kat parçalarını, talimatları ve hata mesajlarını
karşılaştırır.

## Konum motoru testleri

Geçerli katın rota parçasını alan saf Dart motoru, adım tahminini rota
üzerine izdüşürür. Güven yarıçapı QR sonrasında 0,5 m'den başlar ve her
adımda 0,1 m artar. Bu değerler saha kalibrasyonu bekleyen varsayımlardır.
Motorun sensörsüz testini depo kökünden çalıştırın.

```sh
dart --enable-asserts mobil/test/konum_motoru_test.dart
```

## Navigasyon ekranı

Kat planı uygulama açıldığında görünür. Oda adı veya numarası arayarak hedef
seçin ve başlangıç QR kodunu okutun. Pilot ağdaki kayıtlı kapılara metinle rota
alınabilir. Bağlantısız odalar haritada işaretlenir ve rota durumu gösterilir.
Adım uzunluğu ve kalibrasyon sağ üstteki **Kalibrasyon ayarları** menüsündedir.

Üst kart sıradaki dönüşü ve mesafesini, alt kart toplam kalan mesafeyi ve
yaklaşık yürüyüş süresini gösterir. Mavi nokta konum tahminidir. Yön yukarı ve
serbest gezinme harita üzerindeki düğmelerle seçilebilir. Kat geçişinde
önerilen kattaki QR kodunu okutun. QR düzeltmesi hedefi korur. Konum rota
dışına çıktığında yakın bir bağlantıdan yeniden rota denenir. Uygun bağlantı
bulunamazsa konumu QR ile düzeltmek gerekir.

Pilot rota ve ölçek için saha doğrulaması henüz tüm alanlarda tamamlanmadı. iPhone’da mikrofon düğmesi
Apple Speech ile kısa bir Türkçe hedef dinler. Sonuç ekranda onaylanınca
hedef seçilir. Cihaz çevrimdışı Türkçe tanımayı desteklemiyorsa metin
araması kullanılabilir. Sesli talimatlar ayarlardan kapatılabilir ve
cihazdaki Türkçe sistem seslerini kullanır. Türkçe tanıma kalitesi ve
uçak modundaki ses akışı cihazda doğrulanmalıdır.

```sh
dart --enable-asserts mobil/test/navigasyon_durumu_test.dart
```

## Saha günlüğü

Sağ üstteki **Saha günlüğü** menüsünden **Kaydı başlat** seçeneğini kullanın.
Günlük, adım ve yön verisini, ham ve eşlenmiş konumu, güven yarıçapını,
sapmayı, yeniden rotayı, kat geçişini ve varışı zaman damgasıyla kaydeder.
**Kaydı durdur → CSV dışa aktar** ile iOS paylaşım menüsünü açın ve
**Dosyalara Kaydet** seçeneğini kullanın.

Günlük uygulama oturumu boyunca bellekte tutulur. Uygulamayı kapatmadan
önce veriyi dışa aktarın. Kayıt 10.000 satıra ulaştığında durur. Senaryolar,
CSV alanları ve boş ölçüm tabloları [saha test protokolünde](saha_test_protokolu.md)
yer alıyor.

```sh
dart --enable-asserts mobil/test/saha_gunlugu_test.dart
```

## Alternatif graf ve yerel kişi takma adları

Varsayılan hazırlık komutu mevcut pilotu kullanır. Ayrı hibrit modeli denemek
için depo kökünden:

```sh
bash mobil/hazirla.sh --veri veriler/pilot/ek_bina_otomatik.json
```

İsteğe bağlı `--kisiler veriler/yerel/kisiler.json` argümanı, oda kimliğini ad
listesine eşleyen yerel JSON'dan kişi adlarını yalnızca
`mobil/varliklar/ek_bina.json` dosyasına takma ad olarak yazar. Bu varlık
kişisel adlar eklenmişse yalnız yerel test derlemelerinde kullanılmalıdır.
`--kisiler` olmadan hazırlık betiğini yeniden çalıştırmak kişi adları içermeyen
kaynak kopyayı geri yükler.

Ölçeği ayarsız bir kat için piksel uzunluklarıyla rota seçilebilir. Arayüz
mesafe ve süreyi gizler. Adımdan konum güncellemesi o katın ölçeği girilene
kadar durur, QR ile konum doğrulanabilir.
