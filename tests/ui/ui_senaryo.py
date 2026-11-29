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
    nav = [x.strip().split('\n')[0] for x in pg.locator('nav.sekmeler button').all_inner_texts()]
    if nav[0] != 'Bekleyen Talepler': h.append(f'ilk sekme Bekleyen Talepler değil: {nav}')
    if 'Ayarlar' in nav: h.append('Ayarlar hâlâ sekmelerde')
    if any(x.startswith('İzin') for x in nav): h.append('İzin sekmesi hâlâ ayrı sekme')
    if not pg.locator('button', has_text='⚙ Ayarlar').count(): h.append('⚙ Ayarlar düğmesi yok')
    sekme(pg, 'Bekleyen Talepler')
    chips = [x.strip() for x in pg.locator('.icerik button').all_inner_texts()]
    ch = [c for c in chips if re.match(r'^[^+].*\(\d+\)$', c)]
    if any(c.startswith('Tümü') for c in chips): h.append('Tümü filtresi hâlâ var')
    if not ch or not ch[0].startswith('Atanmış'): h.append(f'ilk filtre Atanmış değil: {ch[:3]}')
    if not any(c.startswith('İzin Onayları') for c in ch): h.append('İzin Onayları filtresi yok')
    pg.locator('button', has_text='İzin Onayları').first.click(); pg.wait_for_timeout(300)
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

SENARYOLAR = [s_bekleyen_talepler, s_zaman_asimi, s_takvim_oo_os, s_takvim_sablon, s_takvim_sablon_onay, s_analiz, s_analiz_sorumlu_gizlilik, s_gorevi_yonet, s_vekaleten, s_tarih_secici_katman]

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
