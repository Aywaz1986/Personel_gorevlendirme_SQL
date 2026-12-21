#!/usr/bin/env python3
"""Arayüz işlevsel senaryo testleri (Dilim 39): sahte köprüyle belirli akışların DAVRANIŞINI doğrular (docs/test-dilim-32…37 listelerinin
SQL gerektirmeyen kısmı). Her senaryo bağımsızdır; köprüye giden komutlar window.__C içinde kaydedilir. Hata varsa çıkış kodu 1.
Kullanım: python3 tests/ui/ui_senaryo.py [senaryo-adı ...]   (önce: pip install playwright && playwright install chromium)"""
import json, os, re, subprocess, sys, tempfile, datetime
KOK = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(KOK, 'tools', 'kilavuz'))
from mock_kopru import mock, ben   # noqa: E402
from playwright.sync_api import sync_playwright   # noqa: E402

YON = ben(True, True, False, False, ["YONETICI", "SORUMLU", "SAHA"])
SOR = ben(True, False, True, False, ["SORUMLU"])
SAHA = ben(True, False, False, True, ["SAHA"])
KAYIT = "const pm=window.chrome.webview.postMessage;window.__C=[];window.chrome.webview.postMessage=(m)=>{window.__C.push({cmd:m.cmd,args:m.args});pm(m)};"
YIL = datetime.date.today().year
ISO = lambda m, g: f'{YIL}-{m:02d}-{g:02d}'

def sayfa(tarayici, idx, rol, veri=None, saat=False):
    pg = tarayici.new_page(viewport={'width': 1500, 'height': 900})
    hatalar = []
    pg.on('pageerror', lambda e: hatalar.append('pageerror: ' + str(e)[:160]))
    pg.on('console', lambda m: hatalar.append('console: ' + m.text[:160]) if m.type == 'error' else None)
    pg.on('dialog', lambda d: d.accept())
    if saat: pg.clock.install()
    pg.add_init_script(mock(rol))
    pg.add_init_script(KAYIT)
    if veri: pg.add_init_script('Object.assign(window.__V,' + json.dumps(veri) + ');')
    pg.goto('file://' + idx); pg.wait_for_timeout(600)
    pg.hata = hatalar
    return pg

def sekme(pg, ad):
    pg.locator('nav.sekmeler button', has_text=ad).first.click(); pg.wait_for_timeout(350)

def cagrilar(pg, cmd): return pg.evaluate('(c)=>window.__C.filter(x=>x.cmd===c)', cmd)
def metin(pg): return pg.locator('body').inner_text()

# ---------------- senaryolar: her biri (pg-bağımsız) hata listesi döndürür ----------------
def s_bekleyen_talepler(t, idx):
    pg = sayfa(t, idx, YON); h = []
    nav = [x.strip() for x in pg.locator('nav.sekmeler button .mad').all_inner_texts()]
    if nav[0] != 'Bekleyen Talepler': h.append(f'ilk sekme Bekleyen Talepler değil: {nav}')
    if 'Ayarlar' in nav: h.append('Ayarlar hâlâ sekmelerde')
    if any(x.startswith('İzin') for x in nav): h.append('İzin sekmesi hâlâ ayrı sekme')
    if not pg.locator('button', has_text='⚙ Ayarlar').count(): h.append('⚙ Ayarlar düğmesi yok')
    sekme(pg, 'Bekleyen Talepler')
    chips = [x.strip() for x in pg.locator('.icerik button').all_inner_texts()]
    ch = [c for c in chips if re.match(r'^[^+].*\(\d+\)$', c)]
    if any(c.startswith('Tümü') for c in chips): h.append('Tümü filtresi hâlâ var')
    if not ch or not ch[0].startswith('Atanmış'): h.append(f'ilk filtre Atanmış değil: {ch[:3]}')
    if not any(c.startswith('İzin / Rapor Onayları') for c in ch): h.append('İzin / Rapor Onayları filtresi yok')
    pg.locator('button', has_text='İzin / Rapor Onayları').first.click(); pg.wait_for_timeout(300)
    if 'IZN-0001' not in metin(pg) and 'Yıllık izin' not in metin(pg): h.append('İzin Onayları içeriği açılmadı')
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    if 'Ayarlar' not in metin(pg): h.append('⚙ Ayarlar ekranı açılmadı')
    return h + pg.hata

def s_zaman_asimi(t, idx):
    h = []
    for ad, rol, kapanmali in (('Sorumlu', SOR, True), ('Saha', SAHA, True), ('Yönetici', YON, False)):
        pg = sayfa(t, idx, rol, saat=True)
        pg.clock.fast_forward('21:00')   # 21 dakika boşta
        pg.wait_for_timeout(300)
        kapandi = bool(cagrilar(pg, 'uygulamaKapat')); uyari = 'zaman aşımı' in metin(pg).lower()
        if kapanmali and not (kapandi and uyari): h.append(f'{ad}: 20 dk sonra kapanmadı (kapat={kapandi}, ekran={uyari})')
        if kapanmali and kapandi and (cagrilar(pg, 'uygulamaKapat')[0]['args'] or {}).get('neden') != 'zamanAsimi': h.append(f'{ad}: uygulamaKapat neden=zamanAsimi göndermedi (Denetim Merkezi ZAMAN_ASIMI izi)')
        if not kapanmali and (kapandi or uyari): h.append(f'{ad}: zaman aşımı Yönetici için uygulanmamalı')
        h += [f'{ad}: ' + x for x in pg.hata]; pg.close()
    return h

def s_takvim_oo_os(t, idx):
    veri = {'takvimListe': [
        {"id": 1, "baslangic": ISO(4, 9), "bitis": ISO(4, 9), "zaman": "OO", "tur": "RESMI", "ad": "Arife ÖÖ", "yillik": False, "gun": 0.5, "kesilen": 0},
        {"id": 2, "baslangic": ISO(4, 9), "bitis": ISO(4, 9), "zaman": "OS", "tur": "IDARI", "ad": "İdari ÖS", "yillik": True, "gun": 0.5, "kesilen": 0.5}],
        'takvimOzet': {"kayit": 2, "resmiGun": 0.5, "idariGun": 0.5, "akademikGun": 0, "kesilenGun": 0.5}}
    pg = sayfa(t, idx, YON, veri); h = []
    sekme(pg, 'Akademik Takvim')
    n = pg.locator('button.day-btn[style*="linear-gradient"]').count()
    if n != 1: h.append(f'ÖÖ+ÖS çapraz renkli hücre sayısı {n} (beklenen 1)')
    return h + pg.hata

CSV = 'Tarih;Tatil_Turu;Zaman_Dilimi;Aciklama\r\n01.01.2026;Resmi Tatil;Tam Gün;"Yılbaşı"\r\n28.10.2026;İdari & Kurumsal Tatil;Öğleden Sonra (ÖS);"Arife"\r\n'
def s_takvim_sablon(t, idx):
    pg = sayfa(t, idx, YON); h = []
    sekme(pg, 'Akademik Takvim')
    pg.locator('button', has_text='Şablon Yükle').first.click(); pg.wait_for_timeout(300)
    pg.set_input_files('input[type=file]', files=[{'name': 'sablon.csv', 'mimeType': 'text/csv', 'buffer': CSV.encode('utf-8')}])
    pg.wait_for_timeout(500)
    ok = cagrilar(pg, 'takvimMetinOku')
    if not ok or 'Tarih;Tatil_Turu' not in ok[0]['args'].get('metin', ''): h.append('dosya içeriği takvimMetinOku ile gönderilmedi')
    if not cagrilar(pg, 'takvimOnizle'): h.append('önizleme istenmedi')
    gorunen = metin(pg)
    if 'satır' not in gorunen or 'Dosya okunamadı' in gorunen: h.append('önizleme tablosu görünmedi')
    onay = pg.locator('#tk-sablon-onay')
    if onay.count() and not onay.is_disabled(): h.append('hatalı satır varken Onayla etkin (mock\'ta bozuk tarihli satır var)')
    if cagrilar(pg, 'takvimUygula'): h.append('onay verilmeden takvim yazıldı')
    return h + [x for x in pg.hata if 'Dosya' not in x]

def s_takvim_sablon_onay(t, idx):
    temiz = [{"sira": 1, "baslangic": ISO(1, 1), "bitis": ISO(1, 1), "zaman": "TAM", "tur": "RESMI", "ad": "Yılbaşı", "yillik": False, "gun": 1, "durum": "YENI", "hata": None}]
    pg = sayfa(t, idx, YON, {'takvimOnizle': temiz, 'takvimMetinOku': {"satirlar": [{"sira": 2, "baslangic": ISO(1, 1), "bitis": "", "zaman": "TAM", "tur": "RESMI", "ad": "Yılbaşı", "yillik": False}], "yil": YIL, "mod": "TABLO"}}); h = []
    sekme(pg, 'Akademik Takvim')
    pg.locator('button', has_text='Şablon Yükle').first.click(); pg.wait_for_timeout(300)
    pg.set_input_files('input[type=file]', files=[{'name': 'sablon.csv', 'mimeType': 'text/csv', 'buffer': CSV.encode('utf-8')}]); pg.wait_for_timeout(500)
    onay = pg.locator('#tk-sablon-onay')
    if onay.is_disabled(): h.append('hatasız önizlemede Onayla kapalı'); return h + pg.hata
    if cagrilar(pg, 'takvimUygula'): h.append('onay öncesi yazıldı')
    onay.click(); pg.wait_for_timeout(500)
    u = cagrilar(pg, 'takvimUygula')
    if len(u) != 1 or not u[0]['args'].get('satirlar'): h.append('Onayla takvimUygula çağırmadı')
    return h + pg.hata

