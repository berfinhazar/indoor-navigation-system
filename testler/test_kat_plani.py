import json
from pathlib import Path
import sys
import unittest
import numpy as np
from PIL import Image
from sunucu.uygulama.algoritmalar.en_kisa_yol import dijkstra
from sunucu.uygulama.kat_planlari.goruntu_isleme import segment_clear, obstacle_mask, candidate_space, build_graph, automatic_space, skeleton_graph, kat_siniri_maskesi

ROOT = Path(__file__).resolve().parents[1]
KAYNAKLAR = ROOT/'veriler/kaynak_kat_planlari'
MANUEL_INCELEME = KAYNAKLAR/'fef_a_blok_zemin_manuel_inceleme.json'
FEF_PDF = KAYNAKLAR/'fef_a_blok_zemin_tahliye_plani.pdf'


def kaynak_gerekli(*yollar):
    eksikler = [str(yol.relative_to(ROOT)) for yol in yollar if not yol.is_file()]
    if eksikler:
        raise unittest.SkipTest('Eksik FEF deney girdisi: ' + ', '.join(eksikler))


class RoutingTests(unittest.TestCase):
    def test_weighted_route_and_unreviewed_shortcut(self):
        graph = {'nodes': [{'id': n} for n in 'abcd'], 'edges': [
            dict(source='a',target='b',weight=8,status='plan_reviewed'),
            dict(source='a',target='c',weight=2,status='plan_reviewed'),
            dict(source='c',target='b',weight=1,status='plan_reviewed'),
            dict(source='a',target='b',weight=0,status='uncertain')]}
        self.assertEqual(dijkstra(graph,'a','b'), (['a','c','b'],3))
        self.assertEqual(dijkstra(graph,'a','a'), (['a'],0))
        with self.assertRaises(ValueError):
            dijkstra(graph,'a','d')
        with self.assertRaises(ValueError):
            dijkstra(graph,'missing','b')
        graph['edges'][0]['weight'] = -1
        with self.assertRaises(ValueError):
            dijkstra(graph,'a','b')

    def test_wall_blocks_segment(self):
        mask = np.ones((20,20),dtype=bool)
        mask[:,10] = False
        self.assertFalse(segment_clear(mask,(2,5),(18,5)))
        self.assertTrue(segment_clear(mask,(2,5),(8,5)))
        self.assertFalse(segment_clear(mask,(-1,5),(8,5)))

    def test_actual_graph_is_in_candidate_space(self):
        folder = ROOT/'veriler/islenmis/fef_a_blok_zemin'
        kaynak_gerekli(MANUEL_INCELEME)
        config = json.loads(MANUEL_INCELEME.read_text())
        plan = Image.open(folder/'kirpilmis_kat_plani.png')
        candidates = candidate_space(plan, obstacle_mask(plan),config['corridor_polygons'])
        graph = build_graph(config,candidates)
        path, distance = dijkstra(graph,'start','goal')
        self.assertEqual(path, ['start','junction','east_mid','goal'])
        self.assertAlmostEqual(distance,400)
        self.assertEqual(len(graph['nodes']),6)
        self.assertEqual(len(graph['edges']),5)
        self.assertFalse(graph['field_verified'])
        # Introducing a wall into a reviewed segment must reject the graph.
        candidates[200,300:320] = False
        with self.assertRaises(ValueError):
            build_graph(config,candidates)


