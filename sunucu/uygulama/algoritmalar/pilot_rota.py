"""QR referansı ile hedef kapı arasında katlara ayrılmış pilot rota."""

from math import atan2, degrees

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
    """Ağırlığı metre olan graf üzerinde başlangıç ve hedef arasında rota bul."""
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
    floors = {floor['id']: floor['name'] for floor in model['floors']}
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
        edges.append(edge)
        key = frozenset((source, destination))
        selected = edge_by_nodes.get(key)
        if selected is None or edge['weight'] < selected['weight']:
            edge_by_nodes[key] = edge

    if model.get('schema_version', 1) >= 2 and 'room_number' in target:
        door_id = target['node_id']
        corridor_nodes = set()
        for edge in edges:
            if edge['kind'] != 'corridor':
                continue
            if edge['source'] == door_id:
                corridor_nodes.add(edge['target'])
            if edge['target'] == door_id:
                corridor_nodes.add(edge['source'])
        if (
            target.get('routable') is not True
            or nodes.get(door_id, {}).get('kind') != 'door'
            or not any(nodes[node_id].get('kind') in ('corridor', 'junction', 'anchor')
                       for node_id in corridor_nodes)
        ):
            raise ValueError(KAPI_BAGLANTISI_HATASI)

    try:
        path, distance = dijkstra({'nodes': model['nodes'], 'edges': edges},
                                  anchor['node_id'], target['node_id'],
                                  allowed_statuses=statuses)
    except ValueError as exc:
        if str(exc) == 'No reviewed route between endpoints':
            raise ValueError('Seçilen başlangıç ile hedef arasında kullanılabilir rota bulunamadı.') from exc
        raise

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
            floor_name = floors[floor]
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
    return {'path': path, 'segments': segments, 'instructions': instructions, 'distance_m': distance}