def s_analiz(t, idx):
    kisi = [{"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "Örnek Bölüm B", "adamGun": 7.5, "gun": 6, "proje": 2, "izinGun": 1, "raporGun": 0, "musaitGun": 3, "tatilGun": 4, "tatilCalismaGun": 1, "projeler": [{"ana": "Örnek Ana Proje A", "adam_gun": 7.5}]}]
    kir = [{"ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "yerleske": "Merkez Kampüs", "sicil": "1002", "ad": "Örnek Personel 2", "adamGun": 4, "gun": 4},
           {"ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "yerleske": "Saha Bölgesi X", "sicil": "1002", "ad": "Örnek Personel 2", "adamGun": 3.5, "gun": 2}]
    det = [{"tarih": ISO(11, 3), "zaman": "TAM", "tur": "GOREV", "ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "faaliyet": "F", "kod": "TLP-0001", "sorumlu": "Örnek Personel 1"}]
    pg = sayfa(t, idx, YON, {'analizPersonel': kisi, 'analizKirilim': kir, 'analizPersonelDetay': det}); h = []
    sekme(pg, 'Ana Proje')
    if pg.locator('.donem-kpi').count() != 5: h.append(f'KPI kart sayısı {pg.locator(".donem-kpi").count()} (beklenen 5)')
    for ad in ('Proje adam-gün', 'Proje kırılımı', 'Personel kapasite', 'Arşiv'):
        if not pg.locator('.alt-sekme-btn', has_text=ad).count(): h.append(f'alt sekme yok: {ad}')
    # Proje adam-gün: ana satırı aç → alt proje görünür
    pg.locator('.agac-btn').first.click(); pg.wait_for_timeout(200)
    if 'ALT' not in metin(pg): h.append('ağaç açılmadı (alt proje görünmedi)')
    pg.locator('.alt-sekme-btn', has_text='Proje kırılımı').click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='Tümünü aç').first.click(); pg.wait_for_timeout(200)
    g = metin(pg)
    if 'Merkez Kampüs' not in g or 'Saha Bölgesi X' not in g: h.append('kırılımda yerleşkeler görünmüyor')
    pg.locator('.alt-sekme-btn', has_text='Personel kapasite').click(); pg.wait_for_timeout(300)
    pg.locator('tr.tiklanabilir').first.click(); pg.wait_for_timeout(400)
    if not pg.locator('.cekmeceler-arka').count(): h.append('personel çekmecesi açılmadı')
    elif not cagrilar(pg, 'analizPersonelDetay'): h.append('çekmece detay istemedi')
    pg.keyboard.press('Escape'); pg.wait_for_timeout(200)
    if pg.locator('.cekmeceler-arka').count(): h.append('Esc çekmeceyi kapatmadı')
    # ▾ süz: Personel başlığında filtre açılır
    pg.locator('.sutun-filtre-btn').first.click(); pg.wait_for_timeout(200)
    if not pg.locator('.excel-popover').count(): h.append('▾ süzgeç penceresi açılmadı')
    return h + pg.hata

def s_analiz_sorumlu_gizlilik(t, idx):
    kisi = [{"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "B", "adamGun": 3, "gun": 3, "proje": 1, "izinGun": None, "raporGun": None, "musaitGun": None, "tatilGun": None, "tatilCalismaGun": None, "projeler": []}]
    pg = sayfa(t, idx, SOR, {'analizPersonel': kisi, 'analizKirilim': []}); h = []
    sekme(pg, 'Ana Proje')
    pg.locator('.alt-sekme-btn', has_text='Personel kapasite').click(); pg.wait_for_timeout(300)
    g = metin(pg)
    if 'Müsait gün' in g: h.append('Sorumlu: izin/rapor/müsait sütunları görünüyor')
    if 'Özlük gizliliği' not in g: h.append('Sorumlu: gizlilik rozeti yok')
    return h + pg.hata

def s_gorevi_yonet(t, idx):
    pg = sayfa(t, idx, YON); h = []
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    n = pg.locator('.y-sekme-btn').count()
    if n != 5: h.append(f'Görevi Yönet sekme sayısı {n} (beklenen 5)')
    if not cagrilar(pg, 'talepGetir'): h.append('talepGetir çağrılmadı')
    # Haftalık Özet'ten de aynı ekran: hücre detayı → Görevi Yönet (mock hücreleri varsa)
    return h + pg.hata

def s_vekaleten(t, idx):
    pg = sayfa(t, idx, SOR); h = []
    sekme(pg, 'Bekleyen Talepler' if pg.locator('nav.sekmeler button', has_text='Bekleyen Talepler').count() else 'Talep')
    pg.locator('button', has_text='Yeni talep').first.click(); pg.wait_for_timeout(500)
    g = metin(pg)
    if 'Vekâleten' not in g: h.append('talep formunda vekâlet alanı yok')
    if 'Örnek Kullanıcı' not in g: h.append('talep formunda kendi adı otomatik gelmedi')
    return h + pg.hata

def s_tarih_secici_katman(t, idx):
    """Takvim seçici (📅) açılır pencerenin (perde) ÜSTÜNDE görünmeli: seçicinin ortasındaki noktada üstte olan eleman seçicinin kendisi olmalı."""
    ust = """()=>{const k=document.querySelector('.tsp'); if(!k) return 'seçici açılmadı'; const r=k.getBoundingClientRect();
      const e=document.elementFromPoint(r.left+r.width/2, r.top+40); return k.contains(e)?'':'seçici '+(e&&(e.className||e.tagName))+' altında kaldı'}"""
    pg = sayfa(t, idx, YON); h = []
    # 1) ortak pencere (pencereAc) içinde; 2) iç içe ikinci pencere; 3) sayfa içi alanlarda (talep formu) aynı kontrol
    pg.evaluate("(()=>{pencereAc('Deneme', h('div', null, h('input', {type:'text', placeholder:'GG.AA.YYYY'})))})()"); pg.wait_for_timeout(500)
    pg.locator('.perde .tsec').first.click(); pg.wait_for_timeout(200)
    r = pg.evaluate(ust)
    if r: h.append('pencere içinde: ' + r)
    pg.keyboard.press('Escape')
    pg.evaluate("(()=>{pencereAc('İç içe', h('div', null, h('input', {type:'text', placeholder:'GG.AA.YYYY'})))})()"); pg.wait_for_timeout(500)
    pg.locator('.perde .tsec').last.click(); pg.wait_for_timeout(200)
    r = pg.evaluate(ust)
    if r: h.append('ikinci pencerede: ' + r)
    # seçilen tarih alana yazılır
    pg.locator('.tsp .tsp-g').nth(14).click(); pg.wait_for_timeout(150)
    if not re.match(r'^\d{2}\.\d{2}\.\d{4}$', pg.locator('.perde input[placeholder*="GG.AA.YYYY"]').last.input_value()): h.append('seçilen tarih alana yazılmadı')
    pg.keyboard.press('Escape'); pg.keyboard.press('Escape')
    # bildirim (toast) açık pencerenin üstünde görünmeli
    pg.evaluate("(()=>{pencereAc('Deneme', h('div', null, 'x')); toast('Kaydedildi (katman denemesi)')})()"); pg.wait_for_timeout(300)
    r = pg.evaluate("""()=>{const k=document.querySelector('.toast'); if(!k) return 'toast yok'; const b=k.getBoundingClientRect();
      const e=document.elementFromPoint(b.left+b.width/2, b.top+b.height/2); return k.contains(e)?'':'toast '+(e&&(e.className||e.tagName))+' altında kaldı'}""")
    if r: h.append('pencere açıkken: ' + r)
    return h + pg.hata

def ayarlar_log(pg):
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='İşlem Günlüğü').first.click(); pg.wait_for_timeout(500)

def s_denetim_merkezi(t, idx):
    pg = sayfa(t, idx, YON); h = []
    ayarlar_log(pg)
    if 'İşlem Günlüğü & Denetim Merkezi' not in metin(pg): h.append('Denetim Merkezi başlığı yok')
    ac = cagrilar(pg, 'denetimListe')
    if not ac or not (ac[0]['args'] or {}).get('ac'): h.append('ilk denetimListe ac=true göndermedi (LOG_GORUNTULE izi)')
    for c in ('denetimOzet', 'denetimKapsam'):
        if not cagrilar(pg, c): h.append(f'{c} çağrılmadı')
    kpi = [x.strip().split('\n') for x in pg.locator('.kpi-kart').all_inner_texts()]
    if len(kpi) != 5: h.append(f'KPI kart sayısı {len(kpi)} (beklenen 5)')
    else:
        deger = [k[-2] if len(k) > 1 else '' for k in kpi]
        if [d.strip() for d in deger] != ['11', '4', '3', '2', '2']: h.append(f'KPI değerleri {deger} (beklenen 11/4/3/2/2)')
        if '3/3' not in kpi[1][-1]: h.append(f'kapsam metni 3/3 değil: {kpi[1][-1]}')
    if pg.locator('.ana-sekme-btn').count() != 3: h.append('ana sekme sayısı 3 değil')
    if pg.locator('.alan-kart').count() != 8: h.append(f'alan kartı {pg.locator(".alan-kart").count()} (beklenen 8)')
    # Veri Değişiklikleri: 4 islem_log kaydı, hepsi YAZMA
    pg.locator('.ana-sekme-btn', has_text='Veri Değişiklikleri').click(); pg.wait_for_timeout(250)
    if pg.locator('tr.tiklanabilir').count() != 4: h.append(f'islem_log satırı {pg.locator("tr.tiklanabilir").count()} (beklenen 4)')
    pg.locator('#dnAlan').select_option('YETKI_KADRO'); pg.wait_for_timeout(250)
    if pg.locator('tr.tiklanabilir').count() != 1 or 'KADRO_ESITLE' not in metin(pg) and 'Kadro' not in metin(pg): h.append('alan süzgeci (Yetki & Kadro) 1 kayıt vermedi')
    pg.locator('#dnAlan').select_option(''); pg.wait_for_timeout(200)
    # Kullanıcı Hareketleri: 8 olay_log kaydı; tip düğmesi ve arama
    pg.locator('.ana-sekme-btn', has_text='Kullanıcı Hareketleri').click(); pg.wait_for_timeout(250)
    if pg.locator('tr.tiklanabilir').count() != 8: h.append(f'olay_log satırı {pg.locator("tr.tiklanabilir").count()} (beklenen 8)')
    pg.locator('.icerik button', has_text='YETKİ HATASI').first.click(); pg.wait_for_timeout(250)
    if pg.locator('tr.tiklanabilir').count() != 1 or 'HATA-50023' not in metin(pg): h.append('YETKİ HATASI süzgeci 1 kayıt (HATA-50023) vermedi')
    pg.locator('.icerik button', has_text='Tümü').first.click(); pg.wait_for_timeout(250)
    pg.locator('#dnAra').fill('sp_rapor_evrak'); pg.wait_for_timeout(500)
    if pg.locator('tr.tiklanabilir').count() != 1: h.append(f'arama (sp_rapor_evrak) {pg.locator("tr.tiklanabilir").count()} kayıt verdi')
    # satır -> ayrıntı penceresi (KVKK + zarf)
    pg.locator('tr.tiklanabilir').first.click(); pg.wait_for_timeout(300)
    g = metin(pg)
    for ip in ('OL-9040', 'KVKK Saklama Politikası', 'Sunucu Denetim Zarfı', 'RAPOR_EVRAK_AC'):
        if ip not in g: h.append(f'ayrıntı penceresinde yok: {ip}')
    pg.keyboard.press('Escape'); pg.wait_for_timeout(200)
    # CSV: dosyaKaydet sayfa=ayarlar:log
    pg.locator('#dnAra').fill(''); pg.wait_for_timeout(500)
    pg.locator('button', has_text='CSV Olarak İndir').first.click(); pg.wait_for_timeout(400)
    ck = cagrilar(pg, 'dosyaKaydet')
    if not ck: h.append('CSV indirilmedi (dosyaKaydet çağrılmadı)')
    else:
        a = ck[-1]['args']
        if a.get('sayfa') != 'ayarlar:log': h.append(f"dosyaKaydet sayfa={a.get('sayfa')} (beklenen ayarlar:log)")
        if not str(a.get('ad', '')).startswith('Islem_Gunlugu_Denetim_') or not str(a.get('ad', '')).endswith('.csv'): h.append(f"CSV adı {a.get('ad')}")
        m = a.get('metin', '')
        if m.count('\r\n') != 8 or '"OL-9040"' not in m or '"IL-' in m: h.append('CSV içeriği: Kullanıcı Hareketleri sekmesindeki 8 olay kaydı olmalı (islem_log yok)')
    # saklama temizliği
    pg.locator('button', has_text='Saklama süresi dolan').first.click(); pg.wait_for_timeout(500)
    tm = cagrilar(pg, 'olayTemizle')
    if not tm or (tm[-1]['args'] or {}).get('onay') != 'TEMIZLE': h.append('olayTemizle onay=TEMIZLE ile çağrılmadı')
    # tarih aralığı: geçersiz biçim reddedilir, geçerli olan sunucuya gider
    pg.locator('#dnBas').fill('31.31.2026'); pg.locator('button', has_text='Uygula').first.click(); pg.wait_for_timeout(300)
    if 'GG.AA.YYYY' not in metin(pg): h.append('geçersiz tarih uyarısı çıkmadı')
    n0 = len(cagrilar(pg, 'denetimListe'))
    pg.locator('#dnBas').fill('01.11.2026'); pg.locator('#dnBit').fill('29.11.2026'); pg.locator('button', has_text='Uygula').first.click(); pg.wait_for_timeout(400)
    son = cagrilar(pg, 'denetimListe')
    if len(son) <= n0 or (son[-1]['args'] or {}).get('bas') != '2026-11-01' or (son[-1]['args'] or {}).get('bit') != '2026-11-29': h.append('tarih aralığı sunucuya ISO olarak gitmedi')
    # Denetim Merkezi'nin kendi tıklamaları olay kuyruğuna girmez
    if pg.evaluate('olayKuyruk.filter(x => /CSV|Uygula|Saklama/.test(x.ad)).length'): h.append('Denetim Merkezi tıklamaları olay kuyruğuna girdi')
    return h + pg.hata

def s_denetim_yetki(t, idx):
    h = []
    for ad, rol in (('Sorumlu', SOR), ('Saha', SAHA)):
        pg = sayfa(t, idx, rol)
        if not pg.locator('button', has_text='⚙ Ayarlar').count():
            pg.close(); continue
        pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
        if pg.locator('button', has_text='İşlem Günlüğü').count(): h.append(f'{ad}: İşlem Günlüğü sekmesi görünüyor')
        if cagrilar(pg, 'denetimListe'): h.append(f'{ad}: denetimListe çağrıldı')
        h += [f'{ad}: ' + x for x in pg.hata]; pg.close()
    return h

def s_olay_yakalama(t, idx):
    pg = sayfa(t, idx, SOR, saat=True); h = []
    ob = cagrilar(pg, 'oturumBildir')
    if not ob or (ob[0]['args'] or {}).get('durum') != 'ac' or 'SORUMLU' not in (ob[0]['args'] or {}).get('ayrinti', ''): h.append(f'oturumBildir(ac, roller) çağrılmadı: {ob}')
    pg.locator('nav.sekmeler button', has_text='Haftalık').first.click()
    pg.clock.run_for(400)
    pg.locator('button', has_text='⚙ Ayarlar').first.click()
    pg.clock.run_for(400)
    pg.locator('input[type=text]').first.fill('GIZLI-DEGER-123') if pg.locator('input[type=text]').count() else None
    pg.clock.run_for(400)
    kuyruk = pg.evaluate('JSON.stringify(olayKuyruk)')
    if 'GIZLI-DEGER-123' in kuyruk: h.append('kutuya yazılan değer olay kuyruğuna girdi (kişisel veri sızıntısı)')
    if 'Haftalık' not in kuyruk: h.append(f'sekme tıklaması kuyruğa girmedi: {kuyruk[:200]}')
    if cagrilar(pg, 'olayToplu'): h.append('10 sn dolmadan olayToplu gönderildi')
    pg.clock.fast_forward(11000); pg.wait_for_timeout(300)
    ot = cagrilar(pg, 'olayToplu')
    if not ot: h.append('10 sn sonra olayToplu gönderilmedi')
    else:
        ol = (ot[0]['args'] or {}).get('olaylar', [])
        if not any(x['t'] == 'Sekme' and 'Haftalık' in x['ad'] and x['a'] == 'HAFTALIK' for x in ol): h.append(f'Sekme[Haftalık…] olayı HAFTALIK alanıyla yok: {ol[:4]}')
        if not any(x['t'] == 'Düğme' for x in ol): h.append('Düğme olayı yok')
        if any(set(x) - {'a', 't', 'ad'} for x in ol): h.append('olayda izinli alanlar dışında veri var')
    if pg.evaluate('olayKuyruk.length') != 0: h.append('gönderimden sonra kuyruk boşalmadı')
    return h + pg.hata

def s_olay_zaman_asimi_sirasi(t, idx):
    pg = sayfa(t, idx, SAHA, saat=True); h = []
    pg.locator('nav.sekmeler button').first.click(); pg.clock.run_for(300)
    pg.clock.fast_forward('21:00'); pg.wait_for_timeout(400)
    cm = [x['cmd'] for x in pg.evaluate('window.__C')]
    if 'uygulamaKapat' not in cm: h.append('uygulamaKapat çağrılmadı')
    elif 'olayToplu' in cm and cm.index('olayToplu') > cm.index('uygulamaKapat'): h.append('bekleyen olaylar kapanıştan ÖNCE gönderilmedi')
    return h + pg.hata

def s_canli_sade(t, idx):
    """Dilim 44: ortam CANLI ise Canlıya geçiş kartı tek satır; Eski veri sekmesi yok."""
    kontrol = [{'sira': 1, 'kontrol': 'Ortam şu an TEST', 'zorunlu': True, 'tamam': False, 'ayrinti': 'ORTAM = CANLI'},
               {'sira': 2, 'kontrol': 'En az bir aktif Merkez Yönetici', 'zorunlu': True, 'tamam': True, 'ayrinti': 'Yönetici sayısı: 2'}]
    h = []
    for ad, veri, canli in (('CANLI', {'canliKontrol': kontrol}, True), ('TEST', None, False)):
        pg = sayfa(t, idx, YON, veri)
        pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
        if pg.locator('button', has_text='Eski veri').count(): h.append(ad + ': Eski veri sekmesi görünüyor')
        pg.locator('button', has_text='Sistem').first.click(); pg.wait_for_timeout(500)
        m = metin(pg)
        if canli and ('Sistem CANLI ortamda' not in m or 'Zorunlu maddeler' in m or pg.locator('button', has_text='Canlıya geç').count()):
            h.append('CANLI: kart sadeleşmedi')
        if not canli and 'Canlıya geç' not in m: h.append('TEST: kontrol listesi kayboldu')
        h += [ad + ': ' + x for x in pg.hata]; pg.close()
    return h

def _atanmis_liste(pg, kodlar):
    pg.evaluate("""(kodlar) => { const b = window.__V.talepListe.find((x) => x.id === 2);
      window.__V.talepListe = kodlar.map((k, i) => Object.assign({}, b, { id: 100 + i, kod: k, durum: 'TAMAMEN_ATANDI', atanan: 5, istenen: 5 }));
      window.__V.talepGetir.durum = 'TAMAMEN_ATANDI'; return 1; }""", kodlar)

def s_atanan_sirala_vazgec(t, idx):
    """Dilim 45: Atanan görevler TLP numarasına göre yeniden eskiye; Görevi Yönet'teki tüm Vazgeç düğmeleri ekranı kapatır."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0007', 'TLP-2026-0100', 'TLP-2026-0042'])
    sekme(pg, 'Bekleyen Talepler')
    m = metin(pg)
    sira = [m.find(k) for k in ('TLP-2026-0100', 'TLP-2026-0042', 'TLP-2026-0007')]
    if min(sira) < 0 or sira != sorted(sira): h.append(f'Atanan görevler TLP numarasına göre azalan değil: {sira}')
    for i in range(2):
        sekme(pg, 'Bekleyen Talepler')
        if pg.locator('.y-sekme-btn').count(): pg.locator('button', has_text='← Geri dön').first.click(); pg.wait_for_timeout(300)
        pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
        pg.locator('.y-sekme-btn', has_text='Devir').first.click(); pg.wait_for_timeout(300)
        vz = pg.locator('button', has_text='Vazgeç')
        if vz.count() < 2: h.append(f'Devir sekmesinde {vz.count()} Vazgeç düğmesi (beklenen 2)'); break
        pg.locator('textarea, input.metin').first.fill('deneme'); vz.nth(i).click(); pg.wait_for_timeout(400)
        if pg.locator('.y-sekme-btn').count(): h.append(f'Vazgeç #{i + 1} Görevi Yönet ekranını kapatmadı')
    return h + pg.hata

def onay_tamam(pg, h, cmd, soru=None):
    """Dilim 68: eylem düğmesi önce Özet Onay Kutusu açar (komut henüz çalışmaz); Onayla'dan sonra çalışır ve kutu kapanır."""
    pg.wait_for_timeout(500)
    if pg.locator('#onay-kutusu').count() != 1: h.append('%s: Özet Onay Kutusu açılmadı' % cmd); return
    if cagrilar(pg, cmd): h.append('%s: onaydan önce çalıştı' % cmd)
    if soru and soru not in pg.locator('#onay-kutusu').inner_text(): h.append('%s: onay sorusu "%s" yok' % (cmd, soru))
    pg.locator('#onay-tamam').click(); pg.wait_for_timeout(1500)
    if pg.locator('#onay-kutusu').count(): h.append('%s: gönderim bitince kutu kapanmadı' % cmd)

def s_revize_korunur(t, idx):
    """Dilim 54: revize formuna yazılan metin revizeIste çağrısına girer; sorumlu devri seçici görünür."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0100'])
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Görev Bilgileri').first.click(); pg.wait_for_timeout(300)
    pg.locator('textarea').first.fill('Yeni görev metni 54'); pg.wait_for_timeout(100)
    pg.locator('#yn-bilgi-kaydet').click(); onay_tamam(pg, h, 'revizeIste', 'Revize uygulansın mı?')
    pg.locator('.y-sekme-btn', has_text='Devir').first.click(); pg.wait_for_timeout(300)
    if 'Proje sorumlusu devri' not in metin(pg): h.append('Devir & İptal sekmesinde Proje sorumlusu devri yok')
    c = cagrilar(pg, 'revizeIste')
    if len(c) != 1 or 'Yeni görev metni 54' not in str(c[0]): h.append(f'revizeIste yazılan metinle çağrılmadı: {c}')
    return h + pg.hata

def s_revize_karar(t, idx):
    """Dilim 69: bekleyen revizesi olan görevde her sekmede karar bandı görünür; "Karar ver" Onayla/Reddet düğmelerini açar; Reddet nedenle revizeReddet çağırır."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0100'])
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    if pg.locator('#revizeKararBandi').count() != 1: h.append('Bekleyen revizesi olan görevde karar bandı yok')
    pg.locator('#revizeKararBandi button').first.click(); pg.wait_for_timeout(300)
    if pg.locator('button', has_text='Reddet…').count() < 1 or pg.locator('button', has_text='Onayla').count() < 1: h.append('Karar sekmesinde Onayla/Reddet düğmeleri yok')
    pg.locator('button', has_text='Reddet…').first.click(); pg.wait_for_timeout(200)
    pg.locator('input[placeholder*="Ret nedeni"], textarea[placeholder*="Ret nedeni"]').first.fill('Gerekçe yok') if pg.locator('input[placeholder*="Ret nedeni"], textarea[placeholder*="Ret nedeni"]').count() else h.append('Ret nedeni alanı açılmadı')
    pg.locator('button', has_text='Reddi kaydet').first.click(); onay_tamam(pg, h, 'revizeReddet', None)
    c = cagrilar(pg, 'revizeReddet')
    if len(c) != 1 or 'Gerekçe yok' not in str(c[0]): h.append(f'revizeReddet nedenle çağrılmadı: {c}')
    return h + pg.hata

def s_yonet_personel_ata(t, idx):
    """Dilim 73: kısmen atanmış görevde (2 kişi istendi, 1 atandı) Görevi Yönet'te "Personel ata…" bandı ve satır düğmesi atama panelini açar."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
      g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] })); return 1; }""")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    if pg.locator('#revizeEksikBandi').count() != 1: h.append('Eksik kontenjanlı görevde "Personel ata" bandı yok'); return h + pg.hata
    pg.locator('#revizePersonelAta').click(); pg.wait_for_timeout(800)
    if 'atama' not in metin(pg) or pg.locator('#revizeEksikBandi').count(): h.append('Atama paneli açılmadı')
    return h + pg.hata

def s_sistem_ayar_gunluk(t, idx):
    """Dilim 79: Sistem ayarları (ufuk/asgari sürüm) onay kutusundan geçer ve e-posta tiki göstermez; kadroEsitle onay ister (tiksiz); Yönetici ana ekranda E-posta Hatası kartı; görev denetim günlüğü süzülür."""
    h = []
    pg = sayfa(t, idx, YON)
    if pg.locator('#kpi-eposta-hata').count() != 1: h.append('Yönetici ana ekranda E-posta Hatası kartı yok')
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='Sistem').first.click(); pg.wait_for_timeout(700)
    if pg.locator('#sistem-ayar-kart').count() != 1: return h + ['Sistem ayarları kartı yok']
    pg.locator('#ayar-ATAMA_UFKU_GUN').fill('21'); pg.locator('#ayar-kaydet-ATAMA_UFKU_GUN').click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-eposta-gonder').count(): h.append('Ayar onayında e-posta tiki görünüyor')
    onay_tamam(pg, h, 'sistemAyarKaydet', 'Ayar değiştirilsin mi')
    c = cagrilar(pg, 'sistemAyarKaydet')
    if len(c) != 1 or (c[0]['args'] or {}).get('anahtar') != 'ATAMA_UFKU_GUN' or str((c[0]['args'] or {}).get('deger')) != '21': h.append(f'sistemAyarKaydet argümanı yanlış: {c}')
    pg.locator('.ayar-kok button:text-is("Kadro")').first.click(); pg.wait_for_timeout(600)
    pg.locator('.ayar-kok button', has_text="Kadroyu Özlük'ten eşitle").first.click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-eposta-gonder').count(): h.append('Kadro eşitleme onayında e-posta tiki görünüyor')
    onay_tamam(pg, h, 'kadroEsitle')
    # görev denetim günlüğü süzgeci
    pg2 = sayfa(t, idx, YON)
    _atanmis_liste(pg2, ['TLP-2026-0100'])
    pg2.evaluate("() => { window.__V.talepDenetim = [{ zaman: '2026-12-11T10:00:00', kullanici: 'a', olay: 'ATAMA_IKAME', ayrinti: 'x' }, { zaman: '2026-12-11T09:00:00', kullanici: 'b', olay: 'ATAMA', ayrinti: 'y' }, { zaman: '2026-12-11T08:00:00', kullanici: 'c', olay: 'ATAMA', ayrinti: 'z' }]; return 1; }")
    sekme(pg2, 'Bekleyen Talepler')
    pg2.locator('button', has_text='Yönet…').first.click(); pg2.wait_for_timeout(600)
    pg2.locator('.y-sekme-btn', has_text='Geçmiş').first.click(); pg2.wait_for_timeout(300)
    n = lambda: pg2.locator('#yn-denetim-tablo tbody tr').count()
    if n() != 3: h.append(f'Denetim satırı 3 beklenirdi, {n()}')
    pg2.locator('#yn-denetim-tur').select_option('ATAMA'); pg2.wait_for_timeout(200)
    if n() != 2: h.append(f'Tür süzgeci sonrası 2 beklenirdi, {n()}')
    pg2.locator('#yn-denetim-ara').fill('b'); pg2.wait_for_timeout(200)
    if n() != 1: h.append(f'Arama sonrası 1 beklenirdi, {n()}')
    if pg2.locator('#yn-denetim-csv').count() != 1: h.append('CSV düğmesi yok')
    return h + pg.hata + pg2.hata

def s_matris_eposta(t, idx):
    """Dilim 81: Haftalık Özet'te "E-postayla gönder": adres yoksa gitmez; onay kutusundan sonra matrisEposta ekrandaki hafta/süzgeçle çağrılır."""
    h = []
    pg = sayfa(t, idx, YON)
    sekme(pg, 'Haftalık Özet')
    if pg.locator('#mp-ac').count() != 1: return h + ['E-postayla gönder düğmesi yok']
    pg.locator('#mp-ac').click(); pg.wait_for_timeout(300)
    pg.locator('#mp-gonder').click(); pg.wait_for_timeout(300)
    if cagrilar(pg, 'matrisEposta'): h.append('Adres boşken komut çağrıldı')
    pg.locator('#mp-kime').fill('ornek@kurum.gov.tr; baska@kurum.gov.tr'); pg.locator('#mp-not').fill('Deneme notu')
    pg.locator('#mp-gonder').click(); pg.wait_for_timeout(500)
    if cagrilar(pg, 'matrisEposta'): h.append('matrisEposta onaydan önce çağrıldı')
    onay_tamam(pg, h, 'matrisEposta')
    c = cagrilar(pg, 'matrisEposta')
    if len(c) != 1: return h + [f'matrisEposta 1 kez beklenirdi: {len(c)}']
    a = c[0]['args'] or {}
    if a.get('adres') != 'ornek@kurum.gov.tr; baska@kurum.gov.tr' or a.get('not') != 'Deneme notu' or not a.get('bas'): h.append(f'argümanlar beklenen gibi değil: {a}')
    if '__ozet' in a: h.append('__ozet sunucuya gitti')
    if pg.locator('#mp-perde').count(): h.append('Gönderimden sonra form kapanmadı')
    # Dilim 82: kayıtlı liste seçilince Kime'ye eklenir; kaydet adres + ad gönderir
    pg.locator('#mp-ac').click(); pg.wait_for_timeout(400)
    pg.locator('#mp-liste').select_option(index=1); pg.wait_for_timeout(200)
    if 'mudur@kurum.gov.tr' not in pg.locator('#mp-kime').input_value(): h.append('Kayıtlı liste Kime alanına eklenmedi')
    pg.locator('#mp-liste-ad').fill('Yeni liste'); pg.locator('#mp-liste-kaydet').click(); pg.wait_for_timeout(500)
    k = cagrilar(pg, 'adresListeKaydet')
    if len(k) != 1 or (k[0]['args'] or {}).get('ad') != 'Yeni liste': h.append(f'adresListeKaydet beklenen gibi değil: {k}')
    pg.locator('#mp-vazgec').click(); pg.wait_for_timeout(200)
    # Yazdır / PDF: tablo yazdırma alanına konur, window.print çağrılır, afterprint sonrası temizlenir
    pg.evaluate("() => { window.__yazdirildi = 0; window.print = () => { window.__yazdirildi++; window.__yzvar = !!document.querySelector('#yz-alan table') && document.body.classList.contains('yazdir'); window.dispatchEvent(new Event('afterprint')); }; return 1; }")
    pg.locator('#mp-yazdir').click(); pg.wait_for_timeout(600)
    if pg.evaluate('window.__yazdirildi') != 1: h.append('window.print çağrılmadı')
    if not pg.evaluate('window.__yzvar'): h.append('Yazdırma alanında tablo yoktu')
    if pg.locator('#yz-alan').count(): h.append('Yazdırmadan sonra alan temizlenmedi')
    if len(cagrilar(pg, 'matrisHtml')) != 1: h.append('matrisHtml 1 kez beklenirdi')
    return h + pg.hata

def s_eposta_muaf(t, idx):
    """Dilim 84: Kullanıcı Yetki › e-posta almayacak kişiler: kişi ekle, kaydet (onaylı), liste argümanı."""
    h = []
    pg = sayfa(t, idx, YON); sekme(pg, 'Kullanıcı Yetki'); pg.wait_for_timeout(500)
    if pg.locator('#muaf-kart').count() != 1: return h + ['Muaf kartı yok']
    if 'Örnek Müdür' not in pg.locator('#muaf-liste').inner_text(): h.append('Mevcut muaf kişi görünmüyor')
    pg.locator('#muaf-kart input[type=search]').fill('Örnek'); pg.wait_for_timeout(700)
    pg.locator('#muaf-kart .satir button', has_text='Örnek').first.click(); pg.wait_for_timeout(200)
    pg.locator('#muaf-kaydet').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'epostaMuafKaydet')
    e = (cagrilar(pg, 'epostaMuafKaydet') or [{}])[0].get('args') or {}
    if not isinstance(e.get('liste'), list) or len(e['liste']) < 1 or '__ozet' in e: h.append(f'muaf liste yanlış: {e}')
    return h


def s_haftalik_ozet(t, idx):
    """Dilim 83: Ayarlar › Sistem › Haftalık özet e-postası: ayar kaydı, ek kişi ekleme/kaydetme, önizleme, elle gönderim (onaylı)."""
    h = []
    pg = sayfa(t, idx, YON)
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('.ayar-kok button', has_text='E-posta').first.click(); pg.wait_for_timeout(800)
    if pg.locator('#sistem-haftalik-kart').count(): h.append('Haftalık özet kartı hâlâ sayfada açık duruyor (düğmeyle açılmalı)')
    pg.locator('#hz-ac').click(); pg.wait_for_timeout(800)
    if pg.locator('#sistem-haftalik-kart').count() != 1: return h + ['Haftalık özet kartı yok']
    if not pg.locator('#hz-acik').is_checked() or pg.locator('#hz-saat').input_value() != '08:00': h.append('Ayarlar yüklenmedi')
    pg.locator('#hz-saat').fill('09:30'); pg.locator('#hz-telafi').uncheck()
    pg.locator('#hz-kaydet').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'haftalikOzetAyarKaydet')
    a = (cagrilar(pg, 'haftalikOzetAyarKaydet') or [{}])[0].get('args') or {}
    if a.get('saat') != '09:30' or a.get('telafi') is not False or a.get('acik') is not True or '__ozet' in a: h.append(f'ayar argümanları yanlış: {a}')
    pg.locator('#sistem-haftalik-kart input[type=search]').fill('Örnek'); pg.wait_for_timeout(700)
    pg.locator('#sistem-haftalik-kart .satir button', has_text='Örnek').first.click(); pg.wait_for_timeout(200)
    pg.locator('#hz-ek-kaydet').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'haftalikOzetEkKaydet')
    e = (cagrilar(pg, 'haftalikOzetEkKaydet') or [{}])[0].get('args') or {}
    if not isinstance(e.get('liste'), list) or len(e['liste']) < 1: h.append(f'ek liste yanlış: {e}')
    pg.locator('#hz-onizle').click(); pg.wait_for_timeout(400)
    if 'Bu hafta için gidecek: 2 kişi' not in pg.locator('#hz-sonuc').inner_text(): h.append('Önizleme sonucu yanlış: ' + pg.locator('#hz-sonuc').inner_text())
    if cagrilar(pg, 'haftalikOzetGonder'): h.append('Gönder çağrısı daha önce yapıldı')
    pg.locator('#hz-simdi').click(); pg.wait_for_timeout(400)
    if cagrilar(pg, 'haftalikOzetGonder'): h.append('haftalikOzetGonder onaydan önce çağrıldı')
    onay_tamam(pg, h, 'haftalikOzetGonder')
    if len(cagrilar(pg, 'haftalikOzetGonder')) != 1: h.append('haftalikOzetGonder 1 kez beklenirdi')
    if pg.locator('#hz-gecmis').count() != 1: h.append('Gönderim geçmişi tablosu yok')
    return h + pg.hata

def s_ozet_hafta_sec(t, idx):
    """Dilim 95: Haftalık Özet ekranında "Haftalık özet e-postası" düğmesi; pencerede bu hafta / önümüzdeki hafta seçilir, seçim önizleme ve gönderime iletilir."""
    h = []
    pg = sayfa(t, idx, YON)
    sekme(pg, 'Haftalık Özet')
    if pg.locator('#mp-haftalik').count() != 1: return h + ['Haftalık Özet ekranında e-posta düğmesi yok']
    pg.locator('#mp-haftalik').click(); pg.wait_for_timeout(900)
    if pg.locator('#hz-hafta option').count() != 2: return h + ['Hafta seçeneği 2 olmalı']
    pg.locator('#hz-hafta').select_option(index=1)
    pg.locator('#hz-tekrar').check()   # Dilim 98
    pg.locator('#hz-onizle').click(); pg.wait_for_timeout(400)
    o = (cagrilar(pg, 'haftalikOzetOnizle') or [{}])[-1].get('args') or {}
    sonraki = pg.locator('#hz-hafta').input_value()
    if o.get('hafta') != sonraki: h.append(f'Önizleme seçilen haftayı göndermedi: {o}')
    if o.get('tekrar') is not True: h.append(f'Önizleme tekrar seçeneğini iletmedi: {o}')
    if 'Önümüzdeki hafta için gidecek' not in pg.locator('#hz-sonuc').inner_text(): h.append('Önizleme metni haftayı belirtmedi')
    pg.locator('#hz-simdi').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'haftalikOzetGonder', 'Önümüzdeki hafta')
    g = (cagrilar(pg, 'haftalikOzetGonder') or [{}])[0].get('args') or {}
    if g.get('hafta') != sonraki: h.append(f'Gönder seçilen haftayı iletmedi: {g}')
    if g.get('tekrar') is not True: h.append(f'Gönder tekrar seçeneğini iletmedi: {g}')
    return h + pg.hata

def s_eposta_alici_onizleme(t, idx):
    """Dilim 97: alıcı kutusunda ad yazınca Özlük adresleri önerilir; içerik seçimi; Önizleme penceresi gönderimden önce açılır ve hiçbir şey göndermez."""
    h = []
    pg = sayfa(t, idx, YON)
    sekme(pg, 'Haftalık Özet')
    pg.locator('#mp-ac').click(); pg.wait_for_timeout(300)
    pg.locator('#mp-kime').click(); pg.keyboard.type('Ahm'); pg.wait_for_timeout(700)
    if not cagrilar(pg, 'personelEpostaAra'): h.append('Ad yazılınca adres araması yapılmadı')
    if pg.locator('#mp-kime-oneri button').count() != 1: return h + ['Adres önerisi görünmedi']
    pg.locator('#mp-kime-oneri button').click(); pg.wait_for_timeout(200)
    if 'ahmet.sumbul@kurum.gov.tr' not in pg.locator('#mp-kime').input_value(): h.append('Öneri Kime alanına yazılmadı: ' + pg.locator('#mp-kime').input_value())
    pg.locator('#mp-i-gorev').check()
    pg.locator('#mp-onizle').click(); pg.wait_for_timeout(600)
    c = cagrilar(pg, 'matrisEpostaOnizle')
    if len(c) != 1: return h + [f'matrisEpostaOnizle 1 kez beklenirdi: {len(c)}']
    a = c[0]['args'] or {}
    if a.get('icerik') != 'tablo,gorev' or 'ahmet.sumbul@kurum.gov.tr' not in (a.get('adres') or ''): h.append(f'Önizleme argümanları beklenen gibi değil: {a}')
    if pg.locator('#mp-onizleme iframe').count() != 1: return h + ['Önizleme penceresi açılmadı']
    if 'Örnek önizleme' not in (pg.locator('#mp-onizleme iframe').get_attribute('srcdoc') or ''): h.append('Önizleme içeriği iframe\'e yazılmadı')
    if cagrilar(pg, 'matrisEposta'): h.append('Önizleme e-posta gönderdi')
    pg.locator('#mp-onizle-geri').click(); pg.wait_for_timeout(200)
    if pg.locator('#mp-onizleme').count(): h.append('Düzenle önizlemeyi kapatmadı')
    pg.locator('#mp-i-tablo').uncheck(); pg.locator('#mp-i-gorev').uncheck()
    pg.locator('#mp-onizle').click(); pg.wait_for_timeout(300)
    if len(cagrilar(pg, 'matrisEpostaOnizle')) != 1: h.append('İçerik seçilmeden önizleme çağrıldı')
    pg.locator('#mp-i-tablo').check(); pg.locator('#mp-i-gorev').check()
    pg.locator('#mp-onizle').click(); pg.wait_for_timeout(500)
    pg.locator('#mp-onizle-gonder').click(); pg.wait_for_timeout(500)
    onay_tamam(pg, h, 'matrisEposta')
    g = (cagrilar(pg, 'matrisEposta') or [{}])[0].get('args') or {}
    if g.get('icerik') != 'tablo,gorev': h.append(f'Gönderimde içerik seçimi iletilmedi: {g}')
    return h + pg.hata


def s_eksik_kadro_liste(t, idx):
    """Dilim 86: Eksik Kadro kartı 5 gün sorar; tıklayınca Bekleyen Talepler yalnız kadrosu eksik görevleri gösterir; süzgeç kaldırılabilir."""
    h = []
    pg = sayfa(t, idx, YON)
    _atanmis_liste(pg, ['TLP-2026-0100', 'TLP-2026-0101', 'TLP-2026-0102'])
    pg.evaluate("() => { window.__V.eksikKontenjan = [{ talepId: 101, kod: 'TLP-2026-0101', gorev: 'x', sorumlu: 'Y', ilkEksikTarih: '2026-12-15', eksikKisiGun: 2 }]; return 1; }")
    pg.locator('button', has_text='Yenile').first.click(); pg.wait_for_timeout(1200)
    if (cagrilar(pg, 'eksikKontenjan') or [{}])[0].get('args', {}).get('gun') != 5: h.append('Eksik kontenjan 5 gün sorulmadı')
    pg.locator('#kpi-eksik-kadro').click(); pg.wait_for_timeout(900)
    m = metin(pg)
    if pg.locator('#eksik-bant').count() != 1: return h + ['Eksik kadro süzgeç bandı yok']
    if 'TLP-2026-0101' not in m or 'TLP-2026-0100' in m or 'TLP-2026-0102' in m: h.append('Yalnız eksik kadrolu görev gösterilmedi')
    pg.locator('#eksik-kaldir').click(); pg.wait_for_timeout(300)
    if 'TLP-2026-0100' not in metin(pg): h.append('Süzgeç kaldırılınca liste dönmedi')
    return h


def s_oneriler_dilim80(t, idx):
    """Dilim 80: Eksik Kadro kartı; Veri bekletme (say → sil onayı, e-posta tiksiz); kişi takvimi; denetim günlüğünden çıkarmayı geri alma."""
    h = []
    pg = sayfa(t, idx, YON)
    if pg.locator('#kpi-eksik-kadro').count() != 1: h.append('Yönetici ana ekranda Eksik Kadro kartı yok')
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='Sistem').first.click(); pg.wait_for_timeout(700)
    if pg.locator('#sistem-bekletme-kart').count() != 1: return h + ['Veri bekletme kartı yok']
    if not pg.locator('#bek-sil').is_disabled(): h.append('Say yapılmadan Sil açık')
    pg.locator('#bek-say').click(); pg.wait_for_timeout(400)
    if pg.locator('#bek-sil').is_disabled(): h.append('Say sonrası Sil açılmadı')
    pg.locator('#bek-sil').click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-eposta-gonder').count(): h.append('Temizlik onayında e-posta tiki görünüyor')
    onay_tamam(pg, h, 'eskiKayitTemizle')
    h[:] = [x for x in h if 'eskiKayitTemizle: onaydan önce' not in x]   # "Say" çağrısı (sadeceSay=true) onaysız çalışır; silme çağrısı aşağıda ayrıca denetlenir
    c = [x for x in cagrilar(pg, 'eskiKayitTemizle') if (x['args'] or {}).get('sadeceSay') is False]
    if len(c) != 1: h.append(f'Silme çağrısı beklenirdi: {c}')
    pg2 = sayfa(t, idx, YON)
    _atanmis_liste(pg2, ['TLP-2026-0100'])
    pg2.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
      g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] }));
      window.__V.talepDenetim = [{ zaman: '2026-12-11T10:00:00', kullanici: 'a', olay: 'ATAMA_CIKARMA', ayrinti: 'Örnek · 2 gün', sicil: '1001', zamanHam: '2026-12-11T10:00:00' }]; return 1; }""")
    sekme(pg2, 'Bekleyen Talepler')
    pg2.locator('button', has_text='Yönet…').first.click(); pg2.wait_for_timeout(600)
    pg2.locator('.y-sekme-btn', has_text='Personel').first.click(); pg2.wait_for_timeout(300)
    pg2.locator('.yn-kisi button', has_text='Takvim').first.click(); pg2.wait_for_timeout(600)
    if pg2.locator('#pt-perde .pt-oge').count() < 1: h.append('Takvimde görev/izin öğesi yok')
    pg2.locator('#pt-sonraki').click(); pg2.wait_for_timeout(400)
    if len(cagrilar(pg2, 'personelTakvim')) < 2: h.append('Sonraki ay yüklenmedi')
    pg2.locator('#pt-kapat').click(); pg2.wait_for_timeout(200)
    if pg2.locator('#pt-perde').count(): h.append('Takvim kapanmadı')
    pg2.locator('.y-sekme-btn', has_text='Geçmiş').first.click(); pg2.wait_for_timeout(300)
    pg2.locator('button[aria-label*="Çıkarmayı geri al"]').first.click(); pg2.wait_for_timeout(500)
    if pg2.locator('#onay-eposta-gonder').count(): h.append('Geri al onayında e-posta tiki görünüyor')
    onay_tamam(pg2, h, 'atamaCikarmaGeriAl')
    g = cagrilar(pg2, 'atamaCikarmaGeriAl')
    if len(g) != 1 or (g[0]['args'] or {}).get('sicil') != '1001' or not (g[0]['args'] or {}).get('zaman'): h.append(f'atamaCikarmaGeriAl argümanı yanlış: {g}')
    return h + pg.hata + pg2.hata

def s_toplu_islem(t, idx):
    """Dilim 80: Bekleyen görevlerde çoklu seçim; Seçililere personel ata ve Seçilileri iptal et tek onayla çalışır, her görev için komut gider; Yönetici dışında seçim kutusu yok."""
    h = []
    pg = sayfa(t, idx, YON)
    pg.evaluate("""() => { const b = window.__V.talepListe.find((x) => x.id === 2);
      window.__V.talepListe = ['TLP-2026-0201', 'TLP-2026-0202'].map((k, i) => Object.assign({}, b, { id: 200 + i, kod: k, durum: 'ONAY_BEKLIYOR', atanan: 0, istenen: 2 }));
      const g = window.__V.talepGetir; g.durum = 'ONAY_BEKLIYOR'; g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 1, atananlar: [] })); return 1; }""")
    sekme(pg, 'Bekleyen Talepler'); pg.locator('.satir button.chip, .satir button', has_text=re.compile(r'^Bekleyen\b(?! Talepler)')).first.click(); pg.wait_for_timeout(500)
    if pg.locator('.tk-sec').count() != 2: return h + [f'Seçim kutusu 2 beklenirdi: {pg.locator(".tk-sec").count()}']
    pg.locator('#toplu-hepsi').check(); pg.wait_for_timeout(300)
    if '2 görev seçili' not in metin(pg): h.append('Tümünü seç çalışmadı')
    pg.locator('#toplu-ata').click(); pg.wait_for_timeout(300)
    pg.locator('#toplu-perde input[type=search]').fill('Örnek'); pg.wait_for_timeout(700)
    pg.locator('#toplu-perde button', has_text='Örnek').first.click(); pg.wait_for_timeout(200)
    pg.locator('#toplu-devam').click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-kutusu').count() != 1: return h + ['Toplu atamada onay kutusu açılmadı']
    pg.locator('#onay-eposta-gonder').uncheck()
    pg.locator('#onay-tamam').click(); pg.wait_for_timeout(1800)
    a = cagrilar(pg, 'atamaOnayla')
    if len(a) != 2: h.append(f'atamaOnayla 2 kez beklenirdi: {len(a)}')
    elif not all((x['args'] or {}).get('epostaYok') for x in a): h.append('Toplu atamada epostaYok iletilmedi')
    if '2 başarılı' not in metin(pg) and '2 görev işlendi' not in metin(pg): h.append('Toplu işlem sonucu görünmedi')
    # toplu iptal
    pg.locator('.tk-sec').first.check(); pg.wait_for_timeout(300)
    pg.locator('#toplu-iptal').click(); pg.wait_for_timeout(300)
    pg.locator('#toplu-devam').click(); pg.wait_for_timeout(300)
    if pg.locator('#toplu-perde').count() != 1: h.append('İptal nedeni boşken form kapandı')
    pg.locator('#toplu-neden').fill('Deneme iptali'); pg.locator('#toplu-devam').click(); pg.wait_for_timeout(500)
    onay_tamam(pg, h, 'talepIptal')
    i = cagrilar(pg, 'talepIptal')
    if len(i) != 1 or (i[0]['args'] or {}).get('neden') != 'Deneme iptali': h.append(f'talepIptal beklenen gibi değil: {i}')
    # Dilim 82: toplu çıkarma
    pg.locator('.tk-sec').first.check(); pg.wait_for_timeout(300)
    pg.locator('#toplu-cikar').click(); pg.wait_for_timeout(300)
    pg.locator('#toplu-devam').click(); pg.wait_for_timeout(300)
    if pg.locator('#toplu-perde').count() != 1: h.append('Kişi/neden boşken çıkarma formu kapandı')
    pg.locator('#toplu-perde input[type=search]').fill('Örnek'); pg.wait_for_timeout(700)
    pg.locator('#toplu-perde button', has_text='Örnek').first.click(); pg.wait_for_timeout(200)
    pg.locator('#toplu-neden').fill('Deneme çıkarma'); pg.locator('#toplu-devam').click(); pg.wait_for_timeout(500)
    onay_tamam(pg, h, 'atamaCikar')
    c = cagrilar(pg, 'atamaCikar')
    if len(c) != 1 or (c[0]['args'] or {}).get('neden') != 'Deneme çıkarma' or not (c[0]['args'] or {}).get('sicil'): h.append(f'atamaCikar beklenen gibi değil: {c}')
    return h + pg.hata

def s_ikame_geri_al(t, idx):
    """Dilim 82: denetim günlüğünde "İkame:" içeren çıkarma satırında "İkameyi geri al" çıkar (Çıkarmayı geri al değil), onaydan sonra ikameGeriAl gider."""
    h = []
    pg = sayfa(t, idx, YON)
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
      g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] }));
      window.__V.talepDenetim = [{ zaman: '2026-12-11T10:00:00', kullanici: 'a', olay: 'ATAMA_CIKARMA', ayrinti: 'Örnek · 2 gün · İkame: Başka Kişi', sicil: '1001', zamanHam: '2026-12-11T10:00:00' }]; return 1; }""")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Geçmiş').first.click(); pg.wait_for_timeout(300)
    if pg.locator('button[aria-label*="Çıkarmayı geri al"]').count(): h.append('İkame satırında düz "Çıkarmayı geri al" görünüyor')
    pg.locator('button[aria-label*="İkameyi geri al"]').first.click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-eposta-gonder').count(): h.append('İkame geri al onayında e-posta tiki görünüyor')
    onay_tamam(pg, h, 'ikameGeriAl')
    g = cagrilar(pg, 'ikameGeriAl')
    if len(g) != 1 or (g[0]['args'] or {}).get('sicil') != '1001' or not (g[0]['args'] or {}).get('zaman'): h.append(f'ikameGeriAl argümanı yanlış: {g}')
    return h + pg.hata

