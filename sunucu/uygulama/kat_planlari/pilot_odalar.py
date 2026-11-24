"""Kat etiketlerini navigasyon oda kayıtlarına ve kapı bağlantılarına dönüştürür."""

from math import ceil, dist

from PIL import Image, ImageDraw


def oda_anahtari(value):
    return ''.join(c for c in value.casefold() if c.isalnum())


def _izdusum(point, start, end):
    dx, dy = end[0] - start[0], end[1] - start[1]
    length_squared = dx * dx + dy * dy
    if not length_squared:
        return start
    ratio = ((point[0] - start[0]) * dx + (point[1] - start[1]) * dy) / length_squared
    ratio = min(1, max(0, ratio))
    return [start[0] + ratio * dx, start[1] + ratio * dy]


def _koridor_icinde(mask, start, end):
    steps = max(1, ceil(dist(start, end)))
    return all(mask.getpixel(tuple(round(a + (b - a) * i / steps)
                                    for a, b in zip(start, end)))
               for i in range(steps + 1))


def etiketli_odalari_ekle(model, floor, reference):
    floor_id = floor['id']
    scale = floor['pixels_per_metre']
    nodes = {n['id']: n['xy'] for n in model['nodes'] if n['floor_id'] == floor_id}
    edges = [
        edge for edge in model['edges']
        if scale is not None and edge['kind'] == 'corridor'
        and edge['source'] in nodes and edge['target'] in nodes
        and (edge['status'] == 'verified_walkable'
             or model.get('demo_mode') is True and edge['status'] == 'pilot_candidate')
    ]
    regions = {region['id']: region for region in reference['regions']}
    masks = {}
    for region in regions.values():
        if region['type'] == 'corridor_candidate' and region['verification_status'] == 'verified':
            mask = Image.new('1', (floor['width'], floor['height']))
            ImageDraw.Draw(mask).polygon([tuple(p) for p in region['polygon']], fill=1)
            masks[region['id']] = mask
    for region in regions.values():
        if region['type'] != 'room_candidate':
            continue
        number = region.get('number') or ''
        name = region.get('name') or ''
        if not (number or name):
            continue
        room_id = f"etiket:{floor_id}:{region['id']}"
        label = ' · '.join(filter(None, (number, name, floor['name'])))
        room = dict(id=room_id, name=label, room_number=number, floor_id=floor_id, aliases=[])
        key = oda_anahtari(number)
        if key:
            existing_target = next((t for t in model['targets']
                                    if oda_anahtari(t.get('room_number', '')) == key
                                    and t.get('node_id') in nodes), None)
            if existing_target:
                if name:
                    existing_target['name'] = label
                continue
            model['rooms'] = [
                r for r in model['rooms']
                if r['floor_id'] != floor_id or oda_anahtari(r['room_number']) != key
            ]
        candidates = []
        for door in reference['doors']:
            if region['id'] not in door['regions'] or door['verification_status'] != 'verified':
                continue
            mask = next((masks[item] for item in door['regions'] if item in masks), None)
            if mask is None or region['verification_status'] != 'verified':
                continue
            for edge in edges:
                projection = _izdusum(door['xy'], nodes[edge['source']], nodes[edge['target']])
                if _koridor_icinde(mask, door['xy'], projection):
                    candidates.append((dist(door['xy'], projection), door['xy'], projection, edge))
        if not candidates:
            polygon = region['polygon']
            model['rooms'].append(dict(room, routable=False, xy=[round(sum(p[i] for p in polygon) / len(polygon))
                                                for i in range(2)]))
            continue

        approach_length, door_xy, projection, edge = min(candidates, key=lambda item: item[0])
        projection_id = room_id + ':koridor'
        door_id = room_id + ':kapi'
        model['nodes'].extend([
            dict(id=projection_id, floor_id=floor_id, xy=projection, kind='junction'),
            dict(id=door_id, floor_id=floor_id, xy=door_xy, kind='door'),
        ])
        for endpoint in (edge['source'], edge['target']):
            model['edges'].append(dict(source=endpoint, target=projection_id, kind='corridor',
                                       status=edge['status'], weight=dist(nodes[endpoint], projection) / scale))
        model['edges'].append(dict(source=projection_id, target=door_id, kind='corridor',
                                   status=edge['status'], weight=approach_length / scale))
        model['targets'].append(dict(room, node_id=door_id, routable=True))
