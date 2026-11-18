import 'dart:math' as math;
import 'dart:ui';

/// Sol üst başlangıçlı plan koordinatları, saat yönünde derece.
Offset adimIlerle(Offset konum, int adim, double uzunlukMetre,
    double pikselMetre, double planYonu) {
  final aci = planYonu * math.pi / 180;
  final mesafe = adim * uzunlukMetre * pikselMetre;
  return konum + Offset(math.sin(aci) * mesafe, -math.cos(aci) * mesafe);
}