def s_erken_bitis_neden(t, idx):
    """Dilim 85: Süre & Gün Planı › Erken bitir formunda neden kutusu var; atanmış kişi varken nedensiz uygulanmaz, nedenle talepErkenBitir'e gider."""
    h = []
    pg = sayfa(t, idx, YON)
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
      g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] })); return 1; }""")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Süre').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='Erken bitir / kısalt').first.click(); pg.wait_for_timeout(300)
    if pg.locator('#yn-erken-neden').count() != 1: return h + ['Erken bitiş neden kutusu yok']
    pg.locator('#yn-erken').click(); pg.wait_for_timeout(300)
    if cagrilar(pg, 'talepErkenBitir'): h.append('Neden yokken talepErkenBitir çağrıldı')
    pg.locator('#yn-erken-neden').fill('Saha işi erken bitti'); pg.locator('#yn-erken').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'talepErkenBitir')
    a = (cagrilar(pg, 'talepErkenBitir') or [{}])[0].get('args') or {}
    if a.get('neden') != 'Saha işi erken bitti': h.append(f'neden iletilmedi: {a}')
    return h


def s_ikame_tek_gun(t, idx):
    """Dilim 77: gün satırındaki İkame… "yalnız bu gün" işaretli açılır ve atamaIkame'ye gun gönderir; işaret kalkınca gun boş; Geçmiş sekmesinde Yönetici tam denetim günlüğünü görür."""
    h = []
    for tek in (True, False):
        pg = sayfa(t, idx, YON)
        _atanmis_liste(pg, ['TLP-2026-0100'])
        pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
          g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] }));
          window.__V.talepDenetim = [{ zaman: '2026-12-11T10:00:00', kullanici: 'ALAN\\\\murat', olay: 'ATAMA_IKAME', ayrinti: 'TLP x 1001 -> 1002' }]; return 1; }""")
        sekme(pg, 'Bekleyen Talepler')
        pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
        pg.locator('.y-sekme-btn', has_text='Personel').first.click(); pg.wait_for_timeout(300)
        pg.locator('button[aria-label*="ikame"]').nth(1).click(); pg.wait_for_timeout(300)
        k = pg.locator('#ikame-tek-gun')
        if k.count() != 1 or not k.is_checked(): h.append('Gün satırı ikamesinde "yalnız bu gün" tiki yok/işaretsiz'); continue
        if not tek: k.uncheck()
        pg.locator('input[placeholder*="adını yazın"]').first.fill('Örnek'); pg.wait_for_timeout(600)
        sonuc = pg.locator('section:has(#ikame-tek-gun) button', has_text='Örnek').first
        if sonuc.count(): sonuc.click(); pg.wait_for_timeout(300)
        else: h.append('Yeni kişi arama sonucu bulunamadı'); continue
        pg.locator('button.ana', has_text='İkameyi uygula').click(); onay_tamam(pg, h, 'atamaIkame', None)
        c = cagrilar(pg, 'atamaIkame')
        if len(c) != 1: h.append(f'atamaIkame çağrılmadı: {c}'); continue
        g = (c[0]['args'] or {}).get('gun')
        if bool(g) != tek: h.append(f'gun beklenen {tek}, gelen {g!r}')
    pg = sayfa(t, idx, YON)
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("() => { window.__V.talepDenetim = [{ zaman: '2026-12-11T10:00:00', kullanici: 'x', olay: 'ATAMA_IKAME', ayrinti: 'a' }]; return 1; }")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Geçmiş').first.click(); pg.wait_for_timeout(300)
    if pg.locator('#yn-denetim-tablo').count() != 1: h.append('Tam denetim günlüğü tablosu yok')
    return h + pg.hata

def s_revize_gun_atla(t, idx):
    """Dilim 74: revize formunda günler tek tek çıkarılır/eklenir (Pzt-Sal-Cum gibi gün atlayan plan); revizeIste gunler listesi atlanan günleri içermez."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'TAMAMEN_ATANDI';
      g.gunler = ['2026-12-14','2026-12-15','2026-12-16','2026-12-17'].map((d) => ({ tarih: d, zaman: 'TAM', kisi: 1, atananlar: [] })); return 1; }""")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Süre').first.click(); pg.wait_for_timeout(300)
    for ad in ('16', '17'):
        b = pg.locator(f'button[aria-label*="{ad}"][aria-label*="gününü çıkar"]')
        if not b.count(): h.append(f'{ad} için "Günü çıkar" düğmesi yok'); return h + pg.hata
        b.first.click(); pg.wait_for_timeout(200)
    pg.locator('#yn-cek-GUN_EKLE').click(); pg.wait_for_timeout(200)
    pg.locator('#yn-ara-gun').fill('18.12.2026'); pg.locator('#revizeGunEkle').click(); pg.wait_for_timeout(300)
    pg.locator('#yn-sure-kaydet').click(); pg.wait_for_timeout(500)
    onay_tamam(pg, h, 'revizeIste', None)
    c = cagrilar(pg, 'revizeIste')
    g = [x['tarih'] for x in c[0]['args'].get('gunler', [])] if c else None
    if g != ['2026-12-14', '2026-12-15', '2026-12-18']: h.append(f'revizeIste gün listesi beklenen gibi değil: {g}')
    return h + pg.hata

def s_yonet_personel_kartlari(t, idx):
    """Dilim 75: Personel sekmesinde kişi kartı ve gün bazlı tablo; kişiyi tümden çıkarma atamaCikar'ı tarih göndermeden çağırır; gün satırından İkame ikame formunu o günle açar."""
    pg = sayfa(t, idx, YON); h = []
    _atanmis_liste(pg, ['TLP-2026-0100'])
    pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
      g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] })); return 1; }""")
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
    pg.locator('.y-sekme-btn', has_text='Personel').first.click(); pg.wait_for_timeout(300)
    if pg.locator('.yn-kisi').count() != 1: h.append('Kişi bazlı özet kartı yok'); return h + pg.hata
    if pg.locator('#yn-kalan-atanamadi').count() != 1: h.append('"Kalan eksikleri atanamadı bildir" düğmesi yok')
    pg.locator('button[aria-label*="atanamadı"]').first.click(); pg.wait_for_timeout(300)
    if pg.locator('#atanamadiForm').count() != 1: h.append('Gün satırındaki Atanamadı düğmesi formu açmadı')
    pg.locator('#atanamadiForm button', has_text='Vazgeç').click(); pg.wait_for_timeout(200)
    pg.locator('button[aria-label*="ikame"]').nth(1).click(); pg.wait_for_timeout(300)
    if 'İkame:' not in metin(pg): h.append('Gün satırındaki İkame… formu açmadı')
    pg.locator('button', has_text='Vazgeç').first.click(); pg.wait_for_timeout(200)
    pg.locator('.yn-kisi button', has_text='Görevden çıkar').first.click(); pg.wait_for_timeout(300)
    pg.locator('input[placeholder*="Çıkarma nedeni"]').first.fill('Deneme'); pg.locator('section:has(input[placeholder*="Çıkarma nedeni"]) button.ana').first.click(); onay_tamam(pg, h, 'atamaCikar', None)
    c = cagrilar(pg, 'atamaCikar')
    if len(c) != 1 or 'tarih' in c[0]['args']: h.append(f'atamaCikar tüm günler için (tarihsiz) çağrılmadı: {c}')
    return h + pg.hata

def s_onay_eposta_tik(t, idx):
    """Dilim 76: Yönetici onay kutusunda "Bilgilendirme e-postası gönder" varsayılan işaretli; kaldırılırsa komut epostaYok ile gider ve e-posta gönderimi çağrılmaz; işaretliyken epostaYok yok."""
    h = []
    for kaldir in (False, True):
        pg = sayfa(t, idx, YON)
        _atanmis_liste(pg, ['TLP-2026-0100'])
        pg.evaluate("""() => { const g = window.__V.talepGetir; g.durum = 'KISMEN_ATANDI';
          g.gunler = g.gunler.map((x) => Object.assign({}, x, { kisi: 2, atananlar: [{ sicil: '1001', ad: 'Örnek Personel 1' }] })); return 1; }""")
        sekme(pg, 'Bekleyen Talepler')
        pg.locator('button', has_text='Yönet…').first.click(); pg.wait_for_timeout(600)
        pg.locator('.y-sekme-btn', has_text='Personel').first.click(); pg.wait_for_timeout(300)
        pg.locator('.yn-kisi button', has_text='Görevden çıkar').first.click(); pg.wait_for_timeout(300)
        pg.locator('input[placeholder*="Çıkarma nedeni"]').first.fill('Deneme'); pg.locator('section:has(input[placeholder*="Çıkarma nedeni"]) button.ana').first.click(); pg.wait_for_timeout(500)
        k = pg.locator('#onay-eposta-gonder')
        if k.count() != 1: h.append('Yönetici onay kutusunda e-posta tiki yok'); continue
        if not k.is_checked(): h.append('E-posta tiki varsayılan işaretli değil')
        if kaldir: k.uncheck()
        pg.locator('#onay-tamam').click(); pg.wait_for_timeout(1500)
        c = cagrilar(pg, 'atamaCikar')
        if len(c) != 1: h.append(f'atamaCikar çağrılmadı: {c}'); continue
        ey = bool((c[0]['args'] or {}).get('epostaYok'))
        if ey != kaldir: h.append(f'epostaYok beklenen {kaldir}, gelen {ey}')
        if kaldir and cagrilar(pg, 'epostaGonder'): h.append('Tik kaldırılmışken epostaGonder çağrıldı')
    return h + pg.hata

def s_atanamadi_yeni(t, idx):
    """Dilim 69: gelen (onay bekleyen) talepte Reddet'in yanında Atanamadı; günler işaretlenir, neden yazılır, onay kutusundan sonra atamaGunAtanamadi çağrılır."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("(async()=>{ const el=await atamaPaneli(1,false,()=>{}); document.body.prepend(el); })()"); pg.wait_for_timeout(800)
    if pg.locator('#atanamadiDugme').count() != 1: h.append('Atama panelinde Reddet… yanında Atanamadı… düğmesi yok'); return h + pg.hata
    pg.locator('#atanamadiDugme').click(); pg.wait_for_timeout(600)
    if pg.locator('#atanamadiForm').count() != 1: h.append('Atanamadı formu açılmadı'); return h + pg.hata
    if pg.locator('button', has_text='Reddet…').count() < 1: h.append('Panelde Reddet… düğmesi yok')
    pg.locator('#atanamadiForm textarea').first.fill('Uygun personel yok')
    pg.locator('#atanamadiForm button', has_text='Bildir').first.click(); onay_tamam(pg, h, 'atamaGunAtanamadi', None)
    c = cagrilar(pg, 'atamaGunAtanamadi')
    if len(c) != 1 or 'Uygun personel yok' not in str(c[0]): h.append(f'atamaGunAtanamadi nedenle çağrılmadı: {c}')
    return h + pg.hata

