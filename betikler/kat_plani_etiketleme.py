"""Yerel kat planı etiketleyici ve navigasyon pilotu."""
import argparse
import base64
import hashlib
import io
import json
import math
from pathlib import Path
import sys
from flask import Flask, abort, jsonify, request, send_file
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from sunucu.uygulama.kat_planlari.goruntu_isleme import etiketleri_dogrula, etiketleri_referansa_cevir
from sunucu.uygulama.algoritmalar.pdr import advance
from sunucu.uygulama.algoritmalar.pilot_rota import pilot_rota
from sunucu.uygulama.kat_planlari.pilot_odalar import etiketli_odalari_ekle
from betikler.kisi_etiketlerini_ayir import json_yaz, kisileri_ayir, yerel_kisileri_guncelle

EK_BINA_KATLARI = {'zemin_kat': 'Zemin', 'kat_1': '1', 'kat_2': '2', 'kat_3': '3'}
PILOT_VERILERI = ROOT / 'veriler/pilot'


def pilot_modeli():
    model = json.loads((PILOT_VERILERI / 'ek_bina.json').read_text(encoding='utf-8'))
    for floor in model['floors']:
        path = etiket_dosyasi(floor['id'])
        if path.is_file():
            etiketli_odalari_ekle(model, floor, json.loads(path.read_text(encoding='utf-8')))
    return model


def etiket_dosyasi(kat):
    return PILOT_VERILERI / f'etiketler_{kat}.json'


def plan_gorseli(kat):
    if kat not in EK_BINA_KATLARI:
        abort(404)
    path = ROOT / 'veriler/kaynak_kat_planlari' / f'{kat}.png'
    if not path.is_file():
        abort(404)
    return path


def sonlu_sayi(value):
    return type(value) in (int, float) and abs(value) <= 1e9 and math.isfinite(value)


