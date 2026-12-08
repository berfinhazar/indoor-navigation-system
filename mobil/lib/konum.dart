import 'dart:math' as math;

import 'graf.dart';

/// Sol üst başlangıçlı plan koordinatları, saat yönünde derece.
Nokta adimIlerle(
  Nokta konum,
  double pikselMesafe,
  double planYonu, {
  double? dikeyPikselMesafe,
}) {
  final aci = planYonu * math.pi / 180;
  return (
    x: konum.x + math.sin(aci) * pikselMesafe,
    y: konum.y - math.cos(aci) * (dikeyPikselMesafe ?? pikselMesafe),
  );
}

double noktaMesafesi(
  Nokta a,
  Nokta b, {
  double yatayOlcek = 1,
  double dikeyOlcek = 1,
}) {
  final dx = (a.x - b.x) / yatayOlcek;
  final dy = (a.y - b.y) / dikeyOlcek;
  return math.sqrt(dx * dx + dy * dy);
}