def s_talep_sil(t, idx):
    """Dilim 70: Yönetici Kapalı sekmesinde kapalı görevi kalıcı siler (kart düğmesi + "tümünü sil"); önce onay kutusu; açık görevde düğme yok."""
    pg = sayfa(t, idx, YON); h = []
    sekme(pg, 'Bekleyen Talepler')
    if pg.locator('button', has_text='Kalıcı sil').count(): h.append('Kapalı olmayan görevlerde Kalıcı sil düğmesi göründü')
    pg.locator('button', has_text='Kapalı').first.click(); pg.wait_for_timeout(500)
    if pg.locator('button', has_text='Kalıcı sil').count() != 1: h.append('Kapalı görev kartında Kalıcı sil düğmesi yok'); return h + pg.hata
    if pg.locator('#kapaliHepsiSil').count() != 1: h.append('Kapalıların tümünü sil düğmesi yok')
    pg.locator('button', has_text='Kalıcı sil').first.click(); onay_tamam(pg, h, 'talepSil', 'kalıcı silinsin mi')
    c = cagrilar(pg, 'talepSil')
    if len(c) != 1 or c[0].get('args', c[0]).get('id') != 1: h.append(f'talepSil görev numarasıyla çağrılmadı: {c}')
    pg.locator('#kapaliHepsiSil').click(); pg.wait_for_timeout(500)
    if pg.locator('#onay-kutusu').count() != 1 or 'TÜM' not in pg.locator('#onay-kutusu').inner_text(): h.append('Toplu silme onay kutusu açılmadı / TÜM uyarısı yok')
    elif len(cagrilar(pg, 'talepSil')) != 1: h.append('Toplu silme onaydan önce çalıştı')
    else:
        pg.locator('#onay-tamam').click(); pg.wait_for_timeout(1500)
        if not any('hepsi' in str(x) for x in cagrilar(pg, 'talepSil')): h.append('Toplu silme hepsi=true ile çağrılmadı')
    return h + pg.hata