def create_app(model_file=None):
    def aktif_model():
        if model_file is not None:
            return json.loads(model_file.read_text(encoding='utf-8'))
        return pilot_modeli()

    app=Flask(__name__)
    app.config['MAX_CONTENT_LENGTH']=40*1024*1024
    @app.get('/')
    def index():
        return send_file(ROOT/'sunucu/uygulama/kat_planlari/etiketleme_arayuzu.html')
    @app.get('/navigasyon')
    def navigasyon():
        return send_file(ROOT / 'sunucu/uygulama/kat_planlari/navigasyon_arayuzu.html')
    @app.get('/api/pilot/model')
    def model():
        return jsonify(aktif_model())
    @app.post('/api/pilot/rooms/<kat>')
    def pilot_odalari(kat):
        if model_file is not None:
            return jsonify(error='Alternatif model salt okunur.'), 409
        path = plan_gorseli(kat)
        try:
            document = request.get_json(silent=True)
            reference = etiketleri_referansa_cevir(document)
            if (reference['building'] != 'Mühendislik Ek Binası'
                    or reference['floor'] != EK_BINA_KATLARI[kat]
                    or reference['image_sha256'] != hashlib.sha256(path.read_bytes()).hexdigest()):
                raise ValueError('Etiketler seçilen ek bina kat planıyla eşleşmiyor.')
            if any(not isinstance(region.get(field, ''), str)
                   for region in reference['regions'] for field in ('name', 'number')):
                raise ValueError('Oda adı ve numarası metin olmalı.')
            kisiler = kisileri_ayir(reference, kat)
            yerel_kisileri_guncelle(PILOT_VERILERI.parent / 'yerel' / f'kisiler_{kat}.json', kisiler)
            json_yaz(etiket_dosyasi(kat), reference)
        except (ValueError, TypeError) as exc:
            return jsonify(error=str(exc)), 400
        updated = pilot_modeli()
        prefix = f'etiket:{kat}:'
        return jsonify(
            routable=sum(item['id'].startswith(prefix) for item in updated['targets']),
            located=sum(item['id'].startswith(prefix) for item in updated['rooms']),
        )
    @app.get('/api/pilot/image/<kat>')
    def pilot_gorseli(kat):
        return send_file(plan_gorseli(kat), mimetype='image/png')
    @app.post('/api/pilot/route')
    def rota():
        data = request.get_json(silent=True)
        if (
            not isinstance(data, dict)
            or not isinstance(data.get('anchor_id'), str)
            or not isinstance(data.get('target_id'), str)
            or not isinstance(data.get('elevator_only', False), bool)
        ):
            return jsonify(error='Başlangıç, hedef veya ulaşım tercihi geçersiz.'), 400
        try:
            result = pilot_rota(
                aktif_model(), data['anchor_id'], data['target_id'],
                elevator_only=data.get('elevator_only', False),
            )
        except ValueError as exc:
            return jsonify(error=str(exc)), 400
        return jsonify(result)
    @app.post('/api/pilot/step')
    def adim():
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return jsonify(error='Adım bilgisi gerekli.'), 400
        model = aktif_model()
        kat = next((floor for floor in model['floors']
                    if floor['id'] == data.get('floor_id')), None)
        xy, mesafe, yon = data.get('xy'), data.get('step_m'), data.get('heading_deg')
        if (
            kat is None or not isinstance(xy, list) or len(xy) != 2
            or not all(sonlu_sayi(v) for v in (*xy, mesafe, yon))
            or not 0 < mesafe <= 2 or not 0 <= yon < 360
        ):
            return jsonify(error='Kat, konum, adım uzunluğu veya yön geçersiz.'), 400
        olcek = kat.get('pixels_per_metre')
        if not sonlu_sayi(olcek) or olcek <= 0:
            return jsonify(error='Bu kat için navigasyon ölçeği henüz tanımlı değil.'), 400
        yeni = advance(xy, mesafe, yon, olcek, model.get('north_offset_deg', 0))
        if any(not (0 <= x < kat['width'] and 0 <= y < kat['height']) for x, y in (xy, yeni)):
            return jsonify(error='Konum planın sınırları dışında.'), 400
        return jsonify(xy=yeni, heading_deg=yon)
    @app.get('/api/ek-bina/<kat>')
    def ek_bina(kat):
        path = plan_gorseli(kat)
        with Image.open(path) as image:
            width, height = image.size
        encoded = base64.b64encode(path.read_bytes()).decode('ascii')
        saved_path = etiket_dosyasi(kat)
        saved = json.loads(saved_path.read_text(encoding='utf-8')) if saved_path.is_file() else {}
        return jsonify(
            schema_version=1,
            building='Mühendislik Ek Binası',
            floor=EK_BINA_KATLARI[kat],
            image=dict(name=path.name, width=width, height=height,
                       data_url='data:image/png;base64,' + encoded),
            regions=saved.get('regions', []),
            doors=saved.get('doors', []) + saved.get('unpaired_doors', []),
            corridor_lines=saved.get('corridor_lines', []),
            anchors=saved.get('anchors', []),
        )
    @app.post('/api/validate')
    def validate():
        try:
            document=request.get_json()
            reference = etiketleri_referansa_cevir(document)
            kisileri_ayir(reference, 'onizleme')
            return jsonify(ok=True,reference=reference)
        except (ValueError,TypeError) as exc:
            return jsonify(error=str(exc)),400
    @app.get('/api/sample')
    def sample():
        # İsteğe bağlı test verisi; ana araç bu örneği kullanmadan çalışır.
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        raw=(folder/'kirpilmis_kat_plani.png').read_bytes()
        model=json.loads((folder/'oda_kapi_koridor_modeli.json').read_text())
        prior=json.loads((folder/'iyilestirilmis_navigasyon_grafi.json').read_text())
        with Image.open(io.BytesIO(raw)) as im:width,height=im.size
        document=dict(schema_version=1,building='FEF A Blok',floor='Zemin',
                      image=dict(name='kirpilmis_kat_plani.png',width=width,height=height,data_url='data:image/png;base64,'+base64.b64encode(raw).decode()),
                      regions=model['regions'],doors=model['doors'],corridor_lines=[])
        for collection in ['regions','doors']:
            for item in document[collection]:
                item.update(provenance='manual_reference',verification_status='pending_review')
        for i,door in enumerate(prior['door_candidates']):
            document['doors'].append(dict(id='OTOMATIK_'+str(i+1),xy=door['xy'],regions=[],provenance='automatic',verification_status='pending_review',name='Algilanan bosluk adayi'))
        etiketleri_dogrula(document)
        return jsonify(document)
    @app.after_request
    def local_headers(response):
        response.headers['X-Content-Type-Options']='nosniff'
        response.headers['Cache-Control']='no-store'
        return response
    return app


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port',type=int,default=8765)
    parser.add_argument('--veri', type=Path, help='Salt okunur pilot model JSON dosyası')
    args=parser.parse_args()
    print(f'Etiketleme arayuzu: http://127.0.0.1:{args.port}',flush=True)
    create_app(args.veri).run(host='127.0.0.1',port=args.port,debug=False)
