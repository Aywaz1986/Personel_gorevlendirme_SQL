#!/usr/bin/env python3
"""Dilim 40: yordam yetki haritası (statik). C#'ın çağırdığı her gorev.* nesnesinin SQL'de var olduğunu, yazan yordamların yetki/kimlik
denetimi taşıdığını doğrular; docs/YETKI-HARITASI.md üretir (--yaz). Çıkış kodu: kesin hata varsa 1. T-SQL çalıştırılmaz (statik)."""
import re, glob, os, sys, collections
K = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
oku = lambda p: open(p, encoding='utf-8').read()
procs = {}
for p in sorted(glob.glob(f'{K}/src/Gorevlendirme.App/Sql/*.sql')):
    t = oku(p)
    for m in re.finditer(r'(?:CREATE|ALTER)\s+(?:OR\s+ALTER\s+)?PROCEDURE\s+(gorev\.\w+)([\s\S]*?)(?=\nGO\b)', t, re.I):
        procs[m.group(1)] = (os.path.basename(p), re.sub(r'--[^\n]*', '', m.group(2)))
nesne = set(procs)
for p in sorted(glob.glob(f'{K}/src/Gorevlendirme.App/Sql/*.sql')):
    for m in re.finditer(r'(?:CREATE|ALTER)\s+(?:OR\s+ALTER\s+)?(?:FUNCTION|VIEW)\s+(gorev\.\w+)', oku(p), re.I): nesne.add(m.group(1))
    for m in re.finditer(r'CREATE\s+TABLE\s+(gorev\.\w+)', oku(p), re.I): nesne.add(m.group(1))
komutlar = collections.defaultdict(set)
for p in glob.glob(f'{K}/src/Gorevlendirme.App/**/*.cs', recursive=True):
    t = oku(p); ad = os.path.basename(p)
    for m in re.finditer(r'"(gorev\.[a-z_0-9]+)"', t): komutlar[m.group(1)].add(ad)
hata = []; satir = []
def sinif(g):
    if re.search(r'fn_yonetici_mi\(\)\s*=\s*0\s*THROW\s+50023', g): return 'YÖNETİCİ'
    if re.search(r'fn_\w*(?:mi|yetki|kapsam|rol)\w*\(', g, re.I) or re.search(r'sp_\w*(?:yetki|rol)\w*', g, re.I): return 'ROL/KAPSAM'
    if re.search(r'ORIGINAL_LOGIN\(\)|fn_ben|fn_kullanici|gorev\.kullanici', g, re.I): return 'KİMLİK'
    return 'YOK'
for n, (f, g) in sorted(procs.items()):
    s = sinif(g); yazar = bool(re.search(r'\b(INSERT|UPDATE|DELETE|MERGE)\b', g, re.I))
    cs = sorted(komutlar.get(n, []))
    satir.append((n, s, 'yazar' if yazar else 'okur', f, ', '.join(cs) or '—'))
    if s == 'YOK' and yazar and 'kadro_esitle' not in n and 'sema' not in n: hata.append(f'{n}: yazan yordamda yetki/kimlik denetimi görünmüyor ({f})')
for c, dosyalar in sorted(komutlar.items()):
    if c not in nesne and not re.search(r'\.(sp_|fn_|v_)?$', c): hata.append(f'C# {sorted(dosyalar)} içinde {c} çağrılıyor ama SQL\'de tanımı yok')
if '--yaz' in sys.argv:
    out = ['# Yordam yetki haritası (otomatik üretilir)', '', '`python3 tools/yetki_haritasi.py --yaz` ile yenilenir. Statik analizdir: sınıf, yordam gövdesinde görülen denetime göredir.', '',
           '| Yordam | Denetim | Tür | Tanımlandığı göç | C# kullanımı |', '|---|---|---|---|---|'] + [f'| `{a}` | {b} | {c} | {d} | {e} |' for a, b, c, d, e in satir]
    open(f'{K}/docs/YETKI-HARITASI.md', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
sayac = collections.Counter(s for _, s, _, _, _ in satir)
for x in hata: print('HATA', x)
print(f'yetki haritası: {len(satir)} yordam; {dict(sayac)}; {len(hata)} hata')
sys.exit(1 if hata else 0)