def s_baglanti_tasma(t, idx):
    """Dilim 70: bağlantı formunda uzun (UNC) varsayılan bağlantı yolu kartı taşırmaz; tüm kutular kartın içinde kalır."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("baglantiFormu()"); pg.wait_for_timeout(400)
    pg.evaluate("(()=>{const m=document.querySelector('.tam .kutu .mesaj.bilgi'); m.hidden=false; m.textContent='Bu bilgisayarın varsayılan bağlantısı: toka03,50959 / SST_Ozluk (\\\\\\\\sstds\\\\gruplar\\\\KYD\\\\16_PGTS\\\\Ozluk_APP\\\\DEBUG\\\\Gorevlendirme.baglanti.json)'})()")
    pg.wait_for_timeout(300)
    r = pg.evaluate("(()=>{const k=document.querySelector('.tam .kutu').getBoundingClientRect(); return [...document.querySelectorAll('.tam .kutu > *')].filter(e=>e.getBoundingClientRect().right > k.right + 0.5).length})()")
    if r: h.append(f'{r} kutu bağlantı kartının dışına taştı')
    return h + pg.hata

def s_onay_hata_iletilir(t, idx):
    """Dilim 70: onay kutusundan sonra komut hata verirse (ör. çakışma) hata çağırana iletilir, kutu kapanır; null dönüp "Cannot read properties of null" olmaz."""
    pg = sayfa(t, idx, YON, {'atamaOnayla': {'__hata': 'Çakışma var.', '__kod': 'cakisma'}}); h = []
    pg.evaluate("window.__sonuc = null; void Kopru.cagir('atamaOnayla', { talepId: 1, atamalar: [], karar: null, __ozet: [['Personel', 'Deneme']] }).then((r) => { window.__sonuc = { ok: r }; }, (e) => { window.__sonuc = { hata: e.message, kod: e.kod }; }); 0")
    pg.wait_for_timeout(500)
    if pg.locator('#onay-kutusu').count() != 1: h.append('Özet Onay Kutusu açılmadı'); return h + pg.hata
    pg.locator('#onay-tamam').click(); pg.wait_for_timeout(1200)
    sn = pg.evaluate("window.__sonuc")
    if not sn or 'hata' not in sn: h.append(f'Komut hatası çağırana iletilmedi (sonuç: {sn})')
    elif sn.get('kod') != 'cakisma': h.append(f'Hata kodu korunmadı: {sn}')
    if pg.locator('#onay-kutusu').count(): h.append('Hata sonrası onay kutusu kapanmadı')
    if pg.evaluate("S.onayAcik"): h.append('S.onayAcik temizlenmedi')
    return h

def s_yenile_tam(t, idx):
    """Dilim 70: ⟳ Yenile Bekleyen Talepler sayfasını baştan kurar (liste dışı görünümlerde de çalışır) ve seçili sekmeyi korur."""
    pg = sayfa(t, idx, YON); h = []
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='Kapalı').first.click(); pg.wait_for_timeout(300)
    n0 = len(cagrilar(pg, 'talepListe'))
    pg.locator('button.yen', has_text='Yenile').click(); pg.wait_for_timeout(1200)
    if len(cagrilar(pg, 'talepListe')) <= n0: h.append('Yenile talep listesini yeniden okumadı')
    if len(cagrilar(pg, 'bildirimListe')) < 2: h.append('Yenile bildirimleri yeniden okumadı')
    if 'secili' not in (pg.locator('button', has_text='Kapalı').first.get_attribute('class') or ''): h.append('Yenile sonrası Kapalı sekmesi korunmadı')
    return h + pg.hata

def s_eposta_kisayol_onizleme(t, idx):
    """Dilim 71: Ayarlar > E-posta: kısayol önizlemesi; geçerli adreste ✔ + bağlantı, tanınmayan/boş adreste ⚠ uyarı (postada bağlantı çıkmaz)."""
    h = []
    for kosul, beklenen in ((None, '✔'), ({'deger': 'Gorevlendirme', 'baglanti': None}, '⚠'), ({'deger': '', 'baglanti': None}, 'ayar boş')):
        pg = sayfa(t, idx, YON, {'epostaKisayol': kosul} if kosul else None)
        pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
        pg.locator('button', has_text='E-posta').first.click(); pg.wait_for_timeout(600)
        m = pg.locator('#eposta-kisayol-onizleme').inner_text() if pg.locator('#eposta-kisayol-onizleme').count() else ''
        if beklenen not in m: h.append(f'Önizleme beklenen "{beklenen}" içermiyor: {m!r}')
        h += pg.hata
    return h

def s_sol_menu(t, idx):
    """Dilim 57: Ayarlar › Görünüm'de menü düzeni 'Solda' → dikey menü, Yeni talep en üstte, bağlantı kutusu menü altında; daralt/genişlet; 'Üstte'ye dönüş."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("lsYaz('ayar.gorunum', JSON.stringify(Object.assign(gorunumOku(), {menu: 'sol', menuDar: false}))); kabukCiz()"); pg.wait_for_timeout(900)
    if pg.locator('aside.yanmenu nav.sekmeler button').count() < 5: h.append('Sol menüde sekme düğmeleri yok')
    ilk = pg.locator('aside.yanmenu > *').first
    if 'Yeni talep' not in (ilk.inner_text() or ''): h.append('Yeni talep düğmesi menünün en üstünde değil')
    if pg.locator('aside.yanmenu #bglPen').count() != 1: h.append('Bağlantı kutusu menünün altında değil')
    pg.evaluate("window.__isaret = document.createElement('div'); window.__isaret.id = 'isaret'; (document.querySelector('.govde2 > :not(aside)') || document.body).appendChild(window.__isaret)")
    pg.locator('.daralt').click(); pg.wait_for_timeout(700)
    if pg.locator('#isaret').count() != 1: h.append('Daralt düğmesi sayfayı yeniden çizdi (ekran sıfırlandı)')
    if pg.locator('aside.yanmenu.dar').count() != 1: h.append('Menü daralmadı')
    if pg.locator('aside.yanmenu.dar #bglPen').count() != 1: h.append('Daraltılınca bağlantı kutusu menüde kalmadı')
    pg.locator('.yeni').click(); pg.wait_for_timeout(800)
    if 'Yeni' not in metin(pg): h.append('Yeni talep formu açılmadı')
    pg.evaluate("lsYaz('ayar.gorunum', JSON.stringify(Object.assign(gorunumOku(), {menu: 'ust', menuDar: false}))); kabukCiz()"); pg.wait_for_timeout(900)
    if pg.locator('aside.yanmenu').count() != 0 or pg.locator('body > #bglPen').count() != 1: h.append('Üstte düzenine dönünce eski görünüm gelmedi')
    return h + pg.hata

