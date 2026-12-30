import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'adim_algilayici.dart';
import 'arama.dart';
import 'graf.dart';
import 'navigasyon_durumu.dart';
import 'navigasyon_haritasi.dart';

class NavigasyonEkrani extends StatefulWidget {
  const NavigasyonEkrani({super.key});

  @override
  State<NavigasyonEkrani> createState() => _NavigasyonEkraniState();
}

class _NavigasyonEkraniState extends State<NavigasyonEkrani>
    with WidgetsBindingObserver {
  static const qrKanali = MethodChannel('kapali_alan/qr');
  static const kanal = EventChannel('kapali_alan/hareket');
  static const kalibrasyonKanali = MethodChannel('kapali_alan/kalibrasyon');
  static const sesKanali = MethodChannel('kapali_alan/ses');
  static const sahaKanali = MethodChannel('kapali_alan/saha');
  static const yonler = {0: 'Yukarı', 90: 'Sağ', 180: 'Aşağı', 270: 'Sol'};

  late final Future<NavigasyonDurumu> veri;
  final aramaAlani = TextEditingController();
  final adimAlani = TextEditingController(text: '0,70');
  final mesafeAlani = TextEditingController(text: '20');
  StreamSubscription<dynamic>? akis;
  Future<void>? akisKapanisi;
  Timer? hazirlik;
  int oturum = 0;
  int adim = 0;
  int islenemeyenAdim = 0;
  double uzunluk = 0.70;
  bool canli = false;
  bool ornek = false;
  bool taraniyor = false;
  bool olcumSuruyor = false;
  bool olcumBekleniyor = false;
  bool ayarlar = false;
  bool aramaAcik = false;
  bool takip = true;
  bool yonYukari = false;
  bool dinleniyor = false;
  bool sesli = true;
  bool anlikAdim = true;
  String? sonSes;
  String? gorunenKat;
  String? durum;

  bool get ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get takipAcik => canli || ornek;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    veri = rootBundle
        .loadString('varliklar/ek_bina.json')
        .then((metin) => NavigasyonDurumu(Graf.jsonOku(metin)));
    if (ios) kayitliAdimUzunlugunuOku();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (ios &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached)) {
      if (dinleniyor) unawaited(sesKomutu('iptal'));
      unawaited(sesKomutu('sustur'));
    }
    if (canli &&
        !taraniyor &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached)) {
      durdur('Takibe dönmek için yeniden QR okutun.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    akisKapat();
    adimAlani.dispose();
    mesafeAlani.dispose();
    aramaAlani.dispose();
    super.dispose();
  }

  String metreYaz(double metre) =>
      metre.toStringAsFixed(3).replaceAll('.', ',');

  Future<void> kayitliAdimUzunlugunuOku() async {
    try {
      final kayit = await kalibrasyonKanali.invokeMethod<num>('oku');
      if (mounted &&
          kayit != null &&
          !takipAcik &&
          !olcumSuruyor &&
          !olcumBekleniyor &&
          adimAlani.text == '0,70') {
        adimAlani.text = metreYaz(kayit.toDouble());
      }
    } on PlatformException {
      // Yerel kayıt okunamazsa kullanıcı adım uzunluğunu elle girebilir.
    } on MissingPluginException {
      // iOS köprüsü hazırlanmamışsa elle girilen değer kullanılabilir.
    }
  }

  Future<void> adimKalibrasyonu(String islem) async {
    if (olcumBekleniyor) return;
    final mesafe = double.tryParse(
      mesafeAlani.text.trim().replaceAll(',', '.'),
    );
    if (islem != 'iptal' &&
        (mesafe == null || !mesafe.isFinite || mesafe <= 0)) {
      setState(
        () => durum = 'Ölçtüğünüz yürüyüş mesafesini metre olarak girin.',
      );
      return;
    }
    setState(() => olcumBekleniyor = true);
    try {
      if (islem == 'bitir') {
        final sonuc = await kalibrasyonKanali.invokeMapMethod<String, num>(
          islem,
          mesafe,
        );
        if (!mounted || sonuc == null) return;
        final olculen = metreYaz(sonuc['uzunluk']!.toDouble());
        adimAlani.text = olculen;
        setState(() {
          olcumSuruyor = false;
          durum =
              "${sonuc['adim']} adım ölçüldü. Adım uzunluğu $olculen m olarak kaydedildi.";
        });
      } else {
        await kalibrasyonKanali.invokeMethod<void>(islem);
        if (!mounted) return;
        setState(() {
          olcumSuruyor = islem == 'baslat';
          durum = olcumSuruyor
              ? 'Ölçtüğünüz mesafeyi yürüyün. Bitiş çizgisinde Ölçümü bitir düğmesine basın.'
              : 'Adım kalibrasyonu iptal edildi.';
        });
      }
    } on PlatformException catch (hata) {
      if (mounted)
        setState(() => durum = hata.message ?? 'Adım kalibrasyonu yapılamadı.');
    } on MissingPluginException {
      if (mounted)
        setState(() => durum = 'iPhone kalibrasyon köprüsü yüklenemedi.');
    } finally {
      if (mounted) setState(() => olcumBekleniyor = false);
    }
  }

  void akisKapat() {
    oturum++;
    hazirlik?.cancel();
    if (akis case final eski?) akisKapanisi = eski.cancel();
    akis = null;
  }

  void durdur(String mesaj) {
    akisKapat();
    if (ios) unawaited(sesKomutu('sustur'));
    setState(() {
      canli = false;
      ornek = false;
      durum = mesaj;
    });
  }

  Future<void> qrOku(NavigasyonDurumu nav) async {
    FocusScope.of(context).unfocus();
    setState(() {
      taraniyor = true;
      aramaAcik = false;
    });
    await sesKomutu('sustur');
    if (!mounted) return;
    try {
      final kod = await qrKanali.invokeMethod<String>('tara');
      if (!mounted || kod == null) return;
      final uri = Uri.tryParse(kod);
      final referans =
          uri?.scheme == 'kapali-alan' &&
              uri?.host == 'ek-bina' &&
              uri?.pathSegments.length == 1
          ? nav.graf.baslangiclar[uri!.pathSegments.single]
          : null;
      if (referans == null) {
        setState(
          () => durum = 'Bu QR kod kayıtlı bir başlangıç noktasına ait değil.',
        );
      } else {
        await baslat(nav, referans, sensor: true);
      }
    } on PlatformException catch (hata) {
      if (mounted)
        setState(() => durum = hata.message ?? 'QR tarayıcı açılamadı.');
    } on MissingPluginException {
      if (mounted) setState(() => durum = 'iPhone QR köprüsü yüklenemedi.');
    } finally {
      if (mounted) {
        setState(() => taraniyor = false);
        sesliTalimat(nav);
      }
    }
  }

  Future<void> baslat(
    NavigasyonDurumu nav,
    Baslangic referans, {
    required bool sensor,
  }) async {
    final metre = double.tryParse(adimAlani.text.trim().replaceAll(',', '.'));
    if (metre == null || !metre.isFinite || metre < 0.2 || metre > 1.5) {
      setState(
        () => durum =
            'Ayarlardan 0,20 ile 1,50 m arasında bir adım uzunluğu girin.',
      );
      return;
    }
    if (!nav.qrKonumu(referans)) {
      setState(() => durum = nav.mesaj);
      return;
    }

    akisKapat();
    final kimlik = oturum;
    FocusScope.of(context).unfocus();
    setState(() {
      adim = 0;
      islenemeyenAdim = 0;
      uzunluk = metre;
      takip = true;
      gorunenKat = null;
      canli = sensor;
      ornek = !sensor;
      durum = sensor
          ? 'QR levhasındaki yöne bakıp telefonu sabit tutun.'
          : 'Örnek yürüyüş açık.';
    });
    sonSes = null;
    if (nav.vardi) varisiBildir(nav);
    sesliTalimat(nav);
    if (!sensor) return;

    await akisKapanisi;
    if (!mounted || kimlik != oturum) return;
    hazirlik = Timer(const Duration(seconds: 12), () {
      durdur(
        'Yön okunamadı. Telefonu yana yatırmadan sabit tutup tekrar deneyin.',
      );
    });
    var adimSayaciHazir = false;
    final algi = anlikAdim ? AdimAlgilayici() : null;
    var sonSayac = 0;
    double? planYonu(num? donus) => donus == null
        ? null
        : referans.yon + nav.graf.kuzeyOfseti + donus;
    void adimGeldi(int toplam, double? yon) {
      if (toplam <= adim) return;
      if (!adimSayaciHazir) {
        adimSayaciHazir = true;
        durum = null;
      }
      adimlariIsle(nav, toplam, yon);
    }

    akis = kanal.receiveBroadcastStream({'anlik': anlikAdim}).listen(
      (olay) {
        if (!canli || kimlik != oturum || taraniyor) return;
        if (olay['kalibre'] == true) {
          hazirlik?.cancel();
          setState(
            () => durum = 'Yön kalibre edildi. İlk adımlarınızı atabilirsiniz.',
          );
          return;
        }
        final ivme = olay['ivme'] as num?;
        if (ivme != null) {
          if (algi == null) return;
          final toplam = algi.ivmeEkle(
            (olay['zaman'] as num).toDouble(),
            ivme.toDouble(),
          );
          adimGeldi(toplam, planYonu(algi.donus));
          return;
        }
        final donus = olay['donus'] as num?;
        final yon = planYonu(donus);
        if (olay['yon'] == true) {
          algi?.yonEkle((olay['zaman'] as num).toDouble(), donus?.toDouble());
          if (yon != nav.yon) setState(() => nav.yonGuncelle(yon));
          return;
        }
        final sayac = olay['adim'] as int;
        nav.sayacBildirimi(sayac, sayac - sonSayac);
        sonSayac = sayac;
        if (algi == null) {
          adimGeldi(sayac, yon);
        } else {
          final toplam = algi.sayacEkle(
            sayac,
            (olay['bitis'] as num).toDouble(),
          );
          adimGeldi(toplam, yon ?? planYonu(algi.donus));
        }
      },
      onError: (Object hata) {
        if (!canli || kimlik != oturum) return;
        durdur(
          hata is PlatformException
              ? hata.message ?? 'Hareket sensörüne erişilemedi.'
              : 'Hareket sensörüne erişilemedi.',
        );
      },
      onDone: () {
        if (canli && kimlik == oturum) durdur('Sensör takibi sonlandı.');
      },
    );
  }

  void adimlariIsle(NavigasyonDurumu nav, int toplam, double? yon) {
    final fark = toplam - adim;
    if (fark <= 0) return;
    final vardi = nav.vardi;
    final eskiRota = nav.rota;
    setState(() {
      adim = toplam;
      if (yon == null) {
        islenemeyenAdim += fark;
        nav.yonuOkunamayanAdimlar(toplam, fark);
      } else {
        for (var i = 0; i < fark; i++) {
          nav.adimEkle(uzunluk, yon, adimNo: toplam - fark + i + 1);
        }
      }
    });
    if (!vardi && nav.vardi) {
      varisiBildir(nav);
      durdur('Varış noktasına ulaştınız.');
    }
    if (eskiRota != nav.rota) sonSes = null;
    sesliTalimat(nav);
  }

  void varisiBildir(NavigasyonDurumu nav) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Varış noktasına ulaştınız.')));
  }

  Future<void> sahaGunlugunuAc(NavigasyonDurumu nav) async {
    final gunluk = nav.gunluk;
    final islem = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Saha günlüğü'),
        content: Text(
          gunluk.dolu
              ? 'Kayıt sınırına ulaşıldı. CSV’yi kaydedip yeni ölçüme başlayın.'
              : '${gunluk.acik ? "Kayıt açık" : "Kayıt kapalı"} · ${gunluk.olaySayisi} olay',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
          if (gunluk.olaySayisi > 0)
            TextButton(
              onPressed: () => Navigator.pop(context, 'temizle'),
              child: const Text('Temizle'),
            ),
          if (ios && gunluk.olaySayisi > 0)
            OutlinedButton(
              onPressed: () => Navigator.pop(context, 'aktar'),
              child: const Text('CSV dışa aktar'),
            ),
          if (!gunluk.dolu)
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, gunluk.acik ? 'durdur' : 'baslat'),
              child: Text(gunluk.acik ? 'Kaydı durdur' : 'Kaydı başlat'),
            ),
        ],
      ),
    );
    if (!mounted || islem == null) return;
    if (islem == 'baslat') {
      setState(gunluk.baslat);
    } else if (islem == 'durdur') {
      setState(gunluk.durdur);
    } else if (islem == 'temizle') {
      final onay = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Saha kaydını sil?'),
          content: const Text(
            'Bu oturumdaki olaylar silinecek. Dışa aktarılan CSV dosyaları saklanır.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sil'),
            ),
          ],
        ),
      );
      if (mounted && onay == true) setState(gunluk.temizle);
    } else if (islem == 'aktar') {
      try {
        await sahaKanali.invokeMethod<void>('csvPaylas', gunluk.csv());
      } on PlatformException catch (hata) {
        if (mounted)
          setState(() => durum = hata.message ?? 'CSV dışa aktarılamadı.');
      } on MissingPluginException {
        if (mounted) setState(() => durum = 'iPhone CSV köprüsü yüklenemedi.');
      }
    }
  }

  void hedefSec(NavigasyonDurumu nav, Oda oda) {
    FocusScope.of(context).unfocus();
    setState(() {
      nav.hedefSec(oda);
      aramaAlani.text = oda.numara.isEmpty ? oda.ad : oda.numara;
      aramaAcik = false;
      gorunenKat = oda.rotalanabilir && nav.konum != null ? null : oda.katId;
      takip = gorunenKat == null;
    });
    if (ios) unawaited(sesKomutu('sustur'));
    sonSes = null;
    if (nav.vardi) varisiBildir(nav);
    sesliTalimat(nav);
  }

  Future<void> sesKomutu(String komut, [String? metin]) async {
    if (!ios) return;
    try {
      await sesKanali.invokeMethod<void>(komut, metin);
    } on PlatformException {
      // Yazılı yönlendirme ses servisine bağlı kalmaz.
    } on MissingPluginException {
      // Önceki iOS derlemesinde ses köprüsü bulunmayabilir.
    }
  }

  void sesliTalimat(NavigasyonDurumu nav) {
    if (!ios || !sesli || dinleniyor || taraniyor) return;
    final talimat = nav.talimat;
    final metin = nav.vardi ? 'Hedefe vardınız.' : talimat?.metin;
    if (metin == null) {
      if (sonSes != null) unawaited(sesKomutu('sustur'));
      sonSes = null;
      return;
    }
    final mesafe = nav.katOlcekli ? talimat?.mesafe.round() ?? 0 : 0;
    final donus = metin.endsWith('dönün.');
    final sesAnahtari = '$metin:${donus && mesafe <= 3}';
    if (sesAnahtari == sonSes) return;
    sonSes = sesAnahtari;
    final cumle = mesafe <= 1 || !donus
        ? metin
        : '$mesafe metre sonra ${metin[0].toLowerCase()}${metin.substring(1)}';
    unawaited(sesKomutu('soyle', cumle));
  }

  Future<void> sesleAra(NavigasyonDurumu nav) async {
    if (dinleniyor) {
      await sesKomutu('iptal');
      return;
    }
    if (!ios) {
      setState(() => durum = 'Türkçe sesli arama iPhone’da kullanılabilir.');
      return;
    }
    FocusScope.of(context).unfocus();
    final odalar = {...nav.graf.odalar, ...nav.graf.hedefler}.values;
    final kat = nav.konumKati ?? gorunenKat;
    final ipuclari = {
      for (final oda in odalar)
        if (kat == null || oda.katId == kat) ...oda.takmaAdlar,
      for (final oda in odalar)
        if (kat == null || oda.katId == kat)
          if (oda.numara.isNotEmpty) oda.numara else oda.ad,
      for (final oda in odalar)
        if (oda.numara.isNotEmpty) oda.numara else oda.ad,
    }.take(100).toList();
    setState(() {
      dinleniyor = true;
      aramaAcik = false;
      durum = 'Dinleniyor. Oda numarasını veya hedef adını söyleyin.';
    });
    String? duyulan;
    String? hata;
    try {
      duyulan = await sesKanali.invokeMethod<String>('dinle', ipuclari);
    } on PlatformException catch (sorun) {
      hata = sorun.message ?? 'Sesli arama açılamadı.';
    } on MissingPluginException {
      hata = 'iPhone ses köprüsü yüklenemedi.';
    } finally {
      if (mounted)
        setState(() {
          dinleniyor = false;
          durum = hata;
        });
    }
    if (!mounted || duyulan == null || duyulan.trim().isEmpty) return;

    final adaylar = sesliOdaAra(nav.graf, duyulan);
    if (adaylar.isEmpty) {
      setState(
        () => durum =
            '“$duyulan” için oda bulunamadı. Tekrar söyleyin veya hedefi yazın.',
      );
      return;
    }
    final secilen = await showDialog<Oda>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          adaylar.length == 1
              ? '${adaylar.single.ad} mı demek istediniz?'
              : 'Hangi hedefi söylediniz?',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Duyulan: $duyulan'),
              if (adaylar.length > 1)
                for (final oda in adaylar)
                  ListTile(
                    title: Text(oda.ad),
                    subtitle: oda.rotalanabilir
                        ? null
                        : const Text('Planda göster · Rota yok'),
                    onTap: () => Navigator.pop(context, oda),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          if (adaylar.length == 1)
            FilledButton(
              onPressed: () => Navigator.pop(context, adaylar.single),
              child: Text(
                adaylar.single.rotalanabilir
                    ? 'Hedefi onayla'
                    : 'Planda göster',
              ),
            ),
        ],
      ),
    );
    if (mounted && secilen != null) hedefSec(nav, secilen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder(
        future: veri,
        builder: (context, sonuc) {
          if (sonuc.hasError) {
            return const Center(child: Text('Kat planı verisi yüklenemedi.'));
          }
          final nav = sonuc.data;
          if (nav == null)
            return const Center(child: CircularProgressIndicator());
          return SafeArea(
            child: Column(
              children: [
                _ustAlan(nav),
                Expanded(child: _harita(nav)),
                if (MediaQuery.viewInsetsOf(context).bottom == 0) _altAlan(nav),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _ustAlan(NavigasyonDurumu nav) {
    final adaylar = aramaAcik ? odaAra(nav.graf, aramaAlani.text) : <Oda>[];
    final talimat = nav.talimat;
    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mühendislik Ek Binası',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: nav.gunluk.acik
                      ? 'Saha günlüğü · Kayıt açık'
                      : 'Saha günlüğü',
                  onPressed: dinleniyor || taraniyor
                      ? null
                      : () => sahaGunlugunuAc(nav),
                  icon: Icon(
                    nav.gunluk.acik
                        ? Icons.fiber_manual_record
                        : Icons.receipt_long_outlined,
                  ),
                  color: nav.gunluk.acik ? Colors.red.shade700 : null,
                ),
                IconButton(
                  tooltip: 'Kalibrasyon ayarları',
                  onPressed: dinleniyor
                      ? null
                      : () => setState(() {
                          ayarlar = !ayarlar;
                          aramaAcik = false;
                        }),
                  icon: Icon(ayarlar ? Icons.close : Icons.tune),
                ),
              ],
            ),
            if (ayarlar)
              _ayarAlani(nav)
            else ...[
              TextField(
                controller: aramaAlani,
                readOnly: dinleniyor,
                onTap: () => setState(() => aramaAcik = true),
                onChanged: (_) => setState(() => aramaAcik = true),
                onSubmitted: (_) {
                  if (adaylar.length == 1) hedefSec(nav, adaylar.single);
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Oda adı veya numarası',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (aramaAlani.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Hedefi temizle',
                          icon: const Icon(Icons.clear),
                          onPressed: dinleniyor
                              ? null
                              : () {
                                  setState(() {
                                    aramaAlani.clear();
                                    nav.hedefiTemizle();
                                    gorunenKat = null;
                                    takip = true;
                                    aramaAcik = false;
                                  });
                                  sesliTalimat(nav);
                                },
                        ),
                      IconButton(
                        tooltip: dinleniyor
                            ? 'Dinlemeyi iptal et'
                            : 'Sesle hedef arama',
                        icon: Icon(
                          dinleniyor
                              ? Icons.stop_circle_outlined
                              : Icons.mic_none,
                        ),
                        onPressed: taraniyor || olcumSuruyor || olcumBekleniyor
                            ? null
                            : () => sesleAra(nav),
                      ),
                    ],
                  ),
                  filled: true,
                  fillColor: const Color(0xffeef3f8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (aramaAcik && aramaAlani.text.trim().isNotEmpty)
                if (adaylar.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Oda bulunamadı.'),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 155),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: adaylar.length,
                      itemBuilder: (context, i) {
                        final oda = adaylar[i];
                        return ListTile(
                          dense: true,
                          title: Text(oda.ad),
                          subtitle: oda.rotalanabilir
                              ? null
                              : const Text('Rota yok · Planda göster'),
                          leading: Icon(
                            oda.rotalanabilir
                                ? Icons.place_outlined
                                : Icons.info_outline,
                          ),
                          onTap: () => hedefSec(nav, oda),
                        );
                      },
                    ),
                  ),
              if (!aramaAcik && (talimat != null || nav.vardi))
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xff173554),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        nav.vardi
                            ? Icons.flag
                            : nav.beklenenKat != null
                            ? Icons.layers
                            : Icons.navigation,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          talimat?.metin ?? 'Varış noktasına ulaştınız',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (talimat != null &&
                          nav.beklenenKat == null &&
                          nav.katOlcekli)
                        Text(
                          '${talimat.mesafe.round()} m',
                          style: const TextStyle(color: Colors.white),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _ayarAlani(NavigasyonDurumu nav) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (ios)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sesli talimatlar'),
          value: sesli,
          onChanged: (acik) {
            setState(() => sesli = acik);
            sonSes = null;
            if (acik && takipAcik) sesliTalimat(nav);
            if (!acik) unawaited(sesKomutu('sustur'));
          },
        ),
      if (ios)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Anında adım algılama (deneysel)'),
          subtitle: const Text('Değişiklik sonraki QR okutmada geçerli olur.'),
          value: anlikAdim,
          onChanged: takipAcik
              ? null
              : (acik) => setState(() => anlikAdim = acik),
        ),
      TextField(
        controller: adimAlani,
        enabled: !takipAcik && !olcumSuruyor && !olcumBekleniyor,
        decoration: const InputDecoration(labelText: 'Adım uzunluğu (m)'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      if (ios && !takipAcik) ...[
        TextField(
          controller: mesafeAlani,
          enabled: !olcumSuruyor && !olcumBekleniyor && !taraniyor,
          decoration: const InputDecoration(
            labelText: 'Kalibrasyon mesafesi (m)',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        OutlinedButton(
          onPressed: olcumBekleniyor || taraniyor
              ? null
              : () => adimKalibrasyonu(olcumSuruyor ? 'bitir' : 'baslat'),
          child: Text(
            olcumSuruyor ? 'Ölçümü bitir' : 'Adım kalibrasyonunu başlat',
          ),
        ),
        if (olcumSuruyor)
          TextButton(
            onPressed: olcumBekleniyor ? null : () => adimKalibrasyonu('iptal'),
            child: const Text('Ölçümü iptal et'),
          ),
      ],
    ],
  );

  Widget _harita(NavigasyonDurumu nav) {
    final graf = nav.graf;
    final kat =
        graf.katlar[gorunenKat ?? nav.konumKati] ?? graf.katlar.values.first;
    final rota = nav.rota?.parcalar
        .where((parca) => parca.katId == kat.id)
        .firstOrNull;
    final buKatta = nav.konumKati == kat.id;
    final hedef = nav.hedef;
    final hedefNoktasi = hedef?.katId == kat.id
        ? (graf.dugumler[nav.rota?.yol.lastOrNull ?? hedef?.dugumId]?.konum ??
              hedef?.konum)
        : null;
    return Stack(
      children: [
        Positioned.fill(
          child: NavigasyonHaritasi(
            kat: kat,
            rota: rota?.noktalar ?? const [],
            konum: buKatta ? nav.konum : null,
            hedef: hedefNoktasi,
            yon: buKatta ? nav.yon : null,
            guvenMetre: nav.guvenYaricapi,
            ilerlemeMetre: buKatta ? nav.ilerleme : 0,
            takip: takip && buKatta,
            yonYukari: yonYukari,
            takibiKapat: () => setState(() => takip = false),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButton<String>(
                value: kat.id,
                underline: const SizedBox(),
                items: [
                  for (final secenek in graf.katlar.values)
                    DropdownMenuItem(
                      value: secenek.id,
                      child: Text(secenek.ad),
                    ),
                ],
                onChanged: (katId) => setState(() {
                  gorunenKat = katId;
                  takip = false;
                }),
              ),
            ),
          ),
        ),
        if (!kat.grafHazir)
          const Positioned(
            top: 64,
            left: 12,
            right: 12,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('3. kat için rota ağı hazırlanıyor')),
            ),
          ),
        if (nav.konum != null)
          Positioned(
            bottom: 12,
            right: 12,
            child: Column(
              children: [
                IconButton.filledTonal(
                  tooltip: yonYukari ? 'Plan yukarı' : 'Yön yukarı',
                  icon: Icon(
                    yonYukari ? Icons.explore : Icons.explore_outlined,
                  ),
                  onPressed: () => setState(() {
                    yonYukari = !yonYukari;
                    gorunenKat = null;
                    takip = true;
                  }),
                ),
                IconButton.filledTonal(
                  tooltip: takip ? 'Haritayı serbest gez' : 'Konumumu takip et',
                  icon: Icon(
                    takip ? Icons.pan_tool_outlined : Icons.my_location,
                  ),
                  onPressed: () => setState(() {
                    takip = !takip;
                    if (takip) gorunenKat = null;
                  }),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _altAlan(NavigasyonDurumu nav) {
    final kalan = nav.kalan;
    final dakika = kalan == null ? null : math.max(1, (kalan / 72).ceil());
    final uyarilar = [
      if (nav.rota != null && !nav.rotaOlcekli)
        'Ölçek ayarsız. Mesafe ve süre gösterilemiyor.',
      if (nav.graf.demo) 'Pilot demo · Rota ve ölçek saha onayı bekliyor.',
      if (nav.mesaj case final mesaj?) mesaj,
      if (durum case final mesaj?)
        if (mesaj != nav.mesaj) mesaj,
      if (takipAcik && islenemeyenAdim > 0)
        '$islenemeyenAdim adımda yön okunamadı.',
    ];
    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (kalan != null && !nav.vardi)
              Text(
                '${kalan.round()} m kaldı · Yaklaşık $dakika dk',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            for (final uyari in uyarilar)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(uyari, style: const TextStyle(fontSize: 12)),
              ),
            if (!nav.vardi && nav.rota != null)
              OutlinedButton.icon(
                onPressed: () {
                  setState(nav.varisiOnayla);
                  durdur('Varış noktasına ulaştınız.');
                  varisiBildir(nav);
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Ulaştım'),
              ),
            if (ornek && nav.beklenenKat == null)
              Wrap(
                spacing: 6,
                children: [
                  for (final secenek in yonler.entries)
                    OutlinedButton(
                      onPressed: () =>
                          adimlariIsle(nav, adim + 1, secenek.key.toDouble()),
                      child: Text(secenek.value),
                    ),
                ],
              ),
            if (ios)
              FilledButton.icon(
                onPressed:
                    taraniyor || dinleniyor || olcumSuruyor || olcumBekleniyor
                    ? null
                    : () => qrOku(nav),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(
                  nav.referans == null
                      ? 'Başlangıç QR kodunu okut'
                      : nav.beklenenKat != null
                      ? 'Yeni katın QR kodunu okut'
                      : 'QR ile konumu düzelt',
                ),
              )
            else if (!ornek || nav.beklenenKat != null)
              FilledButton.icon(
                onPressed: () {
                  final katId =
                      nav.beklenenKat ??
                      gorunenKat ??
                      nav.graf.katlar.keys.first;
                  final referans = nav.graf.baslangiclar.values
                      .where(
                        (r) => nav.graf.dugumler[r.dugumId]?.katId == katId,
                      )
                      .firstOrNull;
                  if (referans == null) {
                    setState(
                      () => durum = 'Bu katta örnek başlangıç noktası yok.',
                    );
                    return;
                  }
                  baslat(nav, referans, sensor: false);
                },
                icon: const Icon(Icons.directions_walk),
                label: Text(
                  nav.beklenenKat == null
                      ? 'Örnek yürüyüşü başlat'
                      : 'Yeni kat QR örneği',
                ),
              ),
            if (takipAcik)
              TextButton(
                onPressed: () => durdur('Takip durduruldu.'),
                child: const Text('Takibi durdur'),
              ),
          ],
        ),
      ),
    );
  }
}
