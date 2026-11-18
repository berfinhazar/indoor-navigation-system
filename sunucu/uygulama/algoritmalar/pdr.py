"""Adım verisinden kat planı üzerinde konum tahmini."""

import math


def advance(xy, step_m, heading_deg, pixels_per_metre, north_deg=0):
    """Bir adımı sol üst başlangıçlı bir rastera izdüşürür.

    heading_deg, referans kuzeyden saat yönünde yürüyüş açısıdır.
    north_deg, rasterın yukarı yönünden saat yönünde aynı referansın
    açısıdır. Mutlak pusula kuzeyi yerine ortak bir yerel yön kullanılabilir.
    QR ile konum düzeltmesi için sonraki çağrıya o referansın xy değeri verilir.
    """
    x, y = xy
    if not all(math.isfinite(value) for value in
               (x, y, step_m, heading_deg, pixels_per_metre, north_deg)):
        raise ValueError('Koordinat, adım, yön ve ölçek sonlu olmalı')
    if step_m < 0 or pixels_per_metre <= 0:
        raise ValueError('Adım uzunluğu negatif olamaz ve ölçek pozitif olmalı')

    angle = math.radians((heading_deg % 360 + north_deg % 360) % 360)
    length_px = step_m * pixels_per_metre
    result = x + length_px * math.sin(angle), y - length_px * math.cos(angle)
    if not all(math.isfinite(coordinate) for coordinate in result):
        raise ValueError('Hesaplanan koordinat sonlu olmalı')
    return result