class AutomaticGraphTests(unittest.TestCase):
    def assert_geometry_safe(self, graph, free):
        by_id = {n['id']: n['xy'] for n in graph['nodes']}
        for edge in graph['edges']:
            self.assertEqual(edge['geometry'][0], by_id[edge['source']])
            self.assertEqual(edge['geometry'][-1], by_id[edge['target']])
            for a,b in zip(edge['geometry'],edge['geometry'][1:]):
                self.assertTrue(segment_clear(free,a,b))
            points=np.array(edge['geometry'])
            self.assertAlmostEqual(edge['weight'],np.linalg.norm(np.diff(points,axis=0),axis=1).sum())

    def test_turn_junction_and_uncertainty(self):
        free=np.zeros((60,60),dtype=bool)
        free[8:50,27:34]=True
        free[26:33,10:52]=True
        uncertainty=np.zeros_like(free)
        uncertainty[:,42:46]=True
        graph,_=skeleton_graph(free,uncertainty)
        self.assertTrue(any(n['kind']=='junction' for n in graph['nodes']))
        self.assertTrue(any(e['status']=='uncertain' for e in graph['edges']))
        self.assert_geometry_safe(graph,free)
        # A bent corridor must yield automatically located bend nodes.
        free=np.zeros((60,60),dtype=bool)
        free[5:45,8:15]=True
        free[38:45,8:50]=True
        bent,_=skeleton_graph(free)
        self.assertTrue(any(n['kind']=='bend' for n in bent['nodes']))
        self.assert_geometry_safe(bent,free)

    def test_cycle_and_wall_separation(self):
        free=np.zeros((40,60),dtype=bool)
        free[5:30,5:30]=True
        free[10:25,10:25]=False
        free[5:30,40:55]=True
        graph,_=skeleton_graph(free)
        self.assert_geometry_safe(graph,free)
        left=next(n['id'] for n in graph['nodes'] if n['xy'][0]<30)
        right=next(n['id'] for n in graph['nodes'] if n['xy'][0]>35)
        with self.assertRaises(ValueError):
            dijkstra(graph,left,right,allowed_statuses=('raster_checked',))
        self.assertTrue(any(n['kind']=='cycle_anchor' for n in graph['nodes']))

    def test_no_diagonal_wall_corner_crossing(self):
        free=np.zeros((5,5),dtype=bool)
        free[1,1]=free[2,2]=True
        graph,_=skeleton_graph(free)
        self.assertEqual(len(graph['edges']),0)

    def test_real_automatic_output_and_manual_preservation(self):
        import hashlib
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        saved=json.loads((folder/'otomatik_navigasyon_grafi.json').read_text())
        free,obstacles,_,uncertain,_=automatic_space(Image.open(folder/'kirpilmis_kat_plani.png'))
        graph,_=skeleton_graph(free,uncertain)
        self.assertEqual(graph['nodes'],saved['nodes'])
        self.assertEqual(graph['edges'],saved['edges'])
        self.assertFalse(bool((free & obstacles).any()))
        self.assert_geometry_safe(graph,free)
        self.assertEqual(saved['comparison']['manual_graph_sha256'],hashlib.sha256((folder/'manuel_navigasyon_grafi.json').read_bytes()).hexdigest())
        route=json.loads((folder/'otomatik_rota.json').read_text())
        self.assertEqual(dijkstra(graph,route['start'],route['goal'],allowed_statuses=('raster_checked',)),(route['path'],route['distance']))
        # Automatic candidates must remain excluded from default reviewed routing.
        with self.assertRaises(ValueError):
            dijkstra(graph,route['start'],route['goal'])


class KatSiniriRegresyonTestleri(unittest.TestCase):
    def test_girintili_sinir_ic_duvara_gore_kesilmez(self):
        # Sentetik dış duvarlar içeri giriyor; y=50 iç duvarı alt sınır değil.
        image=Image.new('RGB',(140,120),'white')
        from PIL import ImageDraw
        draw=ImageDraw.Draw(image)
        draw.line([(8,8),(130,8),(130,40),(118,40),(118,75),(130,75),(130,108),(8,108),(8,75),(20,75),(20,40),(8,40),(8,8)],fill='black',width=3)
        draw.line((8,55,130,55),fill='black',width=3)
        free,obstacles,_,_,_=automatic_space(image)
        self.assertTrue(free[90,65])
        self.assertFalse(free[60,12])
        self.assertFalse(free[60,125])
        self.assertFalse(free[114,65])
        self.assertFalse(bool((free & obstacles).any()))

    def test_gercek_alt_koridor_ve_dis_girintiler(self):
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        free,_,_,uncertain,_=automatic_space(Image.open(folder/'kirpilmis_kat_plani.png'))
        self.assertTrue(free[340,310])
        self.assertFalse(free[180,15])
        self.assertFalse(free[180,610])
        self.assertFalse(bool(free[380:].any()))
        graph,_=skeleton_graph(free,uncertain)
        for node in graph['nodes']:
            x,y=node['xy']
            self.assertFalse(145<=y<=220 and (x<26 or x>598))
        # Merkez koridor ile yeni kapsanan alt koridor arasında mevcut açık yol.
        def nearest(xy):
            return min(graph['nodes'],key=lambda n:np.linalg.norm(np.subtract(n['xy'],xy)))['id']
        start,goal=nearest([310,270]),nearest([310,340])
        path,distance=dijkstra(graph,start,goal,allowed_statuses=('raster_checked',))
        self.assertGreater(distance,0)
        self.assertGreater(len(path),1)
        self.assertTrue(any(n['xy'][1]>310 for n in graph['nodes'] if n['id'] in path))

    def test_yetersiz_sinir_desteginde_tahmin_yapilmaz(self):
        with self.assertRaises(ValueError):
            kat_siniri_maskesi(np.zeros((80,100),dtype=bool))
        vertical=np.zeros((80,100),dtype=bool)
        vertical[10:20,5]=vertical[10:20,95]=True
        with self.assertRaises(ValueError):
            kat_siniri_maskesi(vertical)

    def test_arsiv_manuel_graf_korunumu(self):
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        archived=json.loads((folder/'arsiv/surum_02/manuel_navigasyon_grafi.json').read_text())
        current=json.loads((folder/'manuel_navigasyon_grafi.json').read_text())
        self.assertEqual(current['nodes'],archived['nodes'])
        self.assertEqual(current['edges'],archived['edges'])
        self.assertEqual(json.loads((folder/'arsiv/surum_02/otomatik_navigasyon_grafi.json').read_text())['statistics']['nodes'],121)

    def test_arsiv_pdf_korunumu(self):
        import hashlib
        kaynak_gerekli(FEF_PDF)
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02'
        archived=json.loads((folder/'manuel_navigasyon_grafi.json').read_text())
        self.assertEqual(hashlib.sha256(FEF_PDF.read_bytes()).hexdigest(),archived['source']['sha256'])


