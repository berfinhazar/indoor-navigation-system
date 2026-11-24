import 'dart:math' as math;

import 'graf.dart';

/// Sol üst başlangıçlı plan koordinatları, saat yönünde derece.
Nokta adimIlerle(Nokta konum, double pikselMesafe, double planYonu) {
  final aci = planYonu * math.pi / 180;
  return (
    x: konum.x + math.sin(aci) * pikselMesafe,
    y: konum.y - math.cos(aci) * pikselMesafe,
  );
}

double noktaMesafesi(Nokta a, Nokta b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}
