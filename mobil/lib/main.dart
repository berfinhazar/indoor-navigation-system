import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'konum.dart';

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff096b60)),
    ),
    home: const TakipEkrani(),
  ));
}

class Referans {
  const Referans(this.id, this.ad, this.kat, this.boyut, this.olcek,
      this.nokta, this.baslangicYonu);

  final String id;
  final double baslangicYonu;

  final String ad;
  final String kat;
  final Size boyut;
  final double olcek;
  final Offset nokta;

  static Future<List<Referans>> yukle() async {
    final veri = jsonDecode(
        await rootBundle.loadString('varliklar/ek_bina.json'));
    return [
      for (final referans in veri['anchors']) _referans(veri, referans),
    ];
  }

  static Referans _referans(dynamic veri, dynamic referans) {
    final dugum = (veri['nodes'] as List)
        .firstWhere((dugum) => dugum['id'] == referans['node_id']);
    final kat = (veri['floors'] as List)
        .firstWhere((kat) => kat['id'] == dugum['floor_id']);
    final xy = dugum['xy'] as List;
    return Referans(
      referans['id'],
      referans['name'],
      kat['id'],
      Size(kat['width'].toDouble(), kat['height'].toDouble()),
      kat['pixels_per_metre'].toDouble(),
      Offset(xy[0].toDouble(), xy[1].toDouble()),
      (referans['heading_deg'] as num).toDouble(),
    );
  }
}

class TakipEkrani extends StatefulWidget {
  const TakipEkrani({super.key});

  @override
  State<TakipEkrani> createState() => _TakipEkraniState();
}