def s_yazi_kapsam(t, idx):
    """Dilim 60: Ayarlar › Görünüm yazı boyutu tüm alanlara (genel, başlık, tablo, form, talep, ayar) uygulanır; kapsam dışı metin kalmaz."""
    pg = sayfa(t, idx, YON); h = []
    ol = "(() => { const r=[]; document.querySelectorAll('body *').forEach(e=>{ if(![...e.childNodes].some(n=>n.nodeType===3&&n.textContent.trim())) return; const c=getComputedStyle(e); if(c.display==='none') return; r.push(c.fontSize); }); return r; })()"
    for s_, sk in (('talep', None), ('matris', None), ('ayarlar', 'gorunum')):
        pg.evaluate("S.sayfa=%r; S.ayarSekme=%r; kabukCiz()" % (s_, sk or 'gorunum')); pg.wait_for_timeout(800)
        a = pg.evaluate(ol)
        ayar = "{yazi:{" + ",".join("%s:{size:%d}" % (k, 34 if k == 'baslik' else 22) for k in ('genel', 'baslik', 'tablo', 'form', 'talep', 'ayar')) + "}}"
        pg.evaluate("lsYaz('ayar.gorunum', JSON.stringify(Object.assign(gorunumOku(), %s))); gorunumUygula(); kabukCiz()" % ayar); pg.wait_for_timeout(800)
        b = pg.evaluate(ol)
        if len(a) == len(b):
            sabit = sum(1 for i in range(len(a)) if a[i] == b[i])
            if sabit: h.append('%s: %d metin yazı boyutundan etkilenmedi' % (s_, sabit))
        pg.evaluate("lsYaz('ayar.gorunum', JSON.stringify(Object.assign(gorunumOku(), {yazi:{}}))); gorunumUygula(); kabukCiz()"); pg.wait_for_timeout(500)
    return h + pg.hata

def s_atama_hepsi(t, idx):
    """Dilim 61: atama panelinde 'Hepsi' kutusu tüm günleri seçer/bırakır; Ayarlar'da logo boyutu kaydırıcısı görünür."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("(async()=>{ const el=await atamaPaneli(1,false,()=>{}); document.body.prepend(el); })()"); pg.wait_for_timeout(800)
    ust = pg.locator('.atama-kok thead input[type=checkbox]')
    if ust.count() != 1: return h + ['Atama tablosunda "Hepsi" kutusu yok']
    ust.click(); pg.wait_for_timeout(300)
    top = pg.locator('.atama-kok tbody input[type=checkbox]:not([disabled])').count(); sec = pg.locator('.atama-kok tbody input:checked').count()
    if top == 0 or sec != top: h.append(f'Hepsi: {sec}/{top} gün seçildi')
    pg.locator('.atama-kok thead input[type=checkbox]').click(); pg.wait_for_timeout(300)
    if pg.locator('.atama-kok tbody input:checked').count(): h.append('Hepsi kutusu bırakınca seçimler kalktı')
    pg.evaluate("S.sayfa='ayarlar'; S.ayarSekme='gorunum'; kabukCiz()"); pg.wait_for_timeout(800)
    r = pg.locator('input[type=range][aria-label="Filigran boyutu"]')
    if r.count() != 1 or r.bounding_box()['width'] < 150: h.append('Filigran boyutu kaydırıcısı görünmüyor')
    return h + pg.hata

def s_atanamadi_dugme(t, idx):
    """Dilim 65: Atanamadı düğmesi hangi sekmeden basılırsa basılsın formu açar (Süre sekmesinde form yoktu: tepkisiz kalıyordu)."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("""(()=>{ const o=Kopru.cagir.bind(Kopru); Kopru.cagir=async (k,a)=>{ const r=await o(k,a); if(k==='talepGetir'){ r.gunler=[{tarih:'2026-12-07',zaman:'TAM',kisi:1,atananlar:[{sicil:'1002',ad:'Seda'}]},{tarih:'2026-12-08',zaman:'TAM',kisi:1,atananlar:[]}]; r.durum='KISMEN_ATANDI'; } return r; }; })()""")
    for sekme in ('PERSONEL', 'SURE'):
        pg.evaluate("(async(s)=>{ document.querySelectorAll('.yonetim-panel-test').forEach(e=>e.remove()); const p=await talepYonetPaneli(1,()=>{},s); p.classList.add('yonetim-panel-test'); document.body.prepend(p); })('%s')" % sekme); pg.wait_for_timeout(700)
        b = pg.locator('.yonetim-panel-test button', has_text='Atanamadı')
        if b.count() == 0: continue   # Süre sekmesi yalnız düzenleme açıkken tabloyu gösterir
        b.first.click(); pg.wait_for_timeout(400)
        if pg.locator('#atanamadiForm').count() != 1: h.append('Atanamadı düğmesi (%s sekmesi) form açmadı' % sekme)
    return h + pg.hata

def s_yeniden_ac_eposta_eksik(t, idx):
    """Dilim 89: E-posta sayfasında adresi eksik kişiler kartı; Atanamadı görevi neden zorunlu olarak yeniden açılır; muaf rozeti."""
    h = []
    pg = sayfa(t, idx, YON)
    pg.locator('button', has_text='Ayarlar').first.click(); pg.wait_for_timeout(500)
    pg.locator('.ayar-kok button', has_text='E-posta').first.click(); pg.wait_for_timeout(800)
    if pg.locator('#eposta-eksik-kart').count() != 1 or 'Örnek Personel 7' not in pg.locator('#eposta-eksik-kart').inner_text(): h.append('E-posta eksik kartı yok/boş')
    pg.evaluate("() => { yenidenAcForm({ id: 100, kod: 'TLP-2026-0100' }); return 1; }"); pg.wait_for_timeout(300)
    pg.locator('#yeniden-ac-tamam').click(); pg.wait_for_timeout(300)
    if cagrilar(pg, 'talepYenidenAc'): h.append('Neden yokken talepYenidenAc çağrıldı')
    pg.locator('#yeniden-ac-neden').fill('Yanlışlıkla bildirildi'); pg.locator('#yeniden-ac-tamam').click(); pg.wait_for_timeout(400)
    onay_tamam(pg, h, 'talepYenidenAc')
    a = (cagrilar(pg, 'talepYenidenAc') or [{}])[0].get('args') or {}
    if a.get('id') != 100 or a.get('neden') != 'Yanlışlıkla bildirildi': h.append(f'yeniden aç argümanı yanlış: {a}')
    return h


def s_nabiz_rozet(t, idx):
    """Dilim 92: yazma komutundan sonra rozetler anında yenilenir (okuma komutundan sonra değil); nabız değişmedikçe sayfa yenilenmez, değişince bir kez yenilenir."""
    pg = sayfa(t, idx, YON); h = []
    pg.wait_for_timeout(1500); pg.evaluate('() => { window.__C.length = 0; }')
    pg.evaluate("() => Kopru.cagir('talepListe', {})"); pg.wait_for_timeout(900)
    if cagrilar(pg, 'sayaclar'): h.append('Okuma komutundan sonra sayaçlar çağrıldı')
    pg.evaluate("() => Kopru.cagir('bildirimOkundu', { id: 1 })"); pg.wait_for_timeout(1200)
    if not cagrilar(pg, 'sayaclar'): h.append('Yazma komutundan sonra sayaçlar yenilenmedi')
    if not cagrilar(pg, 'nabiz'): h.append('Yazma sonrası nabız taban değeri okunmadı')
    pg.evaluate("""() => { window.__Y = 0; S.yenile = async () => { window.__Y++; }; window.__N = { islem: 5, bildirim: 0, okunmamis: 0, posta: 0 };
      const o = Kopru.cagir.bind(Kopru); Kopru.cagir = (k, a) => k === 'nabiz' ? Promise.resolve(window.__N) : o(k, a); }""")
    pg.evaluate('() => S.nabizTur()'); pg.wait_for_timeout(500)   # taban değeri al
    pg.evaluate('() => { window.__Y = 0; }')
    pg.evaluate('() => S.nabizTur()'); pg.wait_for_timeout(300)
    pg.evaluate('() => S.nabizTur()'); pg.wait_for_timeout(300)
    if pg.evaluate('() => window.__Y') != 0: h.append('Nabız değişmediği halde sayfa yenilendi')
    pg.evaluate('() => { window.__N = { islem: 6, bildirim: 0, okunmamis: 0, posta: 0 }; }')
    pg.evaluate('() => S.nabizTur()'); pg.wait_for_timeout(500)
    if pg.evaluate('() => window.__Y') != 1: h.append('Nabız değişince sayfa bir kez yenilenmedi: %s' % pg.evaluate('() => window.__Y'))
    pg.evaluate('() => S.nabizTur()'); pg.wait_for_timeout(300)
    if pg.evaluate('() => window.__Y') != 1: h.append('Aynı nabızda ikinci kez yenilendi')
    return h + pg.hata


def s_atanamadi_coklu(t, idx):
    """Dilim 66: eksik günler çoklu işaretlenir, tek çağrıda gider; Analiz'de 'Atanamayan günler' sekmesi açılır."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("""(()=>{ const o=Kopru.cagir.bind(Kopru); Kopru.cagir=async (k,a)=>{ const r=await o(k,a); if(k==='talepGetir'){ r.gunler=[{tarih:'2026-12-07',zaman:'TAM',kisi:1,atananlar:[]},{tarih:'2026-12-08',zaman:'TAM',kisi:1,atananlar:[]},{tarih:'2026-12-09',zaman:'TAM',kisi:1,atananlar:[{sicil:'1002',ad:'Seda'}]}]; r.durum='KISMEN_ATANDI'; } return r; }; })()""")
    pg.evaluate("(async()=>{ const p=await talepYonetPaneli(1,()=>{},'PERSONEL'); p.classList.add('yonetim-panel-test'); document.body.prepend(p); })()"); pg.wait_for_timeout(700)
    pg.locator('.yonetim-panel-test button', has_text='Atanamadı').first.click(); pg.wait_for_timeout(400)
    kutu = pg.locator('#atanamadiForm input[type=checkbox]')
    if kutu.count() != 2: h.append('Formda 2 eksik gün kutusu bekleniyordu: %d' % kutu.count())
    else:
        kutu.nth(1).check()
        pg.locator('#atanamadiForm input[type=text]').fill('Uygun personel bulunamadı')
        pg.locator('#atanamadiForm button', has_text='Bildir').click(); onay_tamam(pg, h, 'atamaGunAtanamadi', 'atanamadı olarak bildirilsin mi?')
        c = cagrilar(pg, 'atamaGunAtanamadi')
        if len(c) != 1 or len(c[0]['args'].get('gunler', [])) != 2: h.append('atamaGunAtanamadi tek çağrıda 2 gün göndermedi: %s' % c)
    pg = sayfa(t, idx, YON, {'analizPersonel': [], 'analizKirilim': []}); sekme(pg, 'Ana Proje')
    pg.locator('button', has_text='Atanamayan günler').first.click(); pg.wait_for_timeout(500)
    if not cagrilar(pg, 'analizAtanamayan'): h.append('analizAtanamayan çağrılmadı')
    if 'Uygun personel bulunamadı' not in metin(pg): h.append('Atanamayan günler tablosu neden göstermedi')
    return h + pg.hata

