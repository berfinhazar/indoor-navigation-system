"""Conservative raster candidates; semantic regions require plan review."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


def obstacle_mask(image, clearance=2):
    rgb = np.asarray(image.convert('RGB')).astype(float)
    dark_neutral = (rgb.max(axis=2) < 110) & (np.ptp(rgb, axis=2) < 45)
    labels, _ = ndimage.label(dark_neutral)
    sizes = np.bincount(labels.ravel())
    # Text and pictogram outlines can remain: this is NOT wall segmentation.
    solid = dark_neutral & (sizes[labels] >= 10)
    return ndimage.binary_dilation(solid, iterations=clearance)


def candidate_space(image, obstacles, polygons):
    region = Image.new('1', image.size)
    draw = ImageDraw.Draw(region)
    for polygon in polygons:
        draw.polygon([tuple(point) for point in polygon], fill=1)
    return np.asarray(region, dtype=bool) & ~obstacles


def segment_clear(mask, start, end):
    length = max(abs(end[0]-start[0]), abs(end[1]-start[1]))
    points = np.rint(np.linspace(start, end, int(length)*2+1)).astype(int)
    x, y = points.T
    if (x < 0).any() or (y < 0).any() or (x >= mask.shape[1]).any() or (y >= mask.shape[0]).any():
        return False
    return bool(mask[y, x].all())


def build_graph(config, candidates):
    nodes = config['nodes']
    by_id = {node['id']: node for node in nodes}
    if len(by_id) != len(nodes):
        raise ValueError('Duplicate node ID')
    edges = []
    for source, target in config['connections']:
        a, b = by_id[source]['xy'], by_id[target]['xy']
        if not segment_clear(candidates, a, b):
            raise ValueError(f'Blocked reviewed segment: {source} -> {target}')
        edges.append(dict(source=source, target=target,
                          weight=float(np.linalg.norm(np.subtract(a, b))),
                          status='plan_reviewed', provenance='manual_centerline_with_raster_check'))
    return dict(nodes=nodes, edges=edges, directed=False, units='crop_pixel',
                field_verified=False, automatic_topology=False,
                coordinate_system='origin top-left of kirpilmis_kat_plani.png; x right, y down',
                uncertainties=config['uncertainties'])



def kat_siniri_maskesi(vertical, min_span_fraction=0.5):
    """Satırdaki dış düşey çizgilerden girintileri koruyan ana kat sınırı.

    En uzun kesintisiz, iki taraftan destekli satır aralığı kullanılır.
    Sınır yalnızca aday alanı kısıtlar; engel silmez, kapı açmaz.
    Eğimli, eksik çevre duvarlı veya çok bloklu planlarda doğrulama gerekir.
    """
    height, width = vertical.shape
    supported = np.zeros(height, dtype=bool)
    extents = {}
    for y in range(height):
        xs = np.flatnonzero(vertical[y])
        if len(xs) >= 2 and xs[-1] - xs[0] >= width * min_span_fraction:
            supported[y] = True
            extents[y] = (int(xs[0]), int(xs[-1]))
    labels, count = ndimage.label(supported)
    if not count:
        raise ValueError('Ana kat siniri icin iki yanda yeterli dusey cizgi yok')
    sizes = np.bincount(labels)
    sizes[0] = 0
    best = int(sizes.argmax())
    if sizes[best] < 25:
        raise ValueError('Ana kat siniri icin kesintisiz duvar destegi yetersiz')
    envelope = np.zeros_like(vertical, dtype=bool)
    for y in np.flatnonzero(labels == best):
        left, right = extents[y]
        envelope[y, left:right+1] = True
    return envelope

def automatic_space(image):
    """Görüntüden ana kat sınırı ve aday alan; manuel poligon/tohum kullanılmaz."""
    from skimage.morphology import disk
    rgb = np.asarray(image.convert('RGB')).astype(float)
    neutral = (rgb.max(axis=2) < 110) & (np.ptp(rgb, axis=2) < 45)
    horizontal = ndimage.binary_opening(neutral, structure=np.ones((1, 25)))
    vertical = ndimage.binary_opening(neutral, structure=np.ones((25, 1)))
    walls = horizontal | vertical
    if not walls.any():
        raise ValueError('No structural lines detected')
    # Dışbükey zarf girintileri dolduruyor, yatay eşik iç duvarı sınır sanıyordu.
    envelope = kat_siniri_maskesi(vertical)
    obstacles = obstacle_mask(image)
    # Coloured pictograms may occlude geometry. Keep them blocked, except green
    # evacuation annotations, which are ignored rather than used as path seeds.
    chroma = np.ptp(rgb, axis=2) > 45
    green = (rgb[:,:,1] > rgb[:,:,0]*1.15) & (rgb[:,:,1] > rgb[:,:,2]*1.1)
    obstacles |= ndimage.binary_dilation(chroma & ~green, iterations=2)
    # Gaps between aligned line fragments are ONLY uncertain door candidates.
    gaps = (ndimage.binary_closing(horizontal, structure=np.ones((1, 35))) & ~horizontal)
    gaps |= (ndimage.binary_closing(vertical, structure=np.ones((35, 1))) & ~vertical)
    gaps &= envelope
    labels, count = ndimage.label(gaps, structure=np.ones((3,3)))
    doors = []
    uncertain = np.zeros_like(gaps)
    for label in range(1, count+1):
        yy, xx = np.where(labels == label)
        width, height = int(np.ptp(xx)+1), int(np.ptp(yy)+1)
        if 6 <= max(width,height) <= 34 and min(width,height) <= 10:
            doors.append(dict(id=f'D{len(doors)+1}', xy=[int(np.median(xx)),int(np.median(yy))],
                              bbox=[int(xx.min()),int(yy.min()),int(xx.max()+1),int(yy.max()+1)],
                              status='unverified_gap', meaning='aligned wall gap; not a confirmed door'))
            uncertain[labels == label] = True
    # Closing is used only to propose gaps, NEVER to erase a wall or open a path.
    uncertain = ndimage.binary_dilation(uncertain, iterations=3)
    free = ndimage.binary_opening(envelope & ~obstacles, structure=disk(3))
    free &= ~obstacles
    return free, obstacles, walls, uncertain, doors


def skeleton_graph(free, uncertain=None):
    """Trace a pixel skeleton, retain exact geometry and insert bend nodes."""
    from skimage.morphology import skeletonize
    from skimage.measure import approximate_polygon
    skeleton = skeletonize(free)
    pixels = set(map(tuple, np.argwhere(skeleton)))
    neighbors = {}
    for y,x in sorted(pixels):
        adjacent = []
        for dy,dx in [(-1,0),(0,-1),(0,1),(1,0),(-1,-1),(-1,1),(1,-1),(1,1)]:
            q = (y+dy,x+dx)
            if q not in pixels:
                continue
            if dy and dx:
                if not (free[y+dy,x] and free[y,x+dx]):
                    continue  # no diagonal passage through wall corners
                if (y+dy,x) in pixels or (y,x+dx) in pixels:
                    continue  # avoid redundant digital triangles
            adjacent.append(q)
        neighbors[(y,x)] = sorted(adjacent)
    anchors = {p for p in pixels if len(neighbors[p]) != 2}
    # Pure cycles need an anchor too; preserve all connected components.
    remaining = set(pixels)
    while remaining:
        first = min(remaining)
        stack, component = [first], set()
        while stack:
            p = stack.pop()
            if p in component:
                continue
            component.add(p)
            stack.extend(q for q in neighbors[p] if q not in component)
        remaining -= component
        if not anchors.intersection(component):
            anchors.add(min(component))
    nodes, edges, ids = [], [], {}
    def node(p, kind):
        if p not in ids:
            ids[p] = f'a{len(nodes)}'
            nodes.append(dict(id=ids[p], xy=[int(p[1]),int(p[0])], kind=kind,
                              provenance='automatic_skeleton'))
        return ids[p]
    for p in sorted(anchors):
        node(p, 'junction' if len(neighbors[p]) > 2 else 'endpoint' if len(neighbors[p]) < 2 else 'cycle_anchor')
    visited = set()
    for start in sorted(anchors):
        for neighbor in neighbors[start]:
            key = frozenset((start,neighbor))
            if key in visited:
                continue
            chain = [start,neighbor]
            visited.add(key)
            while chain[-1] not in anchors:
                choices = [q for q in neighbors[chain[-1]] if q != chain[-2]]
                nxt = choices[0]
                visited.add(frozenset((chain[-1],nxt)))
                chain.append(nxt)
            array = np.array(chain)
            corners = approximate_polygon(array, tolerance=3)
            indices = [0]
            cursor = 1
            for corner in corners[1:-1]:
                while cursor < len(chain)-1 and tuple(corner) != chain[cursor]:
                    cursor += 1
                if cursor < len(chain)-1:
                    indices.append(cursor)
            indices.append(len(chain)-1)
            for a,b in zip(indices, indices[1:]):
                geometry = array[a:b+1]
                source, target = node(chain[a],'bend'), node(chain[b],'bend')
                xy = geometry[:,::-1].tolist()
                if not all(segment_clear(free, u,v) for u,v in zip(xy,xy[1:])):
                    raise ValueError('Skeleton crossed an obstacle')
                suspect = uncertain is not None and bool(uncertain[geometry[:,0],geometry[:,1]].any())
                edges.append(dict(source=source,target=target, geometry=xy,
                                  weight=float(np.linalg.norm(np.diff(geometry,axis=0),axis=1).sum()),
                                  status='uncertain' if suspect else 'raster_checked',
                                  provenance='automatic_skeleton', field_verified=False))
    graph = dict(nodes=nodes,edges=edges,directed=False,units='crop_pixel',
                 automatic_topology=True, field_verified=False,
                 coordinate_system='origin top-left of kirpilmis_kat_plani.png; x right, y down',
                 scope='image-derived free-space candidates; room/corridor semantics unverified')
    return graph, skeleton


def iyilestirilmis_graf(image, review, min_clearance_px=8, short_branch_px=12):
    """Piksel açıklığı denetimli aday graf; manuel onay olmadan rota yetkisi yok."""
    import hashlib
    import json
    free, obstacles, walls, uncertain, doors = automatic_space(image)
    regions = review.get('navigation_review_regions', [])
    stairs = np.zeros_like(free)
    pending = uncertain.copy()
    transitions = []
    for region in regions:
        mask_image = Image.new('1', image.size)
        ImageDraw.Draw(mask_image).polygon([tuple(p) for p in region['polygon']], fill=1)
        mask = np.asarray(mask_image, dtype=bool)
        if region['kind'] == 'stairs':
            stairs |= mask
            transitions.append(dict(id=region['id'], type='stairs', polygon=region['polygon'],
                                    provenance='manual_visual_review', status='pending_review',
                                    entrance=None, destination_floor=None, routable=False))
        else:
            pending |= mask
    # Mevcut görsel inceleme noktaları da semantik belirsizliktir.
    protected = pending.copy()
    for point in review.get('uncertainties', []):
        x,y = point['xy']
        yy,xx = np.ogrid[:free.shape[0],:free.shape[1]]
        protected |= (xx-x)**2+(yy-y)**2 <= 18**2
    # Uzaklık hem engellere hem dış sınır / belirsiz bölgelere göre ölçülür.
    allowed = free & ~stairs & ~pending
    clearance = ndimage.distance_transform_edt(np.pad(allowed,1))[1:-1,1:-1]
    safe_candidate = allowed & (clearance >= min_clearance_px)
    graph, skeleton = skeleton_graph(safe_candidate, protected)
    approved = set(review.get('verified_edge_geometry_sha256', []))
    degree = {n['id']:0 for n in graph['nodes']}
    for edge in graph['edges']:
        degree[edge['source']] += 1
        degree[edge['target']] += 1
    counts = dict(verified=0,pending=0,short_hidden=0)
    for edge in graph['edges']:
        xy = np.array(edge['geometry'])
        digest = hashlib.sha256(json.dumps(edge['geometry'],separators=(',',':')).encode()).hexdigest()
        touches_protected = bool(protected[xy[:,1],xy[:,0]].any())
        edge.update(geometry_sha256=digest, transition_type='corridor_candidate',
                    min_clearance_px=float(clearance[xy[:,1],xy[:,0]].min()),
                    physical_width_m=None, physical_width_verified=False,
                    obstacle_intersection=False, field_verified=False)
        # Onay, değişmiş bir kenara taşınamaz; kapı/manuel belirsiz bölge onaysız kalır.
        edge['status'] = 'verified_walkable' if digest in approved and not touches_protected else 'pending_review'
        terminal = degree[edge['source']]==1 or degree[edge['target']]==1
        edge['short_terminal_candidate'] = terminal and edge['weight'] < short_branch_px
        edge['display_suppressed'] = bool(edge['short_terminal_candidate'] and not touches_protected and edge['status']!='verified_walkable')
        counts['verified' if edge['status']=='verified_walkable' else 'pending'] += 1
        counts['short_hidden'] += int(edge['display_suppressed'])
    # Önceki grafın riskli kenarlarını da ayrı raporla; bunlar taşınmaz.
    old, _ = skeleton_graph(free, uncertain)
    audits = []
    for i,edge in enumerate(old['edges']):
        xy=np.array(edge['geometry']); yy,xx=xy[:,1],xy[:,0]
        reasons=[]
        if not all(segment_clear(free,a,b) for a,b in zip(edge['geometry'],edge['geometry'][1:])):
            reasons.append('obstacle_intersection')
        if stairs[yy,xx].any():reasons.append('stairs_requires_separate_transition')
        if pending[yy,xx].any():reasons.append('unverified_region')
        if clearance[yy,xx].min()<min_clearance_px:reasons.append('insufficient_pixel_clearance')
        if reasons:audits.append(dict(previous_edge_index=i,source=edge['source'],target=edge['target'],reasons=reasons,geometry=edge['geometry']))
    graph.update(version=4, units='crop_pixel', min_clearance_px=min_clearance_px,
                 clearance_semantics='pixel test threshold, not a verified physical passage width',
                 transitions=transitions, manual_regions=regions, door_candidates=doors,
                 audit_of_previous_edges=audits, statistics=counts,
                 routing_allowed_statuses=['verified_walkable'],
                 pruning_policy='short unverified terminal branches hidden only; full topology retained')
    layers=dict(obstacles=obstacles,walls=walls,stairs=stairs,pending=pending,
                safe_candidate=safe_candidate,clearance=clearance,skeleton=skeleton)
    return graph,layers


def bolge_kapi_modeli(graph, reference, image_size, walkable=None):
    """Manuel bölge zarflarıyla otomatik geometrileri ayır; sınır geçişini açma."""
    import copy
    width,height=image_size
    regions=copy.deepcopy(reference['regions'])
    doors=copy.deepcopy(reference['doors'])
    ids=[r['id'] for r in regions]
    if len(ids)!=len(set(ids)):
        raise ValueError('Tekrarlanan bolge kimligi')
    masks={}
    for region in regions:
        polygon=region['polygon']
        if len(polygon)<3 or any(not (0<=x<width and 0<=y<height) for x,y in polygon):
            raise ValueError('Gecersiz bolge poligonu')
        raster=Image.new('1',image_size)
        ImageDraw.Draw(raster).polygon([tuple(p) for p in polygon],fill=1)
        masks[region['id']]=np.asarray(raster,dtype=bool)
    node_by_id={n['id']:n for n in graph['nodes']}
    def membership(xy):
        x,y=xy
        if not (0<=x<width and 0<=y<height):raise ValueError('Graf koordinati goruntu disinda')
        hits=[r for r,mask in masks.items() if mask[y,x]]
        return hits[0] if len(hits)==1 else None
    assignment={n:membership(v['xy']) for n,v in node_by_id.items()}
    groups={r:dict(nodes=[],edges=[]) for r in ids}
    for n,region in assignment.items():
        if region:groups[region]['nodes'].append(copy.deepcopy(node_by_id[n]))
    unassigned=[]
    for index,edge in enumerate(graph['edges']):
        geometry=edge['geometry']
        hits={membership(p) for p in geometry}
        if len(hits)==1 and None not in hits:
            region=next(iter(hits))
            record=copy.deepcopy(edge);record['region_id']=region
            groups[region]['edges'].append(record)
        else:
            unassigned.append(dict(source_edge_index=index,reason='crosses_reference_boundary_or_unassigned_area',edge=copy.deepcopy(edge)))
    # Bölge komşuluğu yalnızca doğrulanmış kapı + açık, açıkça tanımlı geometriyle.
    transitions=[]
    door_ids=set()
    for door in doors:
        if door['id'] in door_ids:raise ValueError('Tekrarlanan kapi kimligi')
        door_ids.add(door['id'])
        pair=door['regions']
        if len(pair)!=2 or pair[0]==pair[1] or any(r not in masks for r in pair):
            raise ValueError('Kapi iki farkli mevcut bolgeye baglanmali')
        membership(door['xy']) # bounds validation only; a door may lie between envelopes
        door['routable']=False
        door['blocking_reason']='door_or_regions_not_verified'
        if door['verification_status']!='verified' or any(r['verification_status']!='verified' for r in regions if r['id'] in pair):continue
        approaches=door.get('approach_nodes')
        geometry=door.get('geometry')
        door['blocking_reason']='missing_or_invalid_approach_geometry'
        if not approaches or len(approaches)!=2 or not geometry or len(geometry)<2:continue
        if any(n not in node_by_id for n in approaches):continue
        if [assignment[n] for n in approaches]!=pair:continue
        if door['xy'] not in geometry:continue
        if geometry[0]!=node_by_id[approaches[0]]['xy'] or geometry[-1]!=node_by_id[approaches[1]]['xy']:continue
        door['blocking_reason']='geometry_not_validated_against_walkable_mask'
        if walkable is None or not all(segment_clear(walkable,a,b) for a,b in zip(geometry,geometry[1:])):continue
        door['routable']=True;door['blocking_reason']=None
        transitions.append(dict(source=approaches[0],target=approaches[1],door_id=door['id'],regions=pair,
                                geometry=geometry,status='verified_walkable',transition_type='door',
                                weight=float(np.linalg.norm(np.diff(np.array(geometry),axis=0),axis=1).sum())))
    return dict(version=5,regions=regions,doors=doors,region_graphs=groups,
                node_regions=assignment,unassigned_nodes=[n for n,r in assignment.items() if r is None],
                boundary_or_unassigned_edges=unassigned,door_transitions=transitions,
                source_graph_unchanged=True,region_detection='manual_reference',
                graph_geometry_provenance='existing_automatic_skeleton',units='crop_pixel')


def etiketleri_dogrula(document):
    """Taşınabilir etiketleme belgesini doğrula; graf geçişi üretmez."""
    import base64
    import io
    import math
    import re
    if not isinstance(document,dict) or document.get('schema_version') != 1:
        raise ValueError('Desteklenmeyen etiket dosyasi surumu')
    image=document.get('image',{})
    if not isinstance(image,dict) or not isinstance(image.get('data_url'),str) or not image['data_url'].startswith(('data:image/png;base64,','data:image/jpeg;base64,','data:image/webp;base64,')):
        raise ValueError('Gorsel PNG/JPEG/WebP data URL olmali')
    try:
        raw=base64.b64decode(image['data_url'].split(',',1)[1],validate=True)
        with Image.open(io.BytesIO(raw)) as raster:
            if raster.format not in ('PNG','JPEG','WEBP'):raise ValueError('PNG, JPEG veya WebP gerekli')
            if raster.width*raster.height>40000000:raise ValueError('Gorsel cok buyuk')
            raster.load()
            if [raster.width,raster.height] != [image['width'],image['height']]:raise ValueError('Gorsel boyutu uyusmuyor')
    except (KeyError,IndexError,TypeError,ValueError,OSError) as exc:
        raise ValueError('Gecersiz gorsel: '+str(exc)) from exc
    width,height=image['width'],image['height']
    if not isinstance(document.get('building'),str) or not isinstance(document.get('floor'),str):
        raise ValueError('Bina ve kat metin olmali')
    def points(values,minimum):
        if not isinstance(values,list) or len(values)<minimum:raise ValueError('Yetersiz nokta')
        for p in values:
            if not isinstance(p,list) or len(p)!=2 or any(isinstance(v,bool) or not isinstance(v,(int,float)) or not math.isfinite(v) or int(v)!=v for v in p):raise ValueError('Gecersiz koordinat')
            if not (0<=p[0]<width and 0<=p[1]<height):raise ValueError('Koordinat gorsel disinda')
    ids=set()
    if 'kisiler' in document:
        raise ValueError('Kişi listesi ayrı yerel dosyada tutulmalı')
    for collection in ['regions','corridor_lines','doors','anchors']:
        records=document.get(collection,[] if collection=='anchors' else None)
        if not isinstance(records,list):raise ValueError('Eksik etiket koleksiyonu')
        for item in records:
            if not isinstance(item,dict):raise ValueError('Gecersiz etiket')
            if 'kisiler' in item:
                raise ValueError('Kişi listesi ayrı yerel dosyada tutulmalı')
            identity=item.get('id')
            if not isinstance(identity,str) or not identity.strip() or identity in ids:raise ValueError('Kimlik bos veya tekrarlaniyor')
            ids.add(identity)
            if item.get('verification_status') not in ('pending_review','verified'):raise ValueError('Gecersiz dogrulama durumu')
            if item.get('provenance') not in ('manual_reference','automatic','manual_verification'):raise ValueError('Gecersiz kaynak')
            if collection=='doors':points([item.get('xy')],1)
            elif collection=='anchors':
                points([item.get('xy')],1)
                yon=item.get('heading_deg')
                if item.get('type','anchor')!='anchor' or type(yon) not in (int,float) or not 0<=yon<360:
                    raise ValueError('QR bakış yönü 0 ile 360 derece arasında olmalı')
            elif collection=='corridor_lines':points(item.get('polyline'),2)
            else:
                polygon=item.get('polygon');points(polygon,3)
                if item.get('type') not in ('room_candidate','corridor_candidate','stairs','elevator','open_area'):raise ValueError('Gecersiz bolge turu')
                if 'yalniz_bu_katta' in item and (
                    item['type'] not in ('stairs','elevator') or type(item['yalniz_bu_katta']) is not bool
                    or (item['yalniz_bu_katta'] and item.get('baglanti_grubu'))
                ):
                    raise ValueError('Kat bağlantısı seçeneği yalnız merdiven/asansörde ve grup boşken kullanılmalı')
                if 'baglanti_grubu' in item:
                    grup=item['baglanti_grubu']
                    if (item['type'] not in ('stairs','elevator') or not isinstance(grup,str)
                            or not re.fullmatch(r'[a-z0-9]+(?:_[a-z0-9]+)*',grup)):
                        raise ValueError('Bağlantı grubu merdiven veya asansör için snake_case olmalı')
                area=sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(polygon,polygon[1:]+polygon[:1]))
                if abs(area)<1:raise ValueError('Cokgen alani sifir')
                def orientation(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
                edges=list(zip(polygon,polygon[1:]+polygon[:1]))
                for i,(a,b) in enumerate(edges):
                    if a==b:raise ValueError('Tekrarlanan cokgen noktasi')
                    for j,(c,d) in enumerate(edges[i+1:],i+1):
                        if j==i+1 or (i==0 and j==len(edges)-1):continue
                        if orientation(a,b,c)*orientation(a,b,d)<=0 and orientation(c,d,a)*orientation(c,d,b)<=0:
                            if max(min(a[0],b[0]),min(c[0],d[0]))<=min(max(a[0],b[0]),max(c[0],d[0])) and max(min(a[1],b[1]),min(c[1],d[1]))<=min(max(a[1],b[1]),max(c[1],d[1])):raise ValueError('Cokgen kendiyle kesisiyor')
    regions={r['id']:r for r in document['regions']}
    for door in document['doors']:
        pair=door.get('regions',[])
        if pair==[]:continue # henüz eşleştirilmemiş kapı adayı kaydedilebilir
        if len(pair) not in (1,2) or len(set(pair))!=len(pair) or any(r not in regions for r in pair):raise ValueError('Kapi bolge eslestirmesi gecersiz')
        kinds={regions[r]['type'] for r in pair}
        if not kinds.intersection({'room_candidate','open_area','stairs','elevator'}) or (len(pair)==2 and 'corridor_candidate' not in kinds):
            raise ValueError('Kapı bir alana ve varsa koridor çokgenine bağlanmalı')
    return document


def etiketleri_referansa_cevir(document):
    """Mevcut bolge_kapi_modeli girdisi; çizgiye hayali genişlik atanmaz."""
    import copy
    import base64
    import hashlib
    etiketleri_dogrula(document)
    regions=copy.deepcopy(document['regions'])
    for region in regions:
        region['polygon']=[[int(x),int(y)] for x,y in region['polygon']]
    doors=copy.deepcopy(document['doors'])
    for door in doors:
        door['xy']=[int(v) for v in door['xy']]
        door.update(approach_nodes=None,geometry=None,routable=False)
    # Eşleştirilmemiş kapılar model doğrulamasından ayrı tutulur.
    return dict(coordinate_system='crop_pixel; origin top left',regions=regions,
                doors=[d for d in doors if len(d.get('regions', []))==2],
                unpaired_doors=[d for d in doors if len(d.get('regions', []))<2],
                corridor_lines=copy.deepcopy(document['corridor_lines']),
                anchors=[dict(a,xy=[int(v) for v in a['xy']]) for a in document.get('anchors',[])],
                building=document['building'],floor=document['floor'],
                image_size=[document['image']['width'],document['image']['height']],
                image_sha256=hashlib.sha256(base64.b64decode(document['image']['data_url'].split(',',1)[1])).hexdigest())