class IyilestirilmisGrafTestleri(unittest.TestCase):
    def setUp(self):
        from sunucu.uygulama.kat_planlari.goruntu_isleme import iyilestirilmis_graf
        self.folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        kaynak_gerekli(MANUEL_INCELEME)
        self.review=json.loads(MANUEL_INCELEME.read_text())
        self.image=Image.open(self.folder/'kirpilmis_kat_plani.png')
        self.graph,self.layers=iyilestirilmis_graf(self.image,self.review)

    def test_engel_merdiven_ve_aciklik_kisitlari(self):
        for edge in self.graph['edges']:
            xy=np.array(edge['geometry']);ys,xs=xy[:,1],xy[:,0]
            self.assertFalse(self.layers['obstacles'][ys,xs].any())
            self.assertFalse(self.layers['stairs'][ys,xs].any())
            self.assertFalse(self.layers['pending'][ys,xs].any())
            self.assertGreaterEqual(edge['min_clearance_px'],8)
            self.assertFalse(edge['physical_width_verified'])
        self.assertEqual(len(self.graph['transitions']),2)
        self.assertTrue(all(not t['routable'] for t in self.graph['transitions']))
        self.assertTrue(any('stairs_requires_separate_transition' in e['reasons'] for e in self.graph['audit_of_previous_edges']))
        self.assertTrue(any('insufficient_pixel_clearance' in e['reasons'] for e in self.graph['audit_of_previous_edges']))

    def test_onaysiz_adaylar_rotaya_giremez(self):
        self.assertTrue(all(e['status']=='pending_review' for e in self.graph['edges']))
        edge=self.graph['edges'][0]
        with self.assertRaises(ValueError):
            dijkstra(self.graph,edge['source'],edge['target'],allowed_statuses=('verified_walkable',))

    def test_onay_geometriye_baglidir_ve_kisa_dal_silinmez(self):
        from sunucu.uygulama.kat_planlari.goruntu_isleme import iyilestirilmis_graf
        edge=next(e for e in self.graph['edges'] if e['display_suppressed'])
        review=dict(self.review,verified_edge_geometry_sha256=[edge['geometry_sha256']])
        approved,_=iyilestirilmis_graf(self.image,review)
        match=next(e for e in approved['edges'] if e['geometry_sha256']==edge['geometry_sha256'])
        self.assertEqual(match['status'],'verified_walkable')
        self.assertFalse(match['display_suppressed'])
        self.assertEqual(len(approved['edges']),len(self.graph['edges']))
        path,_=dijkstra(approved,match['source'],match['target'],allowed_statuses=('verified_walkable',))
        self.assertGreaterEqual(len(path),2)
        changed,_=iyilestirilmis_graf(self.image,dict(self.review,verified_edge_geometry_sha256=['invalid']))
        self.assertTrue(all(e['status']=='pending_review' for e in changed['edges']))

    def test_eski_ciktilar_yazilmaz(self):
        import hashlib,subprocess
        kaynak_gerekli(MANUEL_INCELEME, FEF_PDF)
        existing=[p for p in self.folder.iterdir() if p.is_file() and not p.name.startswith(('._','iyilestirilmis_'))]
        before={p:hashlib.sha256(p.read_bytes()).hexdigest() for p in existing}
        subprocess.run([sys.executable,str(ROOT/'betikler/kat_plani_deneyi.py'),'--improved'],check=True,capture_output=True)
        self.assertTrue(all(hashlib.sha256(p.read_bytes()).hexdigest()==h for p,h in before.items()))
        saved=json.loads((self.folder/'iyilestirilmis_navigasyon_grafi.json').read_text())
        self.assertEqual(saved['edges'],self.graph['edges'])


