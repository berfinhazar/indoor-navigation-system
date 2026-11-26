"""Aday grafı denetle ve yerel rapor ile PNG önizlemesi oluştur."""
import argparse
import base64
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import sys
from tempfile import mkdtemp

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
YEREL = ROOT / 'veriler/yerel'

from PIL import Image
from betikler.graf_uret import _kat_id
from sunucu.uygulama.kat_planlari.graf_denetimi import denetle, markdown, onizleme
from sunucu.uygulama.kat_planlari.graf_uretimi import graf_uret, kat_gecislerini_uret


def _gorsel(etiket, kat):
    if 'image' in etiket:
        ham = base64.b64decode(etiket['image']['data_url'].split(',', 1)[1], validate=True)
    else:
        ham = (ROOT / 'veriler/kaynak_kat_planlari' / f'{kat}.png').read_bytes()
        if sha256(ham).hexdigest() != etiket['image_sha256']:
            raise ValueError(f'{kat} etiketleri kaynak PNG ile eşleşmiyor.')
    with Image.open(BytesIO(ham)) as im:
        gorsel = im.copy()
    boyut = etiket.get('image_size', list(gorsel.size))
    if list(gorsel.size) != boyut:
        raise ValueError(f'{kat} etiketleri ve PNG boyutu farklı.')
    return gorsel


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('etiketler', nargs='+', type=Path)
    parser.add_argument('--cikti', type=Path, help='veriler/yerel altında yeni dizin')
    args = parser.parse_args()
    try:
        kayitlar = {}
        for girdi in args.etiketler:
            ham = girdi.read_bytes()
            etiket = json.loads(ham)
            kat = _kat_id(etiket)
            if not kat.replace('_', '').isalnum() or kat in kayitlar:
                raise ValueError(f'Kat kimliği geçersiz veya tekrarlı: {kat}')
            if 'image' in etiket:
                from sunucu.uygulama.kat_planlari.goruntu_isleme import etiketleri_dogrula
                etiketleri_dogrula(etiket)
            kayitlar[kat] = (girdi, sha256(ham).hexdigest(), etiket, _gorsel(etiket, kat),
                             graf_uret(etiket, kat))
        grup_hatalari = kat_gecislerini_uret([k[-1] for k in kayitlar.values()])['errors']
        YEREL.mkdir(parents=True, exist_ok=True)
        if args.cikti is None:
            cikti = Path(mkdtemp(prefix='graf_denetimi_', dir=YEREL))
        else:
            cikti = args.cikti.resolve()
            if not cikti.is_relative_to(YEREL.resolve()) or cikti == YEREL.resolve():
                raise ValueError('Çıktı veriler/yerel altında yeni bir dizin olmalı.')
            cikti.mkdir()
        for kat, (girdi, ozet, etiket, gorsel, graf) in sorted(kayitlar.items()):
            rapor = denetle(etiket, graf, grup_hatalari, kaynak=girdi.name, sha256=ozet)
            (cikti / f'{kat}_rapor.md').write_text(markdown(rapor), encoding='utf-8')
            (cikti / f'{kat}_rapor.json').write_text(
                json.dumps(rapor, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            onizleme(gorsel, etiket, graf, rapor, cikti / f'{kat}_onizleme.png')
        print(cikti)
    except (OSError, ValueError, TypeError, KeyError) as hata:
        parser.exit(1, f'Denetim üretilemedi: {hata}\n')


if __name__ == '__main__':
    main()
