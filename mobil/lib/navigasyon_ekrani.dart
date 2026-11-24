import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
      if (mounted) setState(() => taraniyor = false);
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
    if (nav.vardi) varisiBildir(nav);
    if (!sensor) return;

    await akisKapanisi;
    if (!mounted || kimlik != oturum) return;
    hazirlik = Timer(const Duration(seconds: 12), () {
      durdur(
        'Yön okunamadı. Telefonu yana yatırmadan sabit tutup tekrar deneyin.',
      );
    });
    var adimSayaciHazir = false;
    akis = kanal.receiveBroadcastStream().listen(
      (olay) {
        if (!canli || kimlik != oturum || taraniyor) return;
        if (olay['kalibre'] == true) {
          hazirlik?.cancel();
          setState(
            () => durum = 'Yön kalibre edildi. İlk adımlarınızı atabilirsiniz.',
          );
          return;
        }
        final donus = olay['donus'] as num?;
        final yon = donus == null
            ? null
            : referans.yon + nav.graf.kuzeyOfseti + donus;
        if (olay['yon'] == true) {
          if (yon != nav.yon) setState(() => nav.yonGuncelle(yon));
          return;
        }
        if (!adimSayaciHazir) {
          adimSayaciHazir = true;
          durum = null;
        }
        adimlariIsle(nav, olay['adim'] as int, yon);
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
    setState(() {
      adim = toplam;
      if (yon == null) {
        islenemeyenAdim += fark;
      } else {
        for (var i = 0; i < fark; i++) {
          nav.adimEkle(uzunluk, yon);
        }
      }
    });
    if (!vardi && nav.vardi) varisiBildir(nav);
  }

  void varisiBildir(NavigasyonDurumu nav) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(nav.mesaj ?? 'Hedefe vardınız.')));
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
    if (nav.vardi) varisiBildir(nav);
  }

  void sesiAcikla() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sesle hedef arama'),
        content: const Text(
          'Ses girişi henüz etkin değil. Şimdilik oda numarasını veya adını yazabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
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
                  tooltip: 'Kalibrasyon ayarları',
                  onPressed: () => setState(() {
                    ayarlar = !ayarlar;
                    aramaAcik = false;
                  }),
                  icon: Icon(ayarlar ? Icons.close : Icons.tune),
                ),
              ],
            ),
            if (ayarlar)
              _ayarAlani()
            else ...[
              TextField(
                controller: aramaAlani,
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
                          onPressed: () => setState(() {
                            aramaAlani.clear();
                            nav.hedefiTemizle();
                            gorunenKat = null;
                            takip = true;
                            aramaAcik = false;
                          }),
                        ),
                      IconButton(
                        tooltip: 'Sesle hedef arama',
                        icon: const Icon(Icons.mic_none),
                        onPressed: sesiAcikla,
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
                          talimat?.metin ?? 'Hedefe vardınız',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (talimat != null && nav.beklenenKat == null)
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

  Widget _ayarAlani() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
        ? (graf.dugumler[hedef?.dugumId]?.konum ?? hedef?.konum)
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
                onPressed: taraniyor || olcumSuruyor || olcumBekleniyor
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
