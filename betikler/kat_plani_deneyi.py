"""Kat planını işle, manuel karşılaştırma veya otomatik aday graf üret."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import numpy as np
from PIL import Image, ImageDraw
from sunucu.uygulama.kat_planlari.goruntu_isleme import obstacle_mask, candidate_space, build_graph, automatic_space, skeleton_graph, iyilestirilmis_graf, bolge_kapi_modeli
from sunucu.uygulama.algoritmalar.en_kisa_yol import dijkstra


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pdf', type=Path, default=ROOT/'veriler/kaynak_kat_planlari/fef_a_blok_zemin_tahliye_plani.pdf')
    parser.add_argument('--review', type=Path, default=ROOT/'veriler/kaynak_kat_planlari/fef_a_blok_zemin_manuel_inceleme.json')
    parser.add_argument('--output', type=Path, default=ROOT/'veriler/islenmis/fef_a_blok_zemin')
    parser.add_argument('--raster', type=Path, help='Önceden rasterleştirilmiş ilk sayfa görseli')
    parser.add_argument('--start', default='start')
    parser.add_argument('--goal', default='goal')
    parser.add_argument('--automatic', action='store_true', help='Otomatik iskelet grafı üret; manuel çıktıları koru')
    parser.add_argument('--improved', action='store_true', help='Mevcut plan rasterinden denetimli aday ağ üret; eski çıktıları değiştirme')
    parser.add_argument('--regions', action='store_true', help='Manuel oda-kapi-koridor referansini mevcut grafa uygula')
    args = parser.parse_args()
    if args.regions and (args.improved or args.automatic):
        parser.error('--regions diger graf modlariyla birlestirilemez')
    if args.improved and args.automatic:
        parser.error('--improved ve --automatic birlikte kullanilamaz')
    config = json.loads(args.review.read_text())
    if args.regions:
        run_regions(args, config)
        return
    if args.improved:
        run_improved(args, config)
        return
    if config['page'] != 1:
        raise ValueError('sips backend supports first page only; supply a first-page review')
    args.output.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256(args.pdf.read_bytes()).hexdigest()
    full = args.output/'pdf_ilk_sayfa.png'
    if args.raster:
        Image.open(args.raster).convert('RGB').save(full)
    else:
        subprocess.run(['sips', '-s', 'format', 'png', str(args.pdf), '--out', str(full)], check=True, capture_output=True)
    page = Image.open(full).convert('RGB')
    if list(page.size) != config['raster_size']:
        raise ValueError('Raster size differs from reviewed coordinates; update review first')
    left, top, right, bottom = config['crop']
    if not (0 <= left < right <= page.width and 0 <= top < bottom <= page.height):
        raise ValueError('Crop outside raster')
    plan = page.crop(config['crop'])
    plan.save(args.output/'kirpilmis_kat_plani.png')
    if args.automatic:
        run_automatic(plan, args.output, dict(sha256=digest, crop=config['crop'], page=1, scale_meters_per_pixel=None))
        if hashlib.sha256(args.pdf.read_bytes()).hexdigest() != digest:
            raise RuntimeError('Source PDF changed')
        return
    obstacles = obstacle_mask(plan)
    candidates = candidate_space(plan, obstacles, config['corridor_polygons'])
    Image.fromarray((obstacles*255).astype('uint8')).save(args.output/'koyu_engel_maskesi.png')
    Image.fromarray((candidates*255).astype('uint8')).save(args.output/'manuel_bolgelerde_gecis_adaylari.png')
    graph = build_graph(config, candidates)
    graph['source'] = dict(pdf=str(args.pdf.relative_to(ROOT)) if args.pdf.is_relative_to(ROOT) else str(args.pdf),
                           sha256=digest, page=1, page_size=list(page.size), crop=config['crop'], scale_meters_per_pixel=None)
    path, distance = dijkstra(graph, args.start, args.goal)
    route = dict(start=args.start, goal=args.goal, path=path, distance=distance, units='crop_pixel',
                 scope='reviewed corridor subgraph only; not the entire building')
    for name, value in [('manuel_navigasyon_grafi', graph), ('manuel_rota', route)]:
        (args.output/f'{name}.json').write_text(json.dumps(value, ensure_ascii=False, indent=2)+'\n')
    by_id = {node['id']: node['xy'] for node in graph['nodes']}
    visual = plan.copy()
    draw = ImageDraw.Draw(visual)
    for edge in graph['edges']:
        draw.line([tuple(by_id[edge['source']]), tuple(by_id[edge['target']])], fill='#00bcd4', width=2)
    draw.line([tuple(by_id[node]) for node in path], fill='#cc00cc', width=5)
    for node, color, label in [(args.start, '#0066ff', 'BASLANGIC'), (args.goal, '#ff6600', 'HEDEF')]:
        x, y = by_id[node]
        draw.ellipse((x-7,y-7,x+7,y+7), fill=color, outline='white', width=2)
        draw.text((x+10,y-16), label, fill=color, stroke_width=1, stroke_fill='white')
    for point in config['uncertainties']:
        x,y = point['xy']
        draw.ellipse((x-9,y-9,x+9,y+9), outline='#b36b00', width=2)
        draw.text((x+11,y-6), point['id'], fill='#b36b00', stroke_width=1, stroke_fill='white')
    visual.save(args.output/'manuel_rota.png')
    full_visual = page.copy()
    full_visual.paste(visual, (left, top))
    full_visual.save(args.output/'manuel_rota_tam_sayfa.png')
    if hashlib.sha256(args.pdf.read_bytes()).hexdigest() != digest:
        raise RuntimeError('Source PDF changed')
    print(json.dumps(route, ensure_ascii=False))


def run_automatic(plan, output, source):
    free, obstacles, walls, uncertain, doors = automatic_space(plan)
    graph, skeleton = skeleton_graph(free, uncertain)
    graph['source'] = source
    graph['version'] = 3
    graph['boundary_method'] = 'row_extents_of_outer_vertical_lines_longest_supported_run'
    graph['boundary_verified_in_field'] = False
    graph['manual_inputs'] = ['existing PDF page selection and crop only']
    graph['door_candidates'] = doors
    graph['parameters'] = dict(dark_threshold=110, neutral_chroma=45, wall_line_length=25,
                               gap_closing_length=35, free_opening_radius=3, bend_tolerance=3,
                               boundary_min_span_fraction=0.5, boundary_min_run=25)
    # Choose endpoints solely from the largest raster-checked graph component.
    adjacency = {n['id']: set() for n in graph['nodes']}
    for edge in graph['edges']:
        if edge['status'] == 'raster_checked':
            adjacency[edge['source']].add(edge['target'])
            adjacency[edge['target']].add(edge['source'])
    remaining, components = set(adjacency), []
    while remaining:
        stack, component = [min(remaining)], set()
        while stack:
            n = stack.pop()
            if n not in component:
                component.add(n)
                stack.extend(adjacency[n]-component)
        remaining -= component
        components.append(component)
    by_id = {n['id']:n['xy'] for n in graph['nodes']}
    route = dict(path=[], units='crop_pixel', status='no_route', endpoint_selection='automatic extremes in largest raster-checked component')
    if components:
        largest = max(components, key=lambda c:(len(c),sorted(c)))
        start = min(largest, key=lambda n:(sum(by_id[n]),n))
        goal = max(largest, key=lambda n:(sum(by_id[n]),n))
        path, distance = dijkstra(graph,start,goal,allowed_statuses=('raster_checked',))
        route.update(start=start,goal=goal,path=path,distance=distance,status='experimental_raster_route')
    visual = plan.copy()
    draw = ImageDraw.Draw(visual)
    for edge in graph['edges']:
        draw.line([tuple(p) for p in edge['geometry']], fill='#e04020' if edge['status']=='uncertain' else '#008bbb', width=1)
    for n in graph['nodes']:
        x,y=n['xy']
        draw.ellipse((x-1,y-1,x+1,y+1), fill='#004080')
    for a,b in zip(route['path'], route['path'][1:]):
        edge = min((e for e in graph['edges'] if e['status']=='raster_checked' and {e['source'],e['target']}=={a,b}), key=lambda e:e['weight'])
        draw.line([tuple(p) for p in edge['geometry']], fill='#cc00cc', width=3)
    for key,color in [('start','#0066ff'),('goal','#ff6600')]:
        if key in route:
            x,y=by_id[route[key]]
            draw.ellipse((x-5,y-5,x+5,y+5), fill=color, outline='white')
    for door in doors:
        x,y=door['xy']
        draw.rectangle((x-5,y-5,x+5,y+5), outline='#b36b00',width=2)
    visual.save(output/'otomatik_graf_ve_rota.png')
    # Diagnostic: grey free-space, black obstacles, white exterior,
    # blue structural lines, orange unverified gaps, magenta skeleton.
    diagnostic = np.full((*free.shape,3),255,dtype=np.uint8)
    diagnostic[free] = [210,220,210]
    diagnostic[obstacles] = [30,30,30]
    diagnostic[walls] = [0,80,180]
    diagnostic[uncertain & ~obstacles] = [255,170,0]
    diagnostic[skeleton] = [200,0,200]
    Image.fromarray(diagnostic).save(output/'otomatik_algilama_katmanlari.png')
    Image.fromarray((free*255).astype('uint8')).save(output/'otomatik_yurunebilir_alan_adaylari.png')
    graph['statistics'] = dict(nodes=len(graph['nodes']),edges=len(graph['edges']),
                               uncertain_edges=sum(e['status']=='uncertain' for e in graph['edges']),
                               raster_checked_components=len(components),door_candidates=len(doors),
                               skeleton_pixels=int(skeleton.sum()))
    manual_path = output/'manuel_navigasyon_grafi.json'
    if manual_path.exists():
        manual=json.loads(manual_path.read_text())
        graph['comparison'] = dict(manual_nodes=len(manual['nodes']),manual_edges=len(manual['edges']),
                                   manual_graph_sha256=hashlib.sha256(manual_path.read_bytes()).hexdigest(),
                                   note='Different coverage and endpoints; route lengths are not accuracy scores')
    for name,value in [('otomatik_navigasyon_grafi',graph),('otomatik_rota',route)]:
        (output/f'{name}.json').write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(dict(statistics=graph['statistics'],route=route),ensure_ascii=False))


def run_improved(args, config):
    # Salt mevcut kırpılmış raster okunur; önceki sayfa/graf dosyaları yazılmaz.
    plan_path=args.output/'kirpilmis_kat_plani.png'
    plan=Image.open(plan_path).convert('RGB')
    crop=config['crop']
    if plan.size != (crop[2]-crop[0],crop[3]-crop[1]):
        raise ValueError('Manuel inceleme koordinatlari raster ile uyusmuyor')
    old=json.loads((args.output/'otomatik_navigasyon_grafi.json').read_text())
    if old['source']['crop']!=crop or (args.pdf.is_file()
            and hashlib.sha256(args.pdf.read_bytes()).hexdigest()!=old['source']['sha256']):
        raise ValueError('Kaynak PDF veya kirpma onceki grafla uyusmuyor')
    graph,layers=iyilestirilmis_graf(plan,config)
    graph['source']=dict(old['source'], raster_sha256=hashlib.sha256(plan_path.read_bytes()).hexdigest())
    # Bu mod yalnızca açıkça onaylı kenarlarla rota denemesi yapar.
    verified=[e for e in graph['edges'] if e['status']=='verified_walkable']
    route=dict(path=[],status='awaiting_manual_verification',allowed_statuses=['verified_walkable'],
               reason='No confirmed walkable connections; pixel clearance is not physical-width validation')
    if verified:
        start,goal=verified[0]['source'],verified[0]['target']
        path,distance=dijkstra(graph,start,goal,allowed_statuses=('verified_walkable',))
        route.update(path=path,start=start,goal=goal,distance=distance,units='crop_pixel',status='plan_verified_route')
    visual=plan.copy()
    overlay=np.array(visual)
    for mask,color in [(layers['stairs'],[100,70,200]),(layers['pending'],[245,160,20])]:
        overlay[mask]=(overlay[mask]*0.65+np.array(color)*0.35).astype('uint8')
    visual=Image.fromarray(overlay)
    draw=ImageDraw.Draw(visual)
    # Yalnızca uzun yapısal çizgi / büyük koyu bileşen konturları engeldir;
    # tüm renkli sembol engelleri de mesafe kontrolüne dahildir.
    from scipy import ndimage
    contour=layers['obstacles'] & ~ndimage.binary_erosion(layers['obstacles'])
    arr=np.array(visual);arr[contour]=[220,35,35];visual=Image.fromarray(arr);draw=ImageDraw.Draw(visual)
    for edge in graph['edges']:
        if not edge['display_suppressed']:
            draw.line([tuple(p) for p in edge['geometry']],fill='#008800' if edge['status']=='verified_walkable' else '#008cbb',width=2)
    for region in graph['manual_regions']:
        polygon=[tuple(p) for p in region['polygon']]
        draw.line(polygon+[polygon[0]],fill='#7040ba' if region['kind']=='stairs' else '#bb7700',width=2)
        draw.text(polygon[0],region['id'],fill='black',stroke_width=1,stroke_fill='white')
    for door in graph['door_candidates']:
        x,y=door['xy'];draw.rectangle((x-5,y-5,x+5,y+5),outline='#dd8800',width=2)
    # Lejant ana planı örtmesin: alt beyaz kenar eklenir.
    result=Image.new('RGB',(plan.width,plan.height+78),'white');result.paste(visual,(0,0));d=ImageDraw.Draw(result)
    for i,text in enumerate(['Mavi: otomatik aday ag; yesil: acikca onayli baglanti (yoksa cizilmez).',
                              'Kirmizi: engel siniri. Mor M1/M2: manuel merdiven bolgesi, rotaya kapali.',
                              'Turuncu M3/M4 ve kapi kutulari: manuel dogrulama bekliyor.',
                              'Piksel acikligi >=8; fiziksel genislik bilinmiyor. Kisa uclar veride korunur.']):
        d.text((8,plan.height+4+i*18),text,fill='black')
    result.save(args.output/'iyilestirilmis_navigasyon_grafi.png')
    for name,value in [('iyilestirilmis_navigasyon_grafi',graph),('iyilestirilmis_rota',route)]:
        (args.output/f'{name}.json').write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(dict(nodes=len(graph['nodes']),edges=len(graph['edges']),statistics=graph['statistics'],route=route),ensure_ascii=False))


def run_regions(args, config):
    graph_path=args.output/'iyilestirilmis_navigasyon_grafi.json'
    graph=json.loads(graph_path.read_text())
    plan_path=args.output/'kirpilmis_kat_plani.png'
    plan=Image.open(plan_path).convert('RGB')
    if hashlib.sha256(plan_path.read_bytes()).hexdigest()!=graph['source']['raster_sha256']:
        raise ValueError('Incelenen graf ve plan rasteri farkli')
    if config['crop']!=graph['source']['crop'] or (args.pdf.is_file()
            and hashlib.sha256(args.pdf.read_bytes()).hexdigest()!=graph['source']['sha256']):
        raise ValueError('Referans ve kaynak graf ayni plana ait olmali')
    # Yeni mod eski iyileştirilmiş grafı yeniden üretmez veya yazmaz.
    # Kapı denetimi de merdiven/belirsizlik ve piksel açıklığı kısıtlarını korur.
    _,layers=iyilestirilmis_graf(plan,config,min_clearance_px=graph['min_clearance_px'])
    model=bolge_kapi_modeli(graph,config['region_door_reference'],plan.size,walkable=layers['safe_candidate'])
    model['source']=dict(graph['source'],base_graph_sha256=hashlib.sha256(graph_path.read_bytes()).hexdigest())
    visual=plan.copy();array=np.array(visual)
    palette={'024':'#c84090','025':'#9944bb','026':'#d07820'}
    for region in model['regions']:
        mask=Image.new('1',plan.size);ImageDraw.Draw(mask).polygon([tuple(p) for p in region['polygon']],fill=1)
        selector=np.asarray(mask,dtype=bool)
        if region['id'] in palette:
            from PIL import ImageColor
            color=np.array(ImageColor.getrgb(palette[region['id']]))
            array[selector]=(array[selector]*0.8+color*0.2).astype('uint8')
    visual=Image.fromarray(array);draw=ImageDraw.Draw(visual)
    for record in model['boundary_or_unassigned_edges']:
        draw.line([tuple(p) for p in record['edge']['geometry']],fill='#999999',width=1)
    for region in model['regions']:
        color=palette.get(region['id'],'#008cb0')
        poly=[tuple(p) for p in region['polygon']]
        draw.line(poly+[poly[0]],fill=color,width=2)
        draw.text(poly[0],region['id']+' (MANUEL)',fill=color,stroke_width=1,stroke_fill='white')
        for edge in model['region_graphs'][region['id']]['edges']:
            draw.line([tuple(p) for p in edge['geometry']],fill=color,width=2)
    for door in model['doors']:
        x,y=door['xy'];draw.ellipse((x-6,y-6,x+6,y+6),outline='#ff0000',width=2)
        draw.text((x+8,y-10),door['id'],fill='#bb0000',stroke_width=1,stroke_fill='white')
    result=Image.new('RGB',(plan.width,plan.height+88),'white');result.paste(visual,(0,0));d=ImageDraw.Draw(result)
    for i,text in enumerate(['Renkli alanlar: MANUEL yaklasik bolge zarflari; mimari sinirlar kesin degil.',
                              'Mor/pembe/turuncu: oda adaylari. Mavi: manuel koridor bolgelerindeki otomatik ag.',
                              'Gri: atanmamis veya sinir asan kenar; koridor baglantisi kabul edilmedi.',
                              'Kirmizi halka: MANUEL kapi adayi; tum kapilar dogrulama bekliyor.',
                              'Kapi dogrulanmadan oda-koridor gecisi yok. Eski graf aynen korunur.']):
        d.text((6,plan.height+3+i*17),text,fill='black')
    result.save(args.output/'oda_kapi_koridor_modeli.png')
    (args.output/'oda_kapi_koridor_modeli.json').write_text(json.dumps(model,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(dict(regions={r:dict(nodes=len(g['nodes']),edges=len(g['edges'])) for r,g in model['region_graphs'].items()},unassigned_nodes=len(model['unassigned_nodes']),unassigned_edges=len(model['boundary_or_unassigned_edges']),door_transitions=len(model['door_transitions'])),ensure_ascii=False))


if __name__ == '__main__':
    main()
