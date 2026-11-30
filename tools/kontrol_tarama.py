#!/usr/bin/env python3
"""Dilim 38: yapı taraması (ölü kod, çakışan ad, tanımsız satır içi işleyici, SQL/göç tutarlılığı, kullanılmayan CSS).
Yalnız okur, dosya değiştirmez. Çıktı: bulgular (BULGU/BILGI). --json ile makine okunur çıktı. Çıkış kodu: kesin hata (HATA) varsa 1."""
import re, sys, glob, os, json, collections
K = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
oku = lambda p: open(p, encoding='utf-8').read()
js_dosyalar = sorted(glob.glob(f'{K}/ui-src/app/*.js'))
js = {os.path.basename(p): oku(p) for p in js_dosyalar}
head = oku(f'{K}/ui-src/head.txt')
tum_js = '\n'.join(js.values())
sql = {os.path.basename(p): oku(p) for p in sorted(glob.glob(f'{K}/src/Gorevlendirme.App/Sql/*.sql'))}
cs = {p: oku(p) for p in glob.glob(f'{K}/src/**/*.cs', recursive=True)}
testler = '\n'.join(oku(p) for p in glob.glob(f'{K}/tests/**/*.cs', recursive=True))
bulgu = []
def ekle(sev, kod, mesaj): bulgu.append((sev, kod, mesaj))

# ---- C1/A2: üst düzey JS adları: yinelenen ve hiç kullanılmayan ----
tanim = collections.defaultdict(list)
for dosya, m in js.items():
    for n, satir in enumerate(m.split('\n'), 1):
        g = re.match(r'(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\(', satir) or re.match(r'(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=', satir)
        if g: tanim[g.group(1)].append(f'{dosya}:{n}')
for ad, yerler in tanim.items():
    if len(yerler) > 1: ekle('HATA', 'C1-yinelenen-ad', f'{ad} birden çok yerde üst düzey tanımlı: {", ".join(yerler)}')
tum = tum_js + '\n' + head
for ad, yerler in sorted(tanim.items()):
    if len(re.findall(r'(?<![\w$])(?<!(?<!\.)\.)' + re.escape(ad) + r'(?![\w$])', tum)) <= len(yerler):
        ekle('BULGU', 'A2-kullanilmayan-ad', f'{ad} tanımlı ama hiç kullanılmıyor ({yerler[0]})')

# ---- B2: satır içi işleyiciler (onclick="X.y(") için tanım var mı ----
nesne_ozellik = set(re.findall(r'\b([A-Za-z_$][\w$]*)\.([A-Za-z_$][\w$]*)\s*=\s*(?:async\s*)?(?:\(|function|[A-Za-z_$][\w$]*\s*=>)', tum_js))
for m in re.finditer(r'\bon(?:click|change|input|submit|keydown|dragstart|drop|dragover)\s*=\s*"([^"]+)"', tum_js):
    for c in re.finditer(r'(?<![\w$.])([A-Za-z_$][\w$]*)(?:\.([A-Za-z_$][\w$]*))?\s*\(', m.group(1)):
        a, b = c.group(1), c.group(2)
        if a in ('if', 'this', 'event', 'confirm', 'return', 'document', 'window', 'Math', 'String', 'Number', 'JSON'): continue
        if b and (a, b) not in nesne_ozellik and a not in tanim: ekle('HATA', 'B2-tanimsiz-isleyici', f'satır içi işleyici {a}.{b}() tanımsız: {m.group(1)[:70]}')
        elif not b and a not in tanim: ekle('HATA', 'B2-tanimsiz-isleyici', f'satır içi işleyici {a}() tanımsız: {m.group(1)[:70]}')