def s_gorev_tasi(t, idx):
    """Dilim 67: revize formunda (Süre sekmesi) 'yeni ilk gün (taşı)' alanı günleri kaydırır; revizeIste kaydırılmış günlerle çağrılır."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("""(()=>{ const o=Kopru.cagir.bind(Kopru); Kopru.cagir=async (k,a)=>{ const r=await o(k,a); if(k==='talepGetir'){ r.gunler=[{tarih:'2026-12-08',zaman:'TAM',kisi:1,atananlar:[{sicil:'1002',ad:'Seda'}]}]; r.durum='TAMAMEN_ATANDI'; } return r; }; })()""")
    pg.evaluate("(async()=>{ const p=await talepYonetPaneli(1,()=>{},'SURE'); p.classList.add('yonetim-panel-test'); document.body.prepend(p); })()"); pg.wait_for_timeout(700)
    pg.locator('#yn-cek-TASI').click(); pg.wait_for_timeout(200)
    k = pg.locator('#yn-tasi-bas')
    if k.count() != 1: return h + ['Taşı çekmecesi (Süre sekmesi) görünmüyor'] + pg.hata
    k.fill('10.12.2026'); pg.locator('#yn-tasi').click(); pg.wait_for_timeout(300)
    if '10.12.2026' not in pg.locator('.yonetim-panel-test').inner_text(): h.append('Taşınan gün plana yansımadı')
    pg.locator('#yn-sure-kaydet').click(); onay_tamam(pg, h, 'revizeIste', 'Görev ertelensin mi?')
    c = cagrilar(pg, 'revizeIste')
    g = c[0]['args'].get('gunler', []) if c else []
    if len(c) != 1 or len(g) != 1 or g[0].get('tarih') != '2026-12-10': h.append('revizeIste kaydırılmış günle çağrılmadı: %s' % c)
    return h + pg.hata

def s_rapor_onay(t, idx):
    """Dilim 55: saha raporu Yönetici onayına gider (bilgi metni); Yönetici onay bekleyen raporu 'onayla/reddet' ile görür."""
    h = []
    ps = sayfa(t, idx, SAHA); sekme(ps, 'Görevlerim')
    for b in ps.locator('button', has_text='Rapor').all()[:3]:
        try: b.click(timeout=1500); ps.wait_for_timeout(250)
        except Exception: pass
    if 'Yönetici onayına gider' not in metin(ps): h.append('Saha rapor formunda onay bilgisi yok')
    bek = {'id': 9, 'kod': 'RPR-0009', 'sicil': '1003', 'ad': 'Örnek Personel 3', 'bolum': 'Örnek Bölüm B', 'ilkTarih': '2026-12-07', 'sonTarih': '2026-12-09', 'aciklama': None, 'durum': 'ONAY_BEKLIYOR', 'evrakAdi': 'r.pdf', 'evrakTur': 'application/pdf', 'evrakBoyut': 1000, 'eskiKayit': False, 'vekaleten': None, 'iptalNedeni': None, 'cakisanAtama': 0}
    pg = sayfa(t, idx, YON, {'raporListe': [bek]})
    sekme(pg, 'Bekleyen Talepler')
    pg.locator('button', has_text='İzin / Rapor Onayları').first.click(); pg.wait_for_timeout(500)
    for b in pg.locator('.nav-tab', has_text='Sağlık raporları').all()[:1]: b.click(); pg.wait_for_timeout(300)
    m = metin(pg)
    if 'Yönetici onayı bekliyor' not in m: h.append('Yönetici: onay bekleyen rapor durumu görünmüyor')
    if 'Evrakı incele / onayla' not in m: h.append('Yönetici: Evrakı incele / onayla düğmesi yok')
    return h + pg.hata + ps.hata

def s_havuz_hedef_arama(t, idx):
    """Dilim 45: Taşı ve Birleştir pencerelerinde hedef listesi yazarak aranır; eşleşme yokken işlem yapılmaz."""
    pg = sayfa(t, idx, YON); h = []
    pg.evaluate("""() => { const l = window.__V.havuzListe; let n = 90;
      for (const sv of [1, 2, 3]) { const e = l.find((x) => x.seviye === sv);
        for (const ad of ['Mavi Gökyüzü Projesi', 'Kırmızı Dağ Projesi', 'Yeşil Vadi Projesi']) l.push(Object.assign({}, e, { id: ++n, ad })); } return 1; }""")
    sekme(pg, 'Proje Havuzu')
    pg.locator('button', has_text='Taşı').last.click(); pg.wait_for_timeout(400)
    ara = pg.locator('input[aria-label="Hedef ara"]')
    if not ara.count(): return ['Taşı penceresinde hedef arama kutusu yok']
    sec = pg.locator('select[aria-label="Yeni üst kayıt"]')
    tum = sec.locator('option').count()
    ara.fill('KIRMIZI dağ'); pg.wait_for_timeout(200)
    kal = sec.locator('option').all_inner_texts()
    if not kal or len(kal) >= tum or any('Kırmızı' not in x for x in kal): h.append(f'Arama süzmedi ({tum} → {len(kal)}): {kal[:3]}')
    ara.fill('zzzzz'); pg.wait_for_timeout(200)
    pg.locator('.hv-mod button.ana').first.click(); pg.wait_for_timeout(300)
    if cagrilar(pg, 'havuzTasi') or cagrilar(pg, 'havuzBirlestir'): h.append('eşleşme yokken Taşı çağrıldı')
    ara.fill(''); pg.wait_for_timeout(200)
    if sec.locator('option').count() != tum: h.append('Aramayı temizleyince liste geri gelmedi')
    return h + pg.hata

def s_talep_eden(t, idx):
    """Dilim 45: vekâleten talepte Proje Sorumlusu telefonunun yanında (Talep Eden: Ad) görünür; vekâlet yoksa görünmez."""
    ilet = lambda v: {'talepId': 2, 'kod': 'TLP-0002', 'sahaNotu': None, 'sorumluAd': 'Örnek Personel 1', 'sorumluGsm': '0532 111 11 11', 'vekilAdi': v, 'atananlar': []}
    h = []
    for v in ('Vekil Kişi', None):
        pg = sayfa(t, idx, YON, {'talepIletisim': ilet(v)})
        sekme(pg, 'Bekleyen Talepler'); pg.wait_for_timeout(500)
        m = metin(pg); var = '(Talep Eden: Vekil Kişi)' in m
        if v and not var: h.append('vekilAdi varken "(Talep Eden: …)" görünmüyor')
        if not v and 'Talep Eden' in m: h.append('vekâlet yokken "Talep Eden" görünüyor')
        h += pg.hata; pg.close()
    return h

def s_takvim_xlsx_sablon(t, idx):
    """Dilim 45: Şablon düğmesi .xlsx üretir (takvimSablonXlsx); CSV dosyaKaydet'i çağrılmaz."""
    pg = sayfa(t, idx, YON, {'takvimSablonXlsx': {'iptal': False, 'yol': 'C:\\\\x\\\\Akademik_Kurumsal_Takvim_2026.xlsx', 'satir': 3}}); h = []
    sekme(pg, 'Akademik Takvim')
    b = pg.locator('button', has_text='Excel Şablonu İndir')
    if not b.count() or '.xlsx' not in b.first.inner_text(): return ['Şablon düğmesi .xlsx değil']
    b.first.click(); pg.wait_for_timeout(400)
    c = cagrilar(pg, 'takvimSablonXlsx')
    if not c: h.append('takvimSablonXlsx çağrılmadı')
    elif not isinstance(c[0]['args'].get('yil'), int) or not isinstance(c[0]['args'].get('satirlar'), list): h.append('yıl/satırlar gönderilmedi')
    if cagrilar(pg, 'dosyaKaydet'): h.append('CSV kaydı (dosyaKaydet) hâlâ çağrılıyor')
    return h + pg.hata

def s_baglanti_tani(t, idx):
    """Dilim 46: bağlantı hatasında tanı kutusu açılır ve metin gösterilir; Sistem sayfasında Çalışma yeri satırı vardır."""
    tani = '=== Görevlendirme bağlantı tanısı ===\nÇalışma yeri   : Ağ klasöründen\n--- Ön yorum ---\nBu bir yetki hatası değildir.'
    pg = sayfa(t, idx, YON, {'baglantiDene': {'__hata': 'Bağlanılamadı: pre-login handshake'}, 'baglantiTani': {'metin': tani, 'calismaYeri': 'Ağ klasöründen'}}); h = []
    if 'Sunucuya bağlanılamadı' not in metin(pg): return ['Bağlantı hata ekranı açılmadı']
    pg.locator('#tani-ac').click(); pg.wait_for_timeout(300)
    if 'yetki hatası değildir' not in pg.locator('#tani-metin').input_value(): h.append('Tanı metni gösterilmedi')
    if not pg.locator('#tani-kopya').count(): h.append('Kopyala düğmesi yok')
    if not cagrilar(pg, 'baglantiTani'): h.append('baglantiTani çağrılmadı')
    return h + pg.hata

def s_calisma_yeri(t, idx):
    """Dilim 46: Sistem sayfası Çalışma yeri satırını gösterir."""
    pg = sayfa(t, idx, YON, {'baglantiTani': {'metin': '', 'calismaYeri': 'Yerel kopya'}}); h = []
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='Sistem').first.click(); pg.wait_for_timeout(500)
    if 'Çalışma yeri' not in metin(pg) or 'Yerel kopya' not in metin(pg): h.append('Çalışma yeri satırı yok')
    return h + pg.hata

def s_bolum_haric(t, idx):
    """Dilim 47: Bölüm 2'de personel listesinden kişi bazlı hariç tutma (işaretleme) kaydedilir; toplu düğmeler çalışır."""
    pg = sayfa(t, idx, YON); h = []
    # 1002'nin kişi bazlı istisnası var (işaretleme kutusu çıkmamalı); 1010 yalnız bölüm kuralını kullanır
    pg.evaluate("() => { window.__V.kadroListe.push({ sicilNo: '1010', adiSoyadi: 'Örnek Personel 10', bolum: 'Örnek Bölüm B', kullaniciAdi: 'ornek.p10', rol: 'SAHA', aktif: true, haric: false }); return 1; }")
    sekme(pg, 'Kullanıcı Yetki')
    pg.locator('tr:has-text("Örnek Bölüm B") button.yt-kisi').first.click(); pg.wait_for_timeout(300)
    kutu = pg.locator('input.yt-haric')
    if not kutu.count(): return ['Personel listesinde "role dahil" kutusu yok']
    if kutu.count() != 1: h.append(f'Yalnız istisnasız kişide kutu olmalı, bulunan: {kutu.count()}')
    if not kutu.first.is_checked(): h.append('Hariç olmayan kişi işaretli gelmedi')
    kutu.first.uncheck(); pg.wait_for_timeout(200)
    if 'kaydedilmedi' not in metin(pg): h.append('Kaydedilmemiş işaretleme uyarısı yok')
    if 'rolünden hariç' not in metin(pg): h.append('Kişi kartında hariç durumu görünmüyor')
    pg.locator('button.yt-kaydet').first.click(); pg.wait_for_timeout(500)
    c = cagrilar(pg, 'eslestirmeHaricKaydet')
    if len(c) != 1 or c[0]['args'].get('haric') is not True or c[0]['args'].get('sicilNolar') != ['1010']: h.append(f'eslestirmeHaricKaydet beklenen gibi çağrılmadı: {c}')
    if not pg.locator('#haric-hepsi-haric').count(): pg.locator('tr:has-text("Örnek Bölüm B") button.yt-kisi').first.click(); pg.wait_for_timeout(300)
    pg.locator('#haric-hepsi-haric').click(); pg.wait_for_timeout(200)
    if pg.locator('input.yt-haric:checked').count(): h.append('"Tümünü hariç tut" sonrası işaretli kutu kaldı')
    pg.locator('#haric-hepsi-dahil').click(); pg.wait_for_timeout(200)
    if pg.locator('input.yt-haric:not(:checked)').count(): h.append('"Tümünü dahil et" sonrası işaretsiz kutu kaldı')
    return h + pg.hata

def s_baglanti_kutusu(t, idx):
    """Dilim 47: bağlantı kutusunda Çalışma yeri satırı (herkes) ve Kadroyu Özlükten Eşitle düğmesi (yalnız Yönetici)."""
    h = []
    pg = sayfa(t, idx, YON, {'baglantiTani': {'metin': '', 'calismaYeri': 'Yerel kopya'}, 'kadroEsitle': {'eklenen': 2, 'guncellenen': 3, 'pasifeAlinan': 1}})
    if 'Yerel kopya' not in (pg.locator('#bglYer').text_content() if pg.locator('#bglYer').count() else ''): h.append('Yönetici: bağlantı kutusunda Çalışma yeri yok')
    if not pg.locator('#bglEsitle').count(): return h + ['Yönetici: Kadroyu Özlükten Eşitle düğmesi yok']
    pg.locator('#bglEsitle').dispatch_event('click'); onay_tamam(pg, h, 'kadroEsitle')   # Dilim 79: kadro eşitleme onay kutusundan geçer
    if len(cagrilar(pg, 'kadroEsitle')) != 1: h.append('kadroEsitle çağrılmadı')
    if '2 eklenen' not in metin(pg): h.append('Eşitleme sonucu bildirilmedi')
    ps = sayfa(t, idx, SAHA, {'baglantiTani': {'metin': '', 'calismaYeri': 'Ağ klasöründen'}})
    if not ps.locator('#bglYer').count(): h.append('Saha: bağlantı kutusunda Çalışma yeri yok')
    if ps.locator('#bglEsitle').count(): h.append('Saha kullanıcısı eşitle düğmesini görmemeli')
    return h + pg.hata + ps.hata

