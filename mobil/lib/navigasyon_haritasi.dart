import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'graf.dart';
import 'konum.dart';

class NavigasyonHaritasi extends StatefulWidget {
  const NavigasyonHaritasi({
    super.key,
    required this.kat,
    required this.rota,
    this.konum,
    this.hedef,
    this.yon,
    this.guvenMetre = 0,
    this.ilerlemeMetre = 0,
    required this.takip,
    required this.yonYukari,
    required this.takibiKapat,
  });

  final Kat kat;
  final List<Nokta> rota;
  final Nokta? konum;
  final Nokta? hedef;
  final double? yon;
  final double guvenMetre;
  final double ilerlemeMetre;
  final bool takip;
  final bool yonYukari;
  final VoidCallback takibiKapat;

  @override
  State<NavigasyonHaritasi> createState() => _NavigasyonHaritasiState();
}

class _NavigasyonHaritasiState extends State<NavigasyonHaritasi> {
  final _kamera = TransformationController();
  Size? _gorunum;
  Nokta? _odak;
  double? _aci;
  String? _katId;
  bool? _takip;

  @override
  void dispose() {
    _kamera.dispose();
    super.dispose();
  }

  void _kamerayiAyarla(Size gorunum) {
    final kat = widget.kat;
    final takip = widget.takip && widget.konum != null;
    final odak = takip ? widget.konum : widget.hedef;
    final aci = takip && widget.yonYukari
        ? -(widget.yon ?? 0) * math.pi / 180
        : 0.0;
    if (_gorunum == gorunum &&
        _odak == odak &&
        _katId == kat.id &&
        _aci == aci &&
        _takip == takip) {
      return;
    }
    final serbestBirakiliyor = _takip == true && !takip && _katId == kat.id;
    final yeniOdak = serbestBirakiliyor ? widget.konum : odak;
    _gorunum = gorunum;
    _odak = odak;
    _katId = kat.id;
    _aci = aci;
    _takip = takip;
    final sigdir = math.min(
      gorunum.width / kat.genislik,
      gorunum.height / kat.yukseklik,
    );
    final olcek = yeniOdak == null ? sigdir : math.max(sigdir * 2.6, 0.23);
    final merkez = yeniOdak ?? (x: kat.genislik / 2, y: kat.yukseklik / 2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _kamera.value = Matrix4.identity()
        ..translateByDouble(gorunum.width / 2, gorunum.height / 2, 0, 1)
        ..rotateZ(aci)
        ..scaleByDouble(olcek, olcek, olcek, 1)
        ..translateByDouble(-merkez.x, -merkez.y, 0, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final kat = widget.kat;
    return LayoutBuilder(
      builder: (context, box) {
        _kamerayiAyarla(box.biggest);
        return ColoredBox(
          color: const Color(0xffe8edf1),
          child: InteractiveViewer(
            onInteractionStart: widget.takip
                ? (_) => widget.takibiKapat()
                : null,
            transformationController: _kamera,
            alignment: Alignment.topLeft,
            constrained: false,
            boundaryMargin: const EdgeInsets.all(double.infinity),
            minScale: 0.025,
            maxScale: 4,
            panEnabled: !widget.takip,
            scaleEnabled: !widget.takip,
            child: SizedBox(
              width: kat.genislik.toDouble(),
              height: kat.yukseklik.toDouble(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('varliklar/${kat.id}.png', fit: BoxFit.fill),
                  ListenableBuilder(
                    listenable: _kamera,
                    builder: (context, _) => CustomPaint(
                      painter: _RotaBoyacisi(
                        rota: widget.rota,
                        konum: widget.konum,
                        hedef: widget.hedef,
                        yon: widget.yon,
                        guven: widget.guvenMetre * (kat.pikselMetre ?? 0),
                        dikeyGuven:
                            widget.guvenMetre * (kat.dikeyPikselMetre ?? 0),
                        ilerleme: widget.ilerlemeMetre,
                        yatayOlcek: kat.pikselMetre ?? 1,
                        dikeyOlcek: kat.dikeyPikselMetre ?? 1,
                        kameraOlcegi: _kamera.value.getMaxScaleOnAxis(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RotaBoyacisi extends CustomPainter {
  const _RotaBoyacisi({
    required this.rota,
    required this.konum,
    required this.hedef,
    required this.yon,
    required this.guven,
    required this.dikeyGuven,
    required this.yatayOlcek,
    required this.dikeyOlcek,
    required this.ilerleme,
    required this.kameraOlcegi,
  });

  final List<Nokta> rota;
  final Nokta? konum;
  final Nokta? hedef;
  final double? yon;
  final double guven;
  final double dikeyGuven;
  final double yatayOlcek;
  final double dikeyOlcek;
  final double ilerleme;
  final double kameraOlcegi;
  static const _mavi = Color(0xff1767d9);

  Offset _ofset(Nokta nokta) => Offset(nokta.x, nokta.y);

  @override
  void paint(Canvas canvas, Size size) {
    final birim = 1 / kameraOlcegi.clamp(0.025, 4.0);
    final aktif = Paint()
      ..color = _mavi
      ..strokeWidth = 6 * birim
      ..strokeCap = StrokeCap.round;
    final gecilen = Paint()
      ..color = const Color(0xffa4bfe0)
      ..strokeWidth = 5 * birim
      ..strokeCap = StrokeCap.round;
    var kalanIlerleme = ilerleme;
    for (var i = 1; i < rota.length; i++) {
      final bas = rota[i - 1];
      final son = rota[i];
      final uzunluk = noktaMesafesi(
        bas,
        son,
        yatayOlcek: yatayOlcek,
        dikeyOlcek: dikeyOlcek,
      );
      if (uzunluk == 0) continue;
      final kesim = Offset.lerp(
        _ofset(bas),
        _ofset(son),
        (kalanIlerleme / uzunluk).clamp(0.0, 1.0),
      )!;
      if (kalanIlerleme > 0) canvas.drawLine(_ofset(bas), kesim, gecilen);
      if (kalanIlerleme < uzunluk) canvas.drawLine(kesim, _ofset(son), aktif);
      kalanIlerleme -= uzunluk;
    }

    if (hedef case final hedef?) {
      canvas.drawCircle(
        _ofset(hedef),
        9 * birim,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        _ofset(hedef),
        6 * birim,
        Paint()..color = const Color(0xff087b67),
      );
    }
    if (konum case final konum?) {
      final nokta = _ofset(konum);
      canvas.drawOval(
        Rect.fromCenter(
          center: nokta,
          width: 2 * guven,
          height: 2 * dikeyGuven,
        ),
        Paint()..color = const Color(0x281767d9),
      );
      canvas.drawCircle(nokta, 11 * birim, Paint()..color = Colors.white);
      canvas.drawCircle(nokta, 8 * birim, Paint()..color = _mavi);
      if (yon case final yon?) {
        canvas.save();
        canvas.translate(nokta.dx, nokta.dy);
        canvas.rotate(yon * math.pi / 180);
        final ok = Path()
          ..moveTo(0, -25 * birim)
          ..lineTo(8 * birim, -12 * birim)
          ..lineTo(0, -15 * birim)
          ..lineTo(-8 * birim, -12 * birim)
          ..close();
        canvas.drawPath(ok, Paint()..color = _mavi);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RotaBoyacisi eski) =>
      eski.rota != rota ||
      eski.konum != konum ||
      eski.hedef != hedef ||
      eski.yon != yon ||
      eski.guven != guven ||
      eski.dikeyGuven != dikeyGuven ||
      eski.yatayOlcek != yatayOlcek ||
      eski.dikeyOlcek != dikeyOlcek ||
      eski.ilerleme != ilerleme ||
      eski.kameraOlcegi != kameraOlcegi;
}
