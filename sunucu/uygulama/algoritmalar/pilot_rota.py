"""QR referansı ile hedef kapı arasında katlara ayrılmış pilot rota."""

from math import atan2, degrees, isfinite

from .en_kisa_yol import dijkstra


KAPI_BAGLANTISI_HATASI = 'Oda için koridora bağlı bir kapı bağlantısı bulunamadı.'


def _donus(baslangic, kose, bitis):
    giris_x, giris_y = kose[0] - baslangic[0], kose[1] - baslangic[1]
    cikis_x, cikis_y = bitis[0] - kose[0], bitis[1] - kose[1]
    # Rasterin y ekseni aşağı yönlüdür. Pozitif açı sağa dönüş verir.
    capraz = giris_x * cikis_y - giris_y * cikis_x
    nokta = giris_x * cikis_x + giris_y * cikis_y
    aci = degrees(atan2(capraz, nokta))
    if abs(aci) >= 150:
        return 'Geri dönün.'
    if aci >= 30:
        return 'Sağa dönün.'
    if aci <= -30:
        return 'Sola dönün.'
    return None


def pilot_rota(model, anchor_id, target_id, elevator_only=False):
    """Metre ağırlığı ve ölçeksiz katlarda piksel uzunluğuyla rota bul."""
    anchors = {anchor['id']: anchor for anchor in model['anchors']}
    targets = {target['id']: target for target in model['targets']}
    if anchor_id not in anchors:
        raise ValueError('Başlangıç referansı bulunamadı.')
    if target_id not in targets:
        if any(room['id'] == target_id for room in model.get('rooms', [])):
            raise ValueError(KAPI_BAGLANTISI_HATASI)
        raise ValueError('Hedef bulunamadı.')

    anchor, target = anchors[anchor_id], targets[target_id]
    nodes = {node['id']: node for node in model['nodes']}
    floors = {floor['id']: floor for floor in model['floors']}
    statuses = ('verified_walkable',)
    if model.get('demo_mode') is True:
        statuses += ('pilot_candidate',)

    edges = []
    edge_by_nodes = {}
    for edge in model['edges']:
        if edge.get('status') not in statuses:
            continue
        kind = edge['kind']
        if elevator_only and kind == 'stairs':
            continue
        source, destination = edge['source'], edge['target']
        if source not in nodes or destination not in nodes:
            raise ValueError('Rota kenarı bilinmeyen bir noktaya bağlı.')
        same_floor = nodes[source]['floor_id'] == nodes[destination]['floor_id']
        valid_kind = kind == 'corridor' if same_floor else kind in ('stairs', 'elevator')
        if not valid_kind:
            raise ValueError('Rota kenarı türü kat bağlantısıyla uyuşmuyor.')
        agirlik = edge.get('weight')
        piksel = edge.get('length_px')
        olcek = floors[nodes[source]['floor_id']].get('pixels_per_metre') if same_floor else None
        if olcek is not None and (type(olcek) not in (int, float) or not isfinite(olcek) or olcek <= 0):
            raise ValueError('Kat ölçeği sonlu ve pozitif olmalı.')
        metre_biliniyor = agirlik is not None or (piksel is not None and olcek is not None)
        if model.get('schema_version', 1) >= 3 and same_floor and olcek is None:
            metre_biliniyor = False
        if agirlik is None and same_floor and isinstance(piksel, (int, float)):
            # 20 px/m yalnız rota sıralamasında kullanılan referans ölçektir.
            agirlik = piksel / (olcek if olcek is not None else 20)
        if not isinstance(agirlik, (int, float)) or not isfinite(agirlik) or agirlik < 0:
            raise ValueError('Weights must be finite and nonnegative')
        edge = dict(edge, weight=agirlik, metre_biliniyor=metre_biliniyor)
        edges.append(edge)
        key = frozenset((source, destination))
        selected = edge_by_nodes.get(key)
        if selected is None or edge['weight'] < selected['weight']:
            edge_by_nodes[key] = edge

    hedef_dugumleri = target.get('node_ids') or [target.get('node_id')]
    if model.get('schema_version', 1) >= 2 and 'room_number' in target:
        koridora_bagli = set()
        for edge in edges:
            if edge['kind'] != 'corridor':
                continue
            for kapi, komsu in ((edge['source'], edge['target']), (edge['target'], edge['source'])):
                if nodes[kapi].get('kind') == 'door' and nodes[komsu].get('kind') in (
                    'corridor', 'junction', 'anchor',
                ):
                    koridora_bagli.add(kapi)
        hedef_dugumleri = [id for id in hedef_dugumleri if id in koridora_bagli]
        if target.get('routable') is not True or not hedef_dugumleri:
            raise ValueError(KAPI_BAGLANTISI_HATASI)

    adaylar = []
    for hedef in hedef_dugumleri:
        try:
            path, distance = dijkstra({'nodes': model['nodes'], 'edges': edges},
                                      anchor['node_id'], hedef, allowed_statuses=statuses)
        except ValueError as exc:
            if str(exc) != 'No reviewed route between endpoints':
                raise
            continue
        adaylar.append((distance, hedef, path))
    if not adaylar:
        raise ValueError('Seçilen başlangıç ile hedef arasında kullanılabilir rota bulunamadı.')
    distance, _, path = min(adaylar)
    kullanilan = [edge_by_nodes[frozenset((a, b))] for a, b in zip(path, path[1:])]
    metre_biliniyor = all(e['metre_biliniyor'] for e in kullanilan)
    if not kullanilan and model.get('schema_version', 1) >= 3:
        metre_biliniyor = floors[nodes[path[0]]['floor_id']].get('pixels_per_metre') is not None

    start = nodes[path[0]]
    segment = {'floor_id': start['floor_id'], 'points': [start['xy']]}
    segments = [segment]
    instructions = [f"{anchor['name']} noktasından rotayı takip edin."] if len(path) > 1 else []
    for previous_id, node_id in zip(path, path[1:]):
        current = nodes[node_id]
        floor = current['floor_id']
        points = segment['points']
        if floor != segment['floor_id']:
            kind = edge_by_nodes[frozenset((previous_id, node_id))]['kind']
            vehicle = 'Merdiveni' if kind == 'stairs' else 'Asansörü'
            floor_name = floors[floor]['name']
            destination = (f'{floor_name}a' if floor_name.casefold().endswith('kat')
                           else f'{floor_name} kata')
            instructions.append(f'{vehicle} kullanarak {destination} geçin.')
            segment = {'floor_id': floor, 'points': [current['xy']]}
            segments.append(segment)
            continue

        if current['xy'] == points[-1]:
            continue
        if len(points) == 1:
            instructions.append('Düz ilerleyin.')
        else:
            turn = _donus(points[-2], points[-1], current['xy'])
            if turn:
                instructions.append(turn)
        points.append(current['xy'])

    instructions.append(f"{target['name']} hedefine vardınız.")
    sonuc = {'path': path, 'segments': segments, 'instructions': instructions,
             'distance_m': distance if metre_biliniyor else None}
    if not metre_biliniyor:
        sonuc['distance_px'] = sum(e.get('length_px') or 0 for e in kullanilan)
    return sonuc