class _TakipEkraniState extends State<TakipEkrani>
    with WidgetsBindingObserver {
  static const qrKanali = MethodChannel('kapali_alan/qr');
  static const kanal = EventChannel('kapali_alan/hareket');
  static const kalibrasyonKanali = MethodChannel('kapali_alan/kalibrasyon');
  static const yonler = {0: '↑ Yukarı', 90: '→ Sağa', 180: '↓ Aşağı', 270: '← Sola'};

  final veri = Referans.yukle();
  final adimAlani = TextEditingController(text: '0,70');
  final mesafeAlani = TextEditingController(text: '20');
  final harita = TransformationController();
  StreamSubscription<dynamic>? akis;
  Timer? hazirlik;
  Referans? secilen;
  final iz = <Offset>[];
  int adim = 0;
  int islenemeyenAdim = 0;
  final sonYon = ValueNotifier<double?>(null);
  double uzunluk = 0.70;
  bool canli = false;
  bool ornek = false;
  bool taraniyor = false;
  bool olcumSuruyor = false;
  bool olcumBekleniyor = false;
  bool yonGecerli = true;
  String durum = 'Başlangıç noktasındaki QR kodu okutun.';

  bool get ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get takipAcik => canli || ornek;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (ios) kayitliAdimUzunlugunuOku();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (canli && (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached)) {
      durdur('Uygulama arka plana geçti. Yeniden başlamak için QR okutun.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    hazirlik?.cancel();
    akis?.cancel();
    adimAlani.dispose();
    mesafeAlani.dispose();
    harita.dispose();
    sonYon.dispose();
    super.dispose();
  }

  String metreYaz(double metre) => metre.toStringAsFixed(3).replaceAll('.', ',');

  Future<void> kayitliAdimUzunlugunuOku() async {
    try {
      final kayit = await kalibrasyonKanali.invokeMethod<num>('oku');
      if (mounted && kayit != null && !takipAcik && !olcumSuruyor &&
          !olcumBekleniyor && adimAlani.text == '0,70') {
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
    final mesafe = double.tryParse(mesafeAlani.text.trim().replaceAll(',', '.'));
    if (islem != 'iptal' && (mesafe == null || !mesafe.isFinite || mesafe <= 0)) {
      setState(() => durum = 'Ölçtüğünüz yürüyüş mesafesini metre olarak girin.');
      return;
    }
    setState(() => olcumBekleniyor = true);
    try {
      if (islem == 'bitir') {
        final sonuc = await kalibrasyonKanali.invokeMapMethod<String, num>(islem, mesafe);
        if (!mounted || sonuc == null) return;
        final olculen = metreYaz(sonuc['uzunluk']!.toDouble());
        adimAlani.text = olculen;
        setState(() {
          olcumSuruyor = false;
          durum = "${sonuc['adim']} adım ölçüldü. Adım uzunluğu $olculen m olarak kaydedildi.";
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
      if (mounted) setState(() => durum = hata.message ?? 'Adım kalibrasyonu yapılamadı.');
    } on MissingPluginException {
      if (mounted) setState(() => durum = 'iPhone kalibrasyon köprüsü yüklenemedi.');
    } finally {
      if (mounted) setState(() => olcumBekleniyor = false);
    }
  }

  void durdur(String mesaj) {
    hazirlik?.cancel();
    akis?.cancel();
    akis = null;
    setState(() {
      canli = false;
      ornek = false;
      durum = mesaj;
    });
  }

  Future<void> qrOku(List<Referans> referanslar) async {
    FocusScope.of(context).unfocus();
    if (takipAcik) durdur('QR taraması için takip durdu.');
    setState(() => taraniyor = true);
    try {
      final kod = await qrKanali.invokeMethod<String>('tara');
      if (!mounted || kod == null) return;
      for (final referans in referanslar) {
        if (kod == 'kapali-alan://ek-bina/${referans.id}') {
          baslat(referans, sensor: true);
          return;
        }
      }
      setState(() => durum = 'Bu QR kod kayıtlı bir başlangıç noktasına ait değil.');
    } on PlatformException catch (hata) {
      if (mounted) setState(() => durum = hata.message ?? 'QR tarayıcı açılamadı.');
    } on MissingPluginException {
      if (mounted) setState(() => durum = 'iPhone QR köprüsü yüklenemedi.');
    } finally {
      if (mounted) setState(() => taraniyor = false);
    }
  }

  void baslat(Referans referans, {required bool sensor}) {
    final metre = double.tryParse(adimAlani.text.trim().replaceAll(',', '.'));
    if (metre == null || !metre.isFinite || metre < 0.2 || metre > 1.5) {
      setState(() => durum = 'Adım uzunluğunu 0,20 ile 1,50 m arasında girin.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      iz
        ..clear()
        ..add(referans.nokta);
      adim = 0;
      islenemeyenAdim = 0;
      uzunluk = metre;
      secilen = referans;
      harita.value = Matrix4.identity();
      sonYon.value = referans.baslangicYonu;
      yonGecerli = true;
      canli = sensor;
      ornek = !sensor;
      durum = sensor
          ? 'QR levhasındaki yöne bakın. Telefonu dik veya öne eğik ve sabit tutun.'
          : 'Örnek yürüyüş açık.';
    });
    if (!sensor) return;

    hazirlik = Timer(const Duration(seconds: 12), () {
      durdur('Yön okunamadı. Telefonu yana yatırmadan sabit tutup tekrar deneyin.');
    });
    var adimSayaciHazir = false;
    akis = kanal.receiveBroadcastStream().listen((olay) {
      if (!canli) return;
      if (olay['kalibre'] == true) {
        hazirlik?.cancel();
        setState(() => durum = 'Yön kalibre edildi. İzin istenirse verin ve ilk adımlarınızı atın.');
        return;
      }
      final donus = olay['donus'] as num?;
      final planYonu = donus == null
          ? null
          : referans.baslangicYonu + donus.toDouble();
      if (olay['yon'] == true) {
        if (planYonu != null) sonYon.value = planYonu;
        final gecerli = planYonu != null;
        if (gecerli != yonGecerli) setState(() => yonGecerli = gecerli);
        return;
      }
      final toplam = olay['adim'] as int;
      if (!adimSayaciHazir) {
        adimSayaciHazir = true;
        setState(() => durum = 'Sensör takibi açık. Telefonu önünüzde, yürüyüş yönünüzle hizalı tutun.');
      }
      ilerle(referans, toplam, planYonu);
    }, onError: (Object hata) {
      if (!canli) return;
      durdur(hata is PlatformException
          ? hata.message ?? 'Hareket sensörüne erişilemedi.'
          : 'Hareket sensörüne erişilemedi.');
    }, onDone: () {
      if (canli) durdur('Sensör takibi sonlandı.');
    });
  }

  void ilerle(Referans referans, int toplam, double? planYonu) {
    final fark = toplam - adim;
    if (fark <= 0) return;
    setState(() {
      adim = toplam;
      if (planYonu == null) {
        islenemeyenAdim += fark;
        return;
      }
      if (ornek) sonYon.value = planYonu;
      iz.add(adimIlerle(iz.last, fark, uzunluk, referans.olcek, planYonu));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Konum takibi')),
      body: FutureBuilder(
        future: veri,
        builder: (context, sonuc) {
          if (sonuc.hasError) {
            return const Center(child: Text('Kat planı verisi yüklenemedi.'));
          }
          final referanslar = sonuc.data;
          if (referanslar == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final referans = secilen ?? referanslar.first;
          final mesafe = (adim - islenemeyenAdim) * uzunluk;
          final metre = mesafe.toStringAsFixed(1).replaceAll('.', ',');
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text('Mühendislik Ek Binası',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(secilen?.ad ?? (ios ? 'Konum bekleniyor' : referans.ad)),
                if (!ios && !takipAcik)
                  DropdownButton<Referans>(
                    isExpanded: true,
                    value: referans,
                    items: [
                      for (final r in referanslar)
                        DropdownMenuItem(value: r, child: Text(r.ad)),
                    ],
                    onChanged: (r) => setState(() {
                      secilen = r;
                      iz.clear();
                      adim = 0;
                      islenemeyenAdim = 0;
                      harita.value = Matrix4.identity();
                    }),
                  ),
                const SizedBox(height: 8),
                if (secilen != null || !ios)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: referans.boyut.aspectRatio,
                      child: InteractiveViewer(
                        transformationController: harita,
                        maxScale: 12,
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset('varliklar/${referans.kat}.png', fit: BoxFit.fill),
                          CustomPaint(
                            painter: KonumIsareti(
                              referans, List.of(iz), sonYon,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Text('$adim adım · $metre m tahmini'),
                if (canli && !yonGecerli)
                  const Text('Yön okunamıyor. Telefonu yana yatırmadan önünüzde tutun.'),
                if (islenemeyenAdim > 0)
                  Text('$islenemeyenAdim adımda yön okunamadı.'),
                if (iz.isNotEmpty && !(Offset.zero & referans.boyut).contains(iz.last))
                  const Text('Tahmini konum plan dışına çıktı. Konumu QR ile yeniden sabitleyin.'),
                const SizedBox(height: 8),
                Text(durum, semanticsLabel: durum),
                const SizedBox(height: 16),
                if (!takipAcik) ...[
                  TextField(
                    controller: adimAlani,
                    enabled: !olcumSuruyor && !olcumBekleniyor,
                    decoration: const InputDecoration(labelText: 'Adım uzunluğu (m)'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 12),
                  if (ios) ...[
                    FilledButton.icon(
                      onPressed: taraniyor || olcumSuruyor || olcumBekleniyor
                          ? null
                          : () => qrOku(referanslar),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('QR okut ve takibi başlat'),
                    ),
                    TextField(
                      controller: mesafeAlani,
                      enabled: !olcumSuruyor && !olcumBekleniyor && !taraniyor,
                      decoration: const InputDecoration(labelText: 'Kalibrasyon mesafesi (m)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    OutlinedButton(
                      onPressed: olcumBekleniyor || taraniyor
                          ? null
                          : () => adimKalibrasyonu(olcumSuruyor ? 'bitir' : 'baslat'),
                      child: Text(olcumSuruyor ? 'Ölçümü bitir' : 'Adım kalibrasyonunu başlat'),
                    ),
                    if (olcumSuruyor)
                      TextButton(
                        onPressed: olcumBekleniyor ? null : () => adimKalibrasyonu('iptal'),
                        child: const Text('Ölçümü iptal et'),
                      ),
                  ],
                  if (!ios)
                    OutlinedButton(
                      onPressed: () => baslat(referans, sensor: false),
                      child: const Text('Örnek yürüyüş başlat'),
                    ),
                ] else ...[
                  if (ornek)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final secenek in yonler.entries)
                          OutlinedButton(
                            onPressed: () => ilerle(referans, adim + 1, secenek.key.toDouble()),
                            child: Text(secenek.value),
                          ),
                      ],
                    ),
                  if (canli)
                    OutlinedButton.icon(
                      onPressed: taraniyor ? null : () => qrOku(referanslar),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('QR ile konumu düzelt'),
                    ),
                  FilledButton.tonal(
                    onPressed: () => durdur('Takip durdu.'),
                    child: const Text('Takibi durdur'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class KonumIsareti extends CustomPainter {
  KonumIsareti(this.referans, this.iz, this.yon) : super(repaint: yon);

  final Referans referans;
  final List<Offset> iz;
  final ValueListenable<double?> yon;

  @override
  void paint(Canvas canvas, Size size) {
    Offset izd(Offset u) => Offset(
      u.dx * size.width / referans.boyut.width,
      u.dy * size.height / referans.boyut.height,
    );
    if (iz.length > 1) {
      final baslangic = izd(iz.first);
      final cizgi = Path()..moveTo(baslangic.dx, baslangic.dy);
      for (final nokta in iz.skip(1)) {
        final ekran = izd(nokta);
        cizgi.lineTo(ekran.dx, ekran.dy);
      }
      canvas.drawPath(cizgi, Paint()
        ..color = const Color(0xff096b60)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }
    final nokta = izd(iz.isEmpty ? referans.nokta : iz.last);
    final boya = Paint()..color = const Color(0xff096b60);
    canvas.save();
    canvas.translate(nokta.dx, nokta.dy);
    final aci = iz.isEmpty ? referans.baslangicYonu : yon.value;
    canvas.rotate((aci ?? referans.baslangicYonu) * math.pi / 180);
    canvas.drawCircle(Offset.zero, 8, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, 6, boya);
    canvas.drawPath(Path()..moveTo(0, -12)..lineTo(-4, -4)..lineTo(4, -4)..close(), boya);
    canvas.restore();
  }

  @override
  bool shouldRepaint(KonumIsareti eski) =>
      eski.referans != referans || eski.iz != iz || eski.yon != yon;
}
