# Kapalı alan konum takibi

Flutter prototipi, Mühendislik Ek Binası'nın üç kat planını ve pilot referans
noktalarını yerel varlık olarak açar. iPhone uygulaması çalışırken sunucu ve
internet gerekmez.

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
2. iPhone'da **QR okut ve takibi başlat** düğmesine basın. İlk kullanımda kamera
   ve Hareket ve Fitness izinlerini verin. Uygulama QR kimliğinden katı,
   başlangıç koordinatını ve başlangıç yönünü yükler.
3. Karttaki yöne bakarken telefonu ekranı yukarı bakacak şekilde sabit tutun.
   Takip açılınca telefonun üst kenarını yürüyüş yönünüzde tutarak ilerleyin.
4. Düz yürüyüş ve 90° dönüş deneylerinde gerçek bitiş noktasını plan üzerindeki
   izle karşılaştırın. Takip sırasında başka bir kayıtlı noktaya ulaşırsanız
   **QR ile konumu düzelt** düğmesiyle o noktadan yeni bir takip başlatın.

## Konum hesabı

Core Motion telefon yönünü ve toplam adımı okur. Yön oku, adım sayımı
beklenmeden yaklaşık 10 Hz sıklıkta güncellenir. Konum, iOS yeni adım
bildirdiğinde adım boyu, plan ölçeği ve adım bildiriminin zamanına yakın yön
örneğiyle ilerler. Yakın ve geçerli bir yön örneği bulunmayan adımlar ekranda
ayrıca sayılır. Toplu adım bildirimleri tek bir açıyla işlendiği için dönüşlerde
sapma oluşabilir.

Adım uzunluğu varsayılan olarak 0,70 m ve pilot ölçeği 20 piksel/metredir.
Takip ön planda ve QR ile belirlenen katta çalışır. Kat değiştirdiğinizde yeni
katın QR kodunu okutun. QR bulunmayan noktadan otomatik başlangıç, sensörle kat
değişimi algılama ve duvar/koridor düzeltmesi saha verisinden sonraki aşamalardır.

## Rota çekirdeği testleri

Saf Dart graf yükleme, rota hesabı ve oda araması henüz mobil ekrana bağlı
değildir. Depo kökünden aşağıdaki komutla ek paket kurmadan test edilebilir.

```sh
dart mobil/test/rota_test.dart
```

Test, sürüm 2 pilot verisini ve Python rota servisinin
[`test/veri/rota_referans.json`](test/veri/rota_referans.json) çıktısını okur.
Düğüm sırasını, mesafeyi, kat parçalarını, talimatları ve hata mesajlarını
karşılaştırır.

## Konum motoru testleri

Geçerli katın rota parçasını alan saf Dart motoru, adım tahminini rota
üzerine izdüşürür. Güven yarıçapı QR sonrasında 0,5 m'den başlar ve her
adımda 0,1 m artar. Bu değerler saha kalibrasyonu bekleyen varsayımlardır.
Motorun sensörsüz testini depo kökünden çalıştırın.

```sh
dart mobil/test/konum_motoru_test.dart
```
