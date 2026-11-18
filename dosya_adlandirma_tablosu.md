# Dosya ve klasör adlandırma tablosu

İsimler ASCII Türkçe snake_case biçimindedir. AGENTS.md adı korundu. README.md giriş belgesi olarak eklendi; önceki geliştirme planı ayrı tutuldu. JSON alan adları, düğüm kimlikleri ve Python fonksiyon adları gereksiz arayüz kırılması yaratmamak için korunmuştur. CLI seçenekleri de aynı kaldı; yalnızca dosya yolları değişti. Eski kaynak yollarına uyumluluk takma adı eklenmedi; importlar yeni yolları kullanır.

## Ana dosyalar

| Eski yol | Yeni yol |
|---|---|
| `README_indoor_navigation.md` | [proje_gelistirme_plani.md](proje_gelistirme_plani.md) |
| `AGENTS.md` | [AGENTS.md](AGENTS.md) |
| `scripts/floor_plan_demo.py` | [betikler/kat_plani_deneyi.py](betikler/kat_plani_deneyi.py) |
| `tests/test_floor_plan.py` | [testler/test_kat_plani.py](testler/test_kat_plani.py) |
| `data/floor_plans/fefA_Zemin.pdf` | [veriler/kaynak_kat_planlari/fef_a_blok_zemin_tahliye_plani.pdf](veriler/kaynak_kat_planlari/fef_a_blok_zemin_tahliye_plani.pdf) |
| `data/floor_plans/fefA_Zemin.review.json` | [veriler/kaynak_kat_planlari/fef_a_blok_zemin_manuel_inceleme.json](veriler/kaynak_kat_planlari/fef_a_blok_zemin_manuel_inceleme.json) |
| `data/processed/fefA_Zemin/page.png` | [veriler/islenmis/fef_a_blok_zemin/pdf_ilk_sayfa.png](veriler/islenmis/fef_a_blok_zemin/pdf_ilk_sayfa.png) |
| `data/processed/fefA_Zemin/plan.png` | [veriler/islenmis/fef_a_blok_zemin/kirpilmis_kat_plani.png](veriler/islenmis/fef_a_blok_zemin/kirpilmis_kat_plani.png) |
| `data/processed/fefA_Zemin/obstacles.png` | [veriler/islenmis/fef_a_blok_zemin/koyu_engel_maskesi.png](veriler/islenmis/fef_a_blok_zemin/koyu_engel_maskesi.png) |
| `data/processed/fefA_Zemin/walkable_candidates.png` | [veriler/islenmis/fef_a_blok_zemin/manuel_bolgelerde_gecis_adaylari.png](veriler/islenmis/fef_a_blok_zemin/manuel_bolgelerde_gecis_adaylari.png) |
| `data/processed/fefA_Zemin/graph.json` | [veriler/islenmis/fef_a_blok_zemin/manuel_navigasyon_grafi.json](veriler/islenmis/fef_a_blok_zemin/manuel_navigasyon_grafi.json) |
| `data/processed/fefA_Zemin/route.json` | [veriler/islenmis/fef_a_blok_zemin/manuel_rota.json](veriler/islenmis/fef_a_blok_zemin/manuel_rota.json) |
| `data/processed/fefA_Zemin/route.png` | [veriler/islenmis/fef_a_blok_zemin/manuel_rota.png](veriler/islenmis/fef_a_blok_zemin/manuel_rota.png) |
| `data/processed/fefA_Zemin/route_full_page.png` | [veriler/islenmis/fef_a_blok_zemin/manuel_rota_tam_sayfa.png](veriler/islenmis/fef_a_blok_zemin/manuel_rota_tam_sayfa.png) |
| `data/processed/fefA_Zemin/ANALIZ.md` | [veriler/islenmis/fef_a_blok_zemin/deney_yontemleri.md](veriler/islenmis/fef_a_blok_zemin/deney_yontemleri.md) |
| `data/processed/fefA_Zemin/automatic_graph.png` | [veriler/islenmis/fef_a_blok_zemin/otomatik_graf_ve_rota.png](veriler/islenmis/fef_a_blok_zemin/otomatik_graf_ve_rota.png) |
| `data/processed/fefA_Zemin/automatic_detection.png` | [veriler/islenmis/fef_a_blok_zemin/otomatik_algilama_katmanlari.png](veriler/islenmis/fef_a_blok_zemin/otomatik_algilama_katmanlari.png) |
| `data/processed/fefA_Zemin/automatic_free.png` | [veriler/islenmis/fef_a_blok_zemin/otomatik_yurunebilir_alan_adaylari.png](veriler/islenmis/fef_a_blok_zemin/otomatik_yurunebilir_alan_adaylari.png) |
| `data/processed/fefA_Zemin/automatic_graph.json` | [veriler/islenmis/fef_a_blok_zemin/otomatik_navigasyon_grafi.json](veriler/islenmis/fef_a_blok_zemin/otomatik_navigasyon_grafi.json) |
| `data/processed/fefA_Zemin/automatic_route.json` | [veriler/islenmis/fef_a_blok_zemin/otomatik_rota.json](veriler/islenmis/fef_a_blok_zemin/otomatik_rota.json) |
| `data/processed/fefA_Zemin/evaluation_components.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_bagli_bilesenler.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_bagli_bilesenler.png) |
| `data/processed/fefA_Zemin/evaluation_routes.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_test_rotalari.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_test_rotalari.png) |
| `data/processed/fefA_Zemin/evaluation.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_degerlendirme_olcumleri.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_degerlendirme_olcumleri.json) |
| `data/processed/fefA_Zemin/DEGERLENDIRME.md` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_dogruluk_degerlendirmesi.md](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_dogruluk_degerlendirmesi.md) |
| `backend/app/algorithms/shortest_path.py` | [sunucu/uygulama/algoritmalar/en_kisa_yol.py](sunucu/uygulama/algoritmalar/en_kisa_yol.py) |
| `backend/app/floor_plans/processing.py` | [sunucu/uygulama/kat_planlari/goruntu_isleme.py](sunucu/uygulama/kat_planlari/goruntu_isleme.py) |
| `data/floor_plans/fefA_Zemin.pdf (islem sirasinda yeniden olusan farkli PDF)` | [veriler/kaynak_kat_planlari/fef_a_blok_zemin_sonradan_eklenen_plan.pdf](veriler/kaynak_kat_planlari/fef_a_blok_zemin_sonradan_eklenen_plan.pdf) |

## Klasörler

| Eski | Yeni |
|---|---|
| backend/app/algorithms | sunucu/uygulama/algoritmalar |
| backend/app/floor_plans | sunucu/uygulama/kat_planlari |
| scripts | betikler |
| tests | testler |
| data/floor_plans | veriler/kaynak_kat_planlari |
| data/processed/fefA_Zemin | veriler/islenmis/fef_a_blok_zemin |

## Korunan deney arşivi

Önceki çıktıların tümü sürüm 02 altında kopyalandı. Sayısal düğüm/kenar, rota ve piksel verileri korundu. Markdown ve JSON içindeki yol referansları yeni isimlere güncellendi. Eski değerlendirme JSON dosyasındaki SHA-256 değerleri yeniden adlandırmadan/iyileştirmeden önceki tarihsel kayıtlardır; güncel dosyaların hash değerleri olarak kullanılmamalıdır. PDF ve PNG içerikleri arşive aktarımda değiştirilmedi. Üretim betiği arşivi yeniden yazmaz.

| Eski çıktı | Korunan arşiv yolu |
|---|---|
| `data/processed/fefA_Zemin/page.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/pdf_ilk_sayfa.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/pdf_ilk_sayfa.png) |
| `data/processed/fefA_Zemin/plan.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/kirpilmis_kat_plani.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/kirpilmis_kat_plani.png) |
| `data/processed/fefA_Zemin/obstacles.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/koyu_engel_maskesi.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/koyu_engel_maskesi.png) |
| `data/processed/fefA_Zemin/walkable_candidates.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_bolgelerde_gecis_adaylari.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_bolgelerde_gecis_adaylari.png) |
| `data/processed/fefA_Zemin/graph.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_navigasyon_grafi.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_navigasyon_grafi.json) |
| `data/processed/fefA_Zemin/route.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota.json) |
| `data/processed/fefA_Zemin/route.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota.png) |
| `data/processed/fefA_Zemin/route_full_page.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota_tam_sayfa.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/manuel_rota_tam_sayfa.png) |
| `data/processed/fefA_Zemin/ANALIZ.md` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/deney_yontemleri.md](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/deney_yontemleri.md) |
| `data/processed/fefA_Zemin/automatic_graph.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_graf_ve_rota.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_graf_ve_rota.png) |
| `data/processed/fefA_Zemin/automatic_detection.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_algilama_katmanlari.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_algilama_katmanlari.png) |
| `data/processed/fefA_Zemin/automatic_free.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_yurunebilir_alan_adaylari.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_yurunebilir_alan_adaylari.png) |
| `data/processed/fefA_Zemin/automatic_graph.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_navigasyon_grafi.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_navigasyon_grafi.json) |
| `data/processed/fefA_Zemin/automatic_route.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_rota.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/otomatik_rota.json) |
| `data/processed/fefA_Zemin/evaluation_components.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_bagli_bilesenler.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_bagli_bilesenler.png) |
| `data/processed/fefA_Zemin/evaluation_routes.png` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_test_rotalari.png](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/degerlendirme_test_rotalari.png) |
| `data/processed/fefA_Zemin/evaluation.json` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_degerlendirme_olcumleri.json](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_degerlendirme_olcumleri.json) |
| `data/processed/fefA_Zemin/DEGERLENDIRME.md` | [veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_dogruluk_degerlendirmesi.md](veriler/islenmis/fef_a_blok_zemin/arsiv/surum_02/graf_dogruluk_degerlendirmesi.md) |