class BolgeKapiModeliTestleri(unittest.TestCase):
    def fixture(self):
        graph={'nodes':[{'id':'oda','xy':[10,20]},{'id':'koridor','xy':[30,20]}],
               'edges':[{'source':'oda','target':'koridor','geometry':[[10,20],[20,20],[30,20]],'weight':20,'status':'verified_walkable'}]}
        reference={'regions':[
            {'id':'024','polygon':[[0,0],[15,0],[15,39],[0,39]],'type':'room_candidate','verification_status':'verified'},
            {'id':'K','polygon':[[25,0],[39,0],[39,39],[25,39]],'type':'corridor_candidate','verification_status':'verified'}],
            'doors':[{'id':'D','regions':['024','K'],'xy':[20,20],'verification_status':'pending_review',
                      'approach_nodes':['oda','koridor'],'geometry':[[10,20],[20,20],[30,20]]}]}
        return graph,reference

    def test_kapi_onaysizken_mevcut_sinir_asimi_acilmaz(self):
        from sunucu.uygulama.kat_planlari.goruntu_isleme import bolge_kapi_modeli
        graph,reference=self.fixture()
        model=bolge_kapi_modeli(graph,reference,(40,40),np.ones((40,40),dtype=bool))
        self.assertEqual(model['door_transitions'],[])
        self.assertEqual(len(model['boundary_or_unassigned_edges']),1)
        self.assertEqual(model['region_graphs']['024']['edges'],[])
        self.assertEqual(model['node_regions'],{'oda':'024','koridor':'K'})
        self.assertFalse(model['doors'][0]['routable'])

    def test_onayli_kapi_geometri_ve_engel_kontrolu(self):
        from sunucu.uygulama.kat_planlari.goruntu_isleme import bolge_kapi_modeli
        graph,reference=self.fixture();reference['doors'][0]['verification_status']='verified'
        free=np.ones((40,40),dtype=bool)
        model=bolge_kapi_modeli(graph,reference,(40,40),free)
        self.assertEqual(len(model['door_transitions']),1)
        route_graph=dict(nodes=graph['nodes'],edges=model['door_transitions'])
        self.assertEqual(dijkstra(route_graph,'oda','koridor',allowed_statuses=('verified_walkable',)),(['oda','koridor'],20))
        free[:,20]=False
        self.assertEqual(bolge_kapi_modeli(graph,reference,(40,40),free)['door_transitions'],[])
        self.assertEqual(bolge_kapi_modeli(graph,reference,(40,40))['door_transitions'],[])
        reference['regions'][0]['verification_status']='pending_review'
        self.assertEqual(bolge_kapi_modeli(graph,reference,(40,40),np.ones((40,40),dtype=bool))['door_transitions'],[])

    def test_gecersiz_bolge_referansi_reddedilir(self):
        from sunucu.uygulama.kat_planlari.goruntu_isleme import bolge_kapi_modeli
        graph,reference=self.fixture();reference['doors'][0]['regions']=['024','yok']
        with self.assertRaises(ValueError):bolge_kapi_modeli(graph,reference,(40,40))

    def test_gercek_model_tum_geometrileri_kayipsiz_ayirir(self):
        import hashlib,subprocess
        kaynak_gerekli(MANUEL_INCELEME, FEF_PDF)
        folder=ROOT/'veriler/islenmis/fef_a_blok_zemin'
        existing=[p for p in folder.iterdir() if p.is_file() and not p.name.startswith(('._','oda_kapi_koridor_'))]
        before={p:hashlib.sha256(p.read_bytes()).hexdigest() for p in existing}
        subprocess.run([sys.executable,str(ROOT/'betikler/kat_plani_deneyi.py'),'--regions'],check=True,capture_output=True)
        self.assertTrue(all(hashlib.sha256(p.read_bytes()).hexdigest()==h for p,h in before.items()))
        model=json.loads((folder/'oda_kapi_koridor_modeli.json').read_text())
        source=json.loads((folder/'iyilestirilmis_navigasyon_grafi.json').read_text())
        self.assertEqual(sum(len(g['edges']) for g in model['region_graphs'].values())+len(model['boundary_or_unassigned_edges']),len(source['edges']))
        self.assertEqual(sum(len(g['nodes']) for g in model['region_graphs'].values())+len(model['unassigned_nodes']),len(source['nodes']))
        self.assertEqual(model['door_transitions'],[])
        self.assertTrue(all(d['verification_status']=='pending_review' and not d['routable'] for d in model['doors']))


if __name__ == '__main__':
    unittest.main()