# ---- A3: kullanılmayan CSS sınıfları (yaklaşık) ----
stil = re.sub(r'/\*.*?\*/', '', head, flags=re.S)
siniflar = set(re.findall(r'\.([a-zA-Z][\w-]*)(?=[\s,.:{>+~\[)#]|$)', ''.join(re.findall(r'<style[^>]*>(.*?)</style>', stil, flags=re.S)) or stil))
kullanim = tum_js + '\n' + re.sub(r'<style.*?</style>', '', head, flags=re.S)
for s in sorted(siniflar):
    if not re.search(r'(?<![\w-])' + re.escape(s) + r'(?![\w-])', kullanim) and not re.search(re.escape(s.split('-')[0]) + r'-\$\{|' + re.escape(s.rsplit('-', 1)[0]) + r'-[\'"`]\s*\+', tum_js):
        ekle('BILGI', 'A3-kullanilmayan-css', f'.{s} CSS\'te var, arayüzde geçmiyor')

# ---- D2: göç zinciri ----
numaralar = []
for ad, m in sql.items():
    g = re.match(r'(\d+)_', ad)
    if g: numaralar.append(int(g.group(1)))
    if not re.search(r"islem_log[\s\S]*?N'SEMA'[\s\S]*?sema_surumleri[\s\S]*?N'\d+'", m): ekle('HATA', 'D2-gocte-surum-kaydi-yok', f'{ad} sema_surumleri kaydıyla bitmiyor')
    else:
        sv = re.findall(r"N'SEMA'[\s\S]*?sema_surumleri[\s\S]*?N'(\d+)'", m)[-1]
        if g and int(sv) != int(g.group(1)): ekle('HATA', 'D2-surum-numarasi', f'{ad}: dosya no {g.group(1)} ≠ kayıtlı sürüm {sv}')
    if re.search(r'\b(?:ALTER|DROP|CREATE|TRUNCATE|INSERT|UPDATE|DELETE|GRANT|DENY|REVOKE)\b[^;\n]*\bdbo\.', re.sub(r'--[^\n]*', '', m), re.I) and 'kadro_esitleme' not in ad:
        ekle('HATA', 'D2-dbo-dokunusu', f'{ad} dbo.* üzerinde yazma/DDL içeriyor olabilir')
for a, b in zip(sorted(numaralar), sorted(numaralar)[1:]):
    if b != a + 1: ekle('HATA', 'D2-numara-bosluk', f'göç numaralarında boşluk: {a} → {b}')

# ---- A5: SQL nesneleri: tanımlı ama hiçbir yerde çağrılmayan yordam/fonksiyon ----
tum_sql = '\n'.join(sql.values())
nesne = set(re.findall(r'(?:CREATE|ALTER)\s+(?:OR\s+ALTER\s+)?(?:PROCEDURE|PROC|FUNCTION)\s+(gorev\.[\w]+)', tum_sql, re.I))
disarida = '\n'.join(cs.values()) + '\n' + testler
for n in sorted(nesne):
    ad = n.split('.')[1]
    ic = len(re.findall(r'\b' + re.escape(n) + r'\b', tum_sql))
    dis = len(re.findall(r'\b' + re.escape(n) + r'\b', disarida)) + len(re.findall(r'["\']' + re.escape(ad) + r'["\']', disarida))
    tanim_say = len(re.findall(r'(?:CREATE|ALTER)\s+(?:OR\s+ALTER\s+)?(?:PROCEDURE|PROC|FUNCTION)\s+' + re.escape(n) + r'\b', tum_sql, re.I))
    if dis == 0 and ic <= tanim_say + 1 and not re.search(r'GRANT\s+EXEC\w*\s+ON\s+' + re.escape(n), tum_sql, re.I):
        ekle('BILGI', 'A5-cagrilmayan-sql', f'{n} yalnız tanımlı; C#/test/başka SQL\'de çağrı yok')

if '--json' in sys.argv: print(json.dumps(bulgu, ensure_ascii=False, indent=1))
else:
    for sev in ('HATA', 'BULGU', 'BILGI'):
        for s, k, m in bulgu:
            if s == sev: print(f'{s:5} {k}: {m}')
    sayi = collections.Counter(s for s, _, _ in bulgu)
    print(f'\nkontrol taraması: {sayi["HATA"]} hata, {sayi["BULGU"]} bulgu, {sayi["BILGI"]} bilgi')
sys.exit(1 if any(s == 'HATA' for s, _, _ in bulgu) else 0)