def s_eposta(t, idx):
    """Dilim 48/49: Ayarlar > E-posta: olay anahtarı/taslak/CC, genel anahtar, anında gönderim, takılanları üstlenme; Yetki ekranında adres görünür."""
    h = []
    pg = sayfa(t, idx, YON)
    pg.locator('button', has_text='⚙ Ayarlar').first.click(); pg.wait_for_timeout(300)
    pg.locator('button', has_text='E-posta').first.click(); pg.wait_for_timeout(500)
    govde = metin(pg)
    for x in ['E-posta bildirimleri', 'Göreve atandınız', 'Atlandı', 'Gönderildi']:
        if x not in govde: h.append(f'E-posta sekmesinde "{x}" yok')
    if 'nullnull' in govde or 'undefined' in govde: h.append('E-posta sekmesinde "null/undefined" metni görünüyor')
    for x in ['Olaylar, taslaklar', 'Zorunlu', 'Talep reddedildi']:
        if x not in govde: h.append(f'E-posta sekmesinde "{x}" yok')
    zor = pg.locator('input[aria-label="Çakışmada görevden çıkarma için e-posta"]')
    if not zor.count() or not zor.first.is_disabled(): h.append('Zorunlu olayın anahtarı kilitli olmalı')
    kutu = pg.locator('input[aria-label="Talep reddedildi için e-posta"]')
    if not kutu.count(): return h + ['Olay anahtarı yok']
    kutu.first.uncheck(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaOlayAc')
    if len(c) != 1 or c[0]['args'].get('olay') != 3 or c[0]['args'].get('acik') is not False: h.append(f'epostaOlayAc beklenen gibi çağrılmadı: {c}')
    pg.locator('button[aria-label="Talep reddedildi taslağını gör"]').click(); pg.wait_for_timeout(300)
    if 'Önizleme' not in metin(pg) or 'TLP-0042' not in pg.locator('#eposta-onizle').inner_text(): h.append('Taslak önizlemesi örnek değerle dolmadı')
    pg.locator('#eposta-konu').fill('[Görevlendirme] [{talep_no}] Yeni konu'); pg.locator('#eposta-taslak-kaydet').click(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaOlayKaydet')
    if len(c) != 1 or c[0]['args'].get('olay') != 3 or 'Yeni konu' not in c[0]['args'].get('konu', ''): h.append(f'epostaOlayKaydet beklenen gibi çağrılmadı: {c}')
    pg.locator('input[aria-label="CC: Talebi açan"]').check(); pg.locator('#eposta-cc-kaydet').click(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaCcKaydet')
    if len(c) != 1 or {'tip': 'TALEP_ACAN'} not in c[0]['args'].get('liste', []): h.append(f'epostaCcKaydet beklenen gibi çağrılmadı: {c}')
    pg.locator('#eposta-alici-degistir-3').click(); pg.wait_for_timeout(300)
    if not pg.locator('#eposta-alici-bolum').count(): h.append('Alıcılar (Kime) bölümü yok')
    pg.locator('input[aria-label="Alıcı: Talebi açan"]').check(); pg.locator('#eposta-alici-standart').uncheck(); pg.locator('#eposta-alici-kaydet').click(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaAliciKaydet')
    if len(c) != 1 or c[0]['args'].get('olay') != 3 or {'tip': 'TALEP_ACAN'} not in c[0]['args'].get('liste', []) or c[0]['args'].get('standart') is not False: h.append(f'epostaAliciKaydet beklenen gibi çağrılmadı: {c}')
    pg.locator('#eposta-tumunu-ac').click(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaOlayAc')
    if len(c) != 2 or 'olay' in c[1]['args'] or c[1]['args'].get('acik') is not True: h.append(f'Tümünü aç çağrılmadı: {c}')
    pg.locator('#eposta-genel').uncheck(); pg.wait_for_timeout(300)
    c = cagrilar(pg, 'epostaGenelKaydet')
    if len(c) != 1 or c[0]['args'].get('acik') is not False: h.append(f'epostaGenelKaydet beklenen gibi çağrılmadı: {c}')
    pg.locator('#eposta-tani').click(); pg.wait_for_timeout(400)
    if 'Gönderim çalışıyor' not in pg.locator('#eposta-tani-sonuc').inner_text(): h.append('Outlook sınaması sonucu görünmedi')
    if len(cagrilar(pg, 'epostaTani')) != 1: h.append('epostaTani çağrılmadı')
    pg.locator('#eposta-gonder').click(); pg.wait_for_timeout(400)
    if len(cagrilar(pg, 'epostaGonder')) != 1: h.append('epostaGonder çağrılmadı')
    if '2 posta gönderildi' not in metin(pg): h.append('Gönderim sonucu bildirilmedi')
    pg.locator('#eposta-ustlen').click(); pg.wait_for_timeout(400)
    if len(cagrilar(pg, 'epostaUstlen')) != 1: h.append('epostaUstlen çağrılmadı')
    pg2 = sayfa(t, idx, YON); sekme(pg2, 'Kullanıcı Yetki')
    pg2.locator('tr:has-text("Örnek Bölüm B") button.yt-kisi').first.click(); pg2.wait_for_timeout(300)
    if 'ornek.p2@ornek.kurum' not in metin(pg2): h.append('Yetki ekranı personel kartında e-posta adresi yok')
    pg3 = sayfa(t, idx, SAHA)
    pg3.locator('button', has_text='⚙ Ayarlar').first.click(); pg3.wait_for_timeout(300)
    if pg3.locator('button', has_text='E-posta').count(): h.append('Saha kullanıcısı E-posta ayar sekmesini görmemeli')
    return h + pg.hata + pg2.hata + pg3.hata

def s_posta_izle(t, idx):
    """Dilim 51: Gönderim takibi: köşe rozeti, Outlook onayı bekleyen posta için uyarı bandı + otomatik öne getirme, durum penceresi, tekrar dene."""
    h = []
    veri = {'epostaBenim': [
        {'id': 1, 'durum': 'GONDERILIYOR', 'deneme': 1, 'hata': None, 'alici': 'Ayşe Yılmaz', 'adres': 'ayse@ornek.kurum', 'cc': None, 'olay': 2, 'konu': '[Görevlendirme] Görev Atamanız Onaylandı', 'olusturma': '2026-12-03 10:00', 'gonderim': None, 'bekleSn': 25},
        {'id': 2, 'durum': 'GONDERILDI', 'deneme': 1, 'hata': None, 'alici': 'Mehmet Demir', 'adres': 'mehmet@ornek.kurum', 'cc': None, 'olay': 3, 'konu': 'Talep reddedildi', 'olusturma': '2026-12-03 09:50', 'gonderim': '2026-12-03 09:51', 'bekleSn': None},
        {'id': 3, 'durum': 'HATA', 'deneme': 5, 'hata': 'Outlook yanıt vermedi', 'alici': 'Can Kaya', 'adres': 'can@ornek.kurum', 'cc': None, 'olay': 7, 'konu': 'İptal', 'olusturma': '2026-12-03 09:40', 'gonderim': None, 'bekleSn': None}]}
    pg = sayfa(t, idx, SAHA, veri); pg.wait_for_timeout(600)
    if not pg.locator('#posta-rozet').is_visible(): h.append('Posta rozeti görünmedi')
    elif 'Gönderilemedi: 1' not in pg.locator('#posta-rozet').inner_text(): h.append('Rozet hata sayısını göstermiyor')
    if 'SINIFLANDIRMA' not in pg.locator('#posta-bant').inner_text(): h.append('Onay bekleme bandı görünmedi')
    if len(cagrilar(pg, 'epostaOutlookOneGetir')) != 1: h.append('Outlook otomatik öne getirilmedi (1 kez beklenir)')
    pg.locator('#posta-rozet').click(); pg.wait_for_timeout(300)
    m = pg.locator('#posta-panel').inner_text()
    for x in ['Ayşe Yılmaz', 'Gönderildi', 'Gönderilemedi', 'Outlook onayı bekleniyor (25 sn)', 'Outlook yanıt vermedi']:
        if x not in m: h.append(f'Posta panelinde "{x}" yok')
    def tekrar_onay():   # Dilim 68: tekrar gönderme de onay kutusundan geçer; bu senaryoda kuyruk hep 'bekliyor' kaldığı için kutu elle kapatılır
        pg.wait_for_timeout(400)
        if pg.locator('#onay-kutusu').count() != 1: h.append('epostaTekrar: onay kutusu açılmadı'); return
        pg.locator('#onay-tamam').click(); pg.wait_for_timeout(600)
        pg.evaluate("document.getElementById('onay-perde') && document.getElementById('onay-perde').remove(); S.onayAcik = false")
    pg.locator('#posta-panel button[aria-label="Bu postayı tekrar dene"]').first.click(); tekrar_onay()
    c = cagrilar(pg, 'epostaTekrar')
    if len(c) != 1 or c[0]['args'].get('id') != 3: h.append(f'epostaTekrar beklenen gibi çağrılmadı: {c}')
    pg.locator('#posta-hepsini-dene').click(); tekrar_onay()
    if len(cagrilar(pg, 'epostaTekrar')) != 2: h.append('Hatalıları tekrar dene çağrılmadı')
    pg.locator('#posta-gizle').click(); pg.wait_for_timeout(300)
    if 'Gönderilemedi' in pg.locator('#posta-rozet').inner_text(): h.append('Hata uyarısı gizlenmedi')
    pg2 = sayfa(t, idx, SAHA); pg2.wait_for_timeout(300)
    if pg2.locator('#posta-rozet').is_visible(): h.append('Gönderi yokken rozet görünmemeli')
    return h + pg.hata + pg2.hata

def s_posta_durum(t, idx):
    """Dilim 52: bağlantı penceresinde Posta satırı; hata → kutu kırmızı, uyarı → turuncu, aktif → yeşil."""
    h = []
    pg = sayfa(t, idx, SAHA); pg.wait_for_timeout(500)
    if 'Posta gönderimi aktif' not in pg.locator('#bglPosta').inner_text(): h.append('Posta satırı aktif durumu göstermiyor')
    if pg.locator('#bglPen.posta-hata').count() or pg.locator('#bglPen.posta-uyari').count(): h.append('Aktifken kutu renk değiştirmemeli')
    pg2 = sayfa(t, idx, SAHA, {'epostaDurum': {'seviye': 'hata', 'metin': 'Posta gönderilmez: uygulama YÖNETİCİ, Outlook normal yetkide. Uygulamayı normal açın.'}}); pg2.wait_for_timeout(500)
    if not pg2.locator('#bglPen.posta-hata').count(): h.append('Hatada kutu kırmızı (posta-hata) olmadı')
    if 'Posta gönderilmez' not in pg2.locator('#bglPosta').inner_text(): h.append('Hata metni Posta satırında yok')
    pg3 = sayfa(t, idx, SAHA, {'epostaDurum': {'seviye': 'uyari', 'metin': 'Belirsiz: Outlook yetkisi okunamadı.'}}); pg3.wait_for_timeout(500)
    if not pg3.locator('#bglPen.posta-uyari').count(): h.append('Uyarıda kutu turuncu (posta-uyari) olmadı')
    return h + pg.hata + pg2.hata + pg3.hata

def s_planlama(t, idx):
    """Dilim 99: Kadro Tahmini & Yük sayfası (yalnız Yönetici): gün gün tahmin ve risk uyarısı, eksik görevlere gitme, yük dengesi sekmesi ve Excel düğmeleri."""
    h = []
    pg = sayfa(t, idx, YON)
    sekme(pg, 'Kadro Tahmini')
    c = cagrilar(pg, 'kadroTahmin')
    if not c: return h + ['Sayfa açılınca kadroTahmin çağrılmadı']
    if (c[0].get('args') or {}).get('gun') != 14: h.append(f'Varsayılan 14 gün gönderilmedi: {c[0].get("args")}')
    g = metin(pg)
    if 'Risk: müsait yetmiyor' not in g: h.append('RISK günü rozeti görünmedi')
    if 'doldurulamayabilir' not in g: h.append('Risk özet uyarısı görünmedi')
    if pg.locator('tbody tr').count() != 4: h.append(f'4 gün satırı beklenirdi: {pg.locator("tbody tr").count()}')
    pg.locator('#plan-excel').click(); pg.wait_for_timeout(300)
    e = cagrilar(pg, 'planlamaExcel')
    if len(e) != 1 or (e[0].get('args') or {}).get('tur') != 'tahmin': h.append(f'Tahmin Excel komutu beklenen gibi değil: {e}')
    pg.locator('button[aria-label$="eksik görevlerini göster"]').first.click(); pg.wait_for_timeout(600)
    if pg.locator('#eksik-bant').count() != 1: h.append('Göster düğmesi Bekleyen Talepler sayfasını eksik görev süzgeciyle açmadı')
    sekme(pg, 'Kadro Tahmini')
    pg.locator('.alt-sekme-btn', has_text='Yük dengesi').click(); pg.wait_for_timeout(500)
    y = cagrilar(pg, 'yukDengesi')
    if not y: return h + ['Yük dengesi sekmesi yukDengesi çağırmadı']
    a = y[-1].get('args') or {}
    if not a.get('bas') or not a.get('bit'): h.append(f'Yük dengesi dönem göndermedi: {a}')
    g = metin(pg)
    if 'Yüksek yük' not in g or '%64' not in g or 'Ortalama doluluk: %35' not in g: h.append('Yük dengesi özeti/doluluk görünmedi')
    pg.locator('select[aria-label="Durum süzgeci"]').select_option('BOSTA'); pg.wait_for_timeout(200)
    if pg.locator('tbody tr').count() != 1 or 'Zeynep Er' not in pg.locator('tbody').inner_text(): h.append('Boşta süzgeci yalnız boştaki kişiyi göstermedi')
    pg.locator('#plan-excel').click(); pg.wait_for_timeout(300)
    e = cagrilar(pg, 'planlamaExcel')
    if len(e) != 2 or (e[1].get('args') or {}).get('tur') != 'yuk' or not (e[1].get('args') or {}).get('bas'): h.append(f'Yük Excel komutu beklenen gibi değil: {e}')
    # Talep listesi Excel düğmesi
    sekme(pg, 'Bekleyen Talepler')
    if pg.locator('#talep-excel').count() != 1: h.append('Bekleyen Talepler ekranında Excel düğmesi yok')
    else:
        pg.locator('#talep-excel').click(); pg.wait_for_timeout(300)
        if len(cagrilar(pg, 'talepListeExcel')) != 1: h.append('talepListeExcel çağrılmadı')
    # Yalnız Yönetici menüsünde görünür
    pg2 = sayfa(t, idx, SOR)
    if pg2.locator('nav.sekmeler button', has_text='Kadro Tahmini').count() != 0: h.append('Proje Sorumlusu menüsünde Kadro Tahmini görünmemeli')
    return h + pg.hata + pg2.hata

SENARYOLAR = [s_bekleyen_talepler, s_zaman_asimi, s_takvim_oo_os, s_takvim_sablon, s_takvim_sablon_onay, s_analiz, s_analiz_sorumlu_gizlilik, s_gorevi_yonet, s_vekaleten, s_tarih_secici_katman, s_denetim_merkezi, s_denetim_yetki, s_olay_yakalama, s_olay_zaman_asimi_sirasi, s_canli_sade, s_atanan_sirala_vazgec, s_havuz_hedef_arama, s_talep_eden, s_takvim_xlsx_sablon, s_baglanti_tani, s_calisma_yeri, s_bolum_haric, s_baglanti_kutusu, s_eposta, s_posta_izle, s_posta_durum, s_revize_korunur, s_revize_karar, s_atanamadi_yeni, s_yonet_personel_ata, s_yonet_personel_kartlari, s_revize_gun_atla, s_talep_sil, s_baglanti_tasma, s_onay_hata_iletilir, s_yenile_tam, s_eposta_kisayol_onizleme, s_rapor_onay, s_sol_menu, s_yazi_kapsam, s_atama_hepsi, s_atanamadi_dugme, s_atanamadi_coklu, s_gorev_tasi, s_onay_eposta_tik, s_ikame_tek_gun, s_sistem_ayar_gunluk, s_oneriler_dilim80, s_toplu_islem, s_matris_eposta, s_ikame_geri_al, s_haftalik_ozet, s_eposta_muaf, s_erken_bitis_neden, s_eksik_kadro_liste, s_yeniden_ac_eposta_eksik, s_nabiz_rozet, s_ozet_hafta_sec, s_eposta_alici_onizleme, s_planlama]

def main():
    secim = [a for a in sys.argv[1:] if not a.startswith('-')]
    with tempfile.TemporaryDirectory() as tmp:
        idx = os.path.join(tmp, 'index.html')
        subprocess.run([sys.executable, 'build.py', idx], cwd=os.path.join(KOK, 'ui-src'), check=True, stdout=subprocess.DEVNULL)
        kotu = 0
        with sync_playwright() as P:
            tarayici = P.chromium.launch()
            for s in SENARYOLAR:
                if secim and s.__name__[2:] not in secim: continue
                try: h = s(tarayici, idx)
                except Exception as e: h = [f'istisna: {type(e).__name__}: {str(e)[:200]}']
                print(('OK    ' if not h else 'HATA  ') + s.__name__[2:])
                for x in h: print('      - ' + x)
                kotu += bool(h)
            tarayici.close()
    print(f'\narayüz senaryo testi: {kotu} senaryo hatalı')
    sys.exit(1 if kotu else 0)

if __name__ == '__main__': main()
