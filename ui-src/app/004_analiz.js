// Dilim 9 + 36: analiz kokpiti ve arşiv. Adam-gün: Tam gün = 1,0; öğleden önce/sonra = 0,5. Yalnız aktif atamalar sayılır.
// Dilim 36: prototip (Ana Proje & Personel Analizi) gerçek veriyle: KPI şeridi, görsel panel, 4 sekme, ▾ süzgeç, personel çekmecesi.
function analizSayi(n) { return Number(n).toLocaleString('tr-TR', { minimumFractionDigits: 1, maximumFractionDigits: 1 }); }
function analizIso(d) { return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
// Yerleşke adından Merkez / Saha ayrımı (veritabanında tür alanı yok): adında Merkez ya da Gölbaşı geçen yerleşke Merkez sayılır.
function analizMerkezMi(ad) { return /merkez|g[öo]lba[şs]ı/i.test(ad || ''); }

async function analizSayfa() {
  const yon = S.gorunum === 'YONETICI';
  const bugun = new Date();
  const KPI_ANAHTAR = 'analizKpiSira';
  let kpiSira = ['TOPLAM', 'PERSONEL', 'PROJE', 'KAPASITE', 'TATIL'];
  try { const k = JSON.parse(localStorage.getItem(KPI_ANAHTAR) || 'null'); if (Array.isArray(k) && k.length === 5 && kpiSira.every((x) => k.includes(x))) kpiSira = k; } catch (e) { /* depolama yoksa varsayılan sıra */ }
  const d = {
    sekme: 'proje', hizli: 'BU_AY', bas: analizIso(new Date(bugun.getFullYear(), bugun.getMonth(), 1)), bit: analizIso(bugun), ana: '', bolum: '', q: '', aq: '',
    proje: [], kirilim: [], kisiler: [], arsiv: [], anaListe: [], bolumler: [], yuk: false, panelAcik: true, sagMod: 'FAALIYET',
    acik: {}, ara: '', kisiAra: '', arsivMod: 'DUZ', arsivAcik: {}, filtre: { PROJE: {}, PERSONEL: {} }, sira: { PROJE: { s: 'adamGun', y: 'desc' }, PERSONEL: { s: 'adamGun', y: 'desc' } }, detay: null, pop: null, surukle: null
  };
  const kap = h('div', { class: 'analiz-kokpit' });
  const ipucu = h('div', { class: 'analiz-ipucu' });
  const sayi = (n) => Number(n || 0).toLocaleString('tr-TR', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
  const E = (tag, sinif, ...ch) => h(tag, sinif ? { class: sinif } : null, ...ch);
  const mono = (x, sag, stil) => h('td', { class: 'mono' + (sag ? ' sayisal' : ''), style: stil || null }, x);
  const topla = (l, f) => l.reduce((t, r) => t + (Number(f(r)) || 0), 0);

  S.yenile = () => yukle();
  async function yukle() {
    d.yuk = true; ciz();
    try {
      const [p, k, kisi] = await Promise.all([
        Kopru.cagir('analizProje', { bas: d.bas, bit: d.bit, ana: d.ana }),
        Kopru.cagir('analizKirilim', { bas: d.bas, bit: d.bit, ana: d.ana }),
        Kopru.cagir('analizPersonel', { bas: d.bas, bit: d.bit, bolum: '', q: '' })]);
      d.proje = p; d.kirilim = k; d.kisiler = kisi; d.detay = null;
      if (d.sekme === 'arsiv') d.arsiv = await Kopru.cagir('arsivGecmis', { q: d.aq, ana: d.ana });
      if (d.sekme === 'atanamadi') d.atanamayan = await Kopru.cagir('analizAtanamayan', { bas: d.bas, bit: d.bit, ana: d.ana });
    } catch (e) { hata(e); }
    d.yuk = false; ciz();
  }
  async function excel(ek) {
    try { const r = await Kopru.cagir('analizExcel', Object.assign({ bas: d.bas, bit: d.bit }, ek)); if (!r.iptal) toast('Excel kaydedildi (' + r.satir + ' satır).'); } catch (e) { hata(e); }
  }

  // ---- Türetilmiş veri (arayüz tarafı) ----
  function agacProje() {
    const kisiAna = new Map(), kisiAlt = new Map();
    d.kirilim.forEach((r) => { const a = r.ana, b = r.ana + '|' + r.alt; if (!kisiAna.has(a)) kisiAna.set(a, new Set()); kisiAna.get(a).add(r.sicil); if (!kisiAlt.has(b)) kisiAlt.set(b, new Set()); kisiAlt.get(b).add(r.sicil); });
    const m = new Map();
    d.proje.forEach((r) => {
      if (!m.has(r.ana)) m.set(r.ana, { id: r.ana, ad: r.ana, alt: new Map() });
      const a = m.get(r.ana);
      if (!a.alt.has(r.alt)) a.alt.set(r.alt, { id: r.ana + '|' + r.alt, ad: r.alt, fa: [] });
      a.alt.get(r.alt).fa.push({ id: r.ana + '|' + r.alt + '|' + r.faaliyet, ad: r.faaliyet, adamGun: r.adamGun, kisi: r.kisi, gun: r.gun, talep: r.talep, ilk: r.ilk, son: r.son });
    });
    const ozet = (l, kisi) => ({ adamGun: topla(l, (x) => x.adamGun), gun: topla(l, (x) => x.gun), talep: topla(l, (x) => x.talep), kisi: kisi != null ? kisi : Math.max(0, ...l.map((x) => x.kisi)), ilk: l.map((x) => x.ilk).filter(Boolean).sort()[0] || '', son: l.map((x) => x.son).filter(Boolean).sort().slice(-1)[0] || '' });
    return [...m.values()].map((a) => {
      const alt = [...a.alt.values()].map((b) => Object.assign({}, b, ozet(b.fa, (kisiAlt.get(b.id) || { size: null }).size)));
      return Object.assign({}, a, { altlar: alt }, ozet(alt, (kisiAna.get(a.id) || { size: null }).size));
    });
  }
  function merkezSaha() {
    const o = new Map();
    d.kirilim.forEach((r) => { const t = o.get(r.ana) || { merkez: 0, saha: 0 }; t[analizMerkezMi(r.yerleske) ? 'merkez' : 'saha'] += r.adamGun; o.set(r.ana, t); });
    return o;
  }
  const doluluk = (k) => { const t = (k.gun || 0) + (k.izinGun || 0) + (k.raporGun || 0) + (k.musaitGun || 0); return t > 0 ? (k.gun / t) * 100 : 0; };
  const kisiSatirlari = () => d.kisiler.map((k) => Object.assign({}, k, { doluluk: +doluluk(k).toFixed(1), projeAd: (k.projeler || []).map((p) => p.ana) }));

  // ---- Üst kontrol ----
  function filtre() {
    const bas = h('input', { type: 'text', class: 'tarih-inp', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(d.bas), 'aria-label': 'Başlangıç' });
    const bit = h('input', { type: 'text', class: 'tarih-inp', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(d.bit), 'aria-label': 'Bitiş' });
    const uygula = () => { const b = talepTarihOku(bas.value), s = talepTarihOku(bit.value); if (!b || !s) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; } d.bas = b; d.bit = s; d.hizli = ''; yukle(); };
    const y = bugun.getFullYear(), a = bugun.getMonth();
    const hizli = (kod, ad, f) => h('button', { type: 'button', class: 'btn kucuk' + (d.hizli === kod ? ' aktif-donem' : ''), onclick: () => { const [b, s] = f(); d.bas = analizIso(b); d.bit = analizIso(s); d.hizli = kod; yukle(); } }, ad);
    const ana = h('select', { 'aria-label': 'Ana proje', onchange: (ev) => { d.ana = ev.target.value; yukle(); } }, h('option', { value: '' }, 'Tüm ana projeler'), d.anaListe.map((x) => h('option', { value: x, selected: x === d.ana }, x)));
    const kutu = (et, el) => E('div', 'alan-kutu', h('label', null, et), el);
    return E('div', 'analiz-filtre-satir',
      E('div', 'filtre-sol-grup',
        d.sekme === 'arsiv' ? null : [kutu('Başlangıç', bas), kutu('Bitiş', bit), h('button', { class: 'btn ana', type: 'button', onclick: uygula }, 'Uygula'),
          kutu('Hızlı dönem', E('div', 'satir', hizli('BU_AY', 'Bu ay', () => [new Date(y, a, 1), bugun]), hizli('SON3', 'Son 3 ay', () => [new Date(y, a - 2, 1), bugun]), hizli('BU_YIL', 'Bu yıl', () => [new Date(y, 0, 1), bugun]), hizli('GECEN', 'Geçen yıl', () => [new Date(y - 1, 0, 1), new Date(y - 1, 11, 31)])))],
        kutu('Ana proje', ana)),
      yon ? null : h('span', { class: 'rozet uyari', title: 'Proje Sorumlusu rolünde kişisel izin ve rapor günleri gösterilmez' }, '🔒 Özlük gizliliği: izin/rapor günleri gizli'));
  }

  // ---- KPI şeridi ----
  function kpiSerit() {
    const ms = merkezSaha();
    const toplam = topla(d.proje, (r) => r.adamGun);
    const saha = [...ms.values()].reduce((t, x) => t + x.saha, 0);
    const sahaPay = toplam > 0 ? (saha / toplam) * 100 : 0;
    const anaSay = new Set(d.proje.map((r) => r.ana)).size, altSay = new Set(d.proje.map((r) => r.ana + '|' + r.alt)).size;
    const gorevli = d.kisiler.filter((k) => k.adamGun > 0).length;
    const kapTop = topla(d.kisiler, (k) => (k.gun || 0) + (k.izinGun || 0) + (k.raporGun || 0) + (k.musaitGun || 0));
    const dol = kapTop > 0 && yon ? (topla(d.kisiler, (k) => k.gun) / kapTop) * 100 : null;
    const tatil = topla(d.kisiler, (k) => k.tatilCalismaGun);
    const T = {
      TOPLAM: ['Toplam adam-gün', sayi(toplam), 'adam-gün', rozet(takvimTarihYaz(d.bas) + ' – ' + takvimTarihYaz(d.bit), 'mor')],
      PERSONEL: ['Görev alan personel', gorevli + ' / ' + d.kisiler.length, 'aktif personel', rozet('Kadro havuzu katılımı', 'bilgi')],
      PROJE: ['Aktif ana proje', String(anaSay), 'Ana proje • ' + altSay + ' alt proje', rozet('Dönemde atama alan', 'mor')],
      KAPASITE: ['Kapasite doluluğu / dış saha payı', dol == null ? '—' : '%' + sayi(dol), 'Dış saha: %' + sayi(sahaPay) + ' (' + sayi(saha) + ' ag)', rozet('Merkez – dış saha dengesi', 'bilgi')],
      TATIL: ['Tatilde çalışma', sayi(tatil), 'adam-gün', rozet('Hafta sonu / resmi tatil görevleri', 'uyari')]
    };
    return E('section', 'donem-kpi-serit', kpiSira.map((id) => {
      const k = T[id];
      const kart = h('article', { class: 'donem-kpi', draggable: 'true', title: 'Kart sırasını değiştirmek için sürükleyip bırakın' },
        E('div', 'dk-ust', h('span', null, k[0]), h('span', { class: 'dk-tutamac' }, '⋮⋮')), E('div', 'dk-orta', h('span', { class: 'dk-sayi' }, k[1]), h('span', { class: 'dk-birim' }, k[2])), E('div', 'dk-alt', k[3]));
      kart.addEventListener('dragstart', (ev) => { d.surukle = id; kart.classList.add('surukleniyor'); ev.dataTransfer.effectAllowed = 'move'; });
      kart.addEventListener('dragover', (ev) => { ev.preventDefault(); kart.classList.add('hedef-uzerinde'); });
      kart.addEventListener('dragleave', () => kart.classList.remove('hedef-uzerinde'));
      kart.addEventListener('dragend', () => kart.classList.remove('surukleniyor'));
      kart.addEventListener('drop', (ev) => {
        ev.preventDefault(); if (!d.surukle || d.surukle === id) return;
        const s = kpiSira.filter((x) => x !== d.surukle); s.splice(s.indexOf(id), 0, d.surukle); kpiSira = s;
        try { localStorage.setItem(KPI_ANAHTAR, JSON.stringify(s)); } catch (e) { /* kalıcı olmaz, sorun değil */ }
        ciz(); toast('KPI kart sırası güncellendi.');
      });
      return kart;
    }));
  }

  // ---- Görsel panel ----
  function ipucuAyar(el, html) {
    el.addEventListener('mousemove', (ev) => { ipucu.replaceChildren(...html()); ipucu.style.display = 'block'; ipucu.style.left = Math.min(window.innerWidth - 240, ev.clientX + 14) + 'px'; ipucu.style.top = Math.min(window.innerHeight - 110, ev.clientY + 14) + 'px'; });
    el.addEventListener('mouseleave', () => { ipucu.style.display = 'none'; });
  }
  function gorselPanel() {
    const ms = merkezSaha(), agac = agacProje();
    const enYuksek = Math.max(1, ...agac.map((p) => p.adamGun)), toplam = topla(agac, (p) => p.adamGun) || 1;
    const sol = E('div', 'yatay-grafik-liste', agac.map((p) => {
      const x = ms.get(p.ad) || { merkez: 0, saha: 0 }, t = (x.merkez + x.saha) || 1, olcek = (p.adamGun / enYuksek) * 100;
      const mg = (x.merkez / t) * olcek, sg = (x.saha / t) * olcek;
      const sat = E('div', 'yg-satir', E('div', 'yg-ust', h('strong', null, p.ad), h('span', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1))' }, sayi(p.adamGun) + ' ag (%' + sayi((p.adamGun / toplam) * 100) + ')')),
        E('div', 'yg-cubuk', h('div', { class: 'yg-merkez', style: 'width:' + mg.toFixed(1) + '%' }, mg > 15 ? sayi(x.merkez) + ' Merkez' : ''), h('div', { class: 'yg-saha', style: 'width:' + sg.toFixed(1) + '%' }, sg > 15 ? sayi(x.saha) + ' Saha' : '')));
      ipucuAyar(sat, () => [h('strong', null, p.ad), h('br'), 'Toplam: ' + sayi(p.adamGun) + ' ag', h('br'), '🏢 Merkez: ' + sayi(x.merkez) + ' ag', h('br'), '🛰️ Dış saha: ' + sayi(x.saha) + ' ag']);
      return sat;
    }));
    let kalem = [];
    if (d.sagMod === 'FAALIYET') agac.forEach((p) => p.altlar.forEach((a) => kalem.push({ et: a.ad === 'Genel' ? p.ad : a.ad, alt: p.ad, deger: a.adamGun, ek: a.kisi + ' personel • ' + a.gun + ' görev günü' })));
    else d.kisiler.forEach((k) => kalem.push({ et: k.ad, alt: k.bolum || '', deger: k.adamGun, ek: (k.projeler || []).map((p) => p.ana).join(', ') }));
    kalem = kalem.sort((a, b) => b.deger - a.deger).slice(0, 6);
    const W = 540, H = 210, pL = 36, pR = 14, pT = 18, pB = 42, cw = W - pL - pR, ch = H - pT - pB, mx = Math.max(5, ...kalem.map((x) => x.deger)) * 1.18, adim = cw / Math.max(1, kalem.length);
    const ns = 'http://www.w3.org/2000/svg';
    const sv = (tag, a, t) => { const e = document.createElementNS(ns, tag); Object.entries(a || {}).forEach(([k, v]) => e.setAttribute(k, v)); if (t != null) e.textContent = t; return e; };
    const svg = sv('svg', { viewBox: '0 0 ' + W + ' ' + H, width: '100%', role: 'img', 'aria-label': 'En yoğun efor kalemleri' }); svg.style.cssText = 'min-width:420px;height:auto;display:block';
    for (let i = 0; i <= 4; i++) { const v = (mx / 4) * i, y = pT + ch - (v / mx) * ch; svg.append(sv('line', { x1: pL, y1: y, x2: W - pR, y2: y, stroke: 'var(--cizgi)', 'stroke-dasharray': '3 3' }), sv('text', { x: pL - 6, y: y + 3, 'text-anchor': 'end', fill: 'var(--soluk)', style: 'font-size:calc(10px * var(--yk,1))', 'font-weight': 700 }, String(Math.round(v)))); }
    kalem.forEach((it, i) => {
      const xm = pL + adim * i + adim / 2, bw = Math.min(34, adim * 0.54), bh = (it.deger / mx) * ch, y = pT + ch - bh;
      const g = sv('g', { style: 'cursor:pointer' });
      g.append(sv('rect', { x: xm - bw / 2, y, width: bw, height: bh, rx: 5, fill: 'var(--vurgu)' }), sv('text', { x: xm, y: y - 5, 'text-anchor': 'middle', fill: 'var(--yazi)', style: 'font-size:calc(10.5px * var(--yk,1))', 'font-weight': 800 }, sayi(it.deger)),
        sv('text', { x: xm, y: H - 22, 'text-anchor': 'middle', fill: 'var(--yazi)', style: 'font-size:calc(10px * var(--yk,1))', 'font-weight': 700 }, it.et.length > 13 ? it.et.slice(0, 12) + '…' : it.et), sv('text', { x: xm, y: H - 9, 'text-anchor': 'middle', fill: 'var(--soluk)', style: 'font-size:calc(9px * var(--yk,1))' }, (it.alt || '').slice(0, 14)));
      ipucuAyar(g, () => [h('strong', null, it.et), h('br'), it.alt, h('br'), 'Efor: ' + sayi(it.deger) + ' adam-gün', h('br'), it.ek]);
      svg.append(g);
    });
    const mod = (k, ad) => h('button', { type: 'button', class: 'btn kucuk' + (d.sagMod === k ? ' aktif-donem' : ''), onclick: () => { d.sagMod = k; ciz(); } }, ad);
    return E('section', 'kart',
      E('div', 'grafik-panel-ust', h('button', { type: 'button', class: 'grafik-ac-btn', onclick: () => { d.panelAcik = !d.panelAcik; ciz(); } }, h('span', null, d.panelAcik ? '▾' : '▸'), h('span', null, 'Görsel efor ve kapasite dağılımı')),
        h('span', { style: 'font-size:calc(11.5px * var(--yk,1));color:var(--soluk)' }, 'Merkez – dış saha yük dağılımı ve en yoğun efor kalemleri (yerleşke adında Merkez/Gölbaşı geçenler Merkez sayılır)')),
      d.panelAcik ? E('div', 'grafik-izgara',
        E('div', 'grafik-kutu', E('div', 'gk-baslik', h('span', null, 'Ana proje bazlı Merkez ve dış saha'), E('div', 'lejant-satir', E('span', 'lejant-og', h('span', { class: 'lejant-kare', style: 'background:var(--vurgu)' }), 'Merkez'), E('span', 'lejant-og', h('span', { class: 'lejant-kare', style: 'background:#d97706' }), 'Dış saha'))), agac.length ? sol : h('div', { class: 'alt' }, 'Bu dönemde atama yok.')),
        E('div', 'grafik-kutu', E('div', 'gk-baslik', h('span', null, 'En yoğun efor kalemleri (adam-gün)'), E('div', 'satir', mod('FAALIYET', 'Alt proje / faaliyet'), mod('PERSONEL', 'Personel'))), kalem.length ? h('div', { style: 'width:100%;overflow-x:auto' }, svg) : h('div', { class: 'alt' }, 'Bu dönemde atama yok.'))) : null);
  }

  // ---- ▾ sırala ve süz ----
  function thF(tablo, anahtar, ad, sag) {
    const aktif = Boolean(d.filtre[tablo][anahtar]);
    return h('th', { class: sag ? 'sayisal' : null }, E('div', 'th-ic', h('span', null, ad), h('button', { type: 'button', class: 'sutun-filtre-btn' + (aktif ? ' aktif' : ''), title: 'Sırala ve süz', onclick: (ev) => { ev.stopPropagation(); popAc(ev.currentTarget, tablo, anahtar, ad); } }, aktif ? '⧩' : '▾')));
  }
  function popAc(dugme, tablo, anahtar, ad) {
    popKapat();
    const kaynak = tablo === 'PROJE' ? agacProje() : kisiSatirlari();
    const degerler = [...new Set(kaynak.map((r) => String(r[anahtar] == null ? '' : r[anahtar])))].sort((a, b) => a.localeCompare(b, 'tr', { numeric: true }));
    const secili = d.filtre[tablo][anahtar];
    const kutular = degerler.map((v) => h('input', { type: 'checkbox', value: v, checked: !secili || secili.includes(v) }));
    const sirala = (y) => { d.sira[tablo] = { s: anahtar, y }; popKapat(); ciz(); };
    const r = dugme.getBoundingClientRect();
    const pop = h('div', { class: 'excel-popover acik', onclick: (ev) => ev.stopPropagation() },
      h('div', { style: 'font-weight:800;border-bottom:1px solid var(--cizgi);padding-bottom:5px' }, ad + ' — sırala ve süz'),
      E('div', 'ep-sira-grup', h('button', { type: 'button', class: 'btn kucuk', onclick: () => sirala('asc') }, '↑ Artan'), h('button', { type: 'button', class: 'btn kucuk', onclick: () => sirala('desc') }, '↓ Azalan')),
      E('div', 'ep-deger-liste', degerler.map((v, i) => h('label', { class: 'ep-check-satir' }, kutular[i], h('span', null, v || '(boş)')))),
      h('div', { style: 'display:flex;justify-content:space-between;gap:6px' },
        h('button', { type: 'button', class: 'btn kucuk', onclick: () => { delete d.filtre[tablo][anahtar]; popKapat(); ciz(); } }, 'Temizle'),
        h('button', { type: 'button', class: 'btn kucuk ana', onclick: () => { const s = kutular.filter((k) => k.checked).map((k) => k.value); if (s.length === kutular.length || !s.length) delete d.filtre[tablo][anahtar]; else d.filtre[tablo][anahtar] = s; popKapat(); ciz(); } }, 'Uygula')));
    pop.style.display = 'flex'; pop.style.left = Math.min(window.innerWidth - 260, Math.max(10, r.left - 160)) + 'px'; pop.style.top = Math.min(window.innerHeight - 300, r.bottom + 6) + 'px';
    d.pop = pop; document.body.append(pop);
  }
  function popKapat() { if (d.pop) { d.pop.remove(); d.pop = null; } }
  const sirala = (liste, tablo) => { const { s, y } = d.sira[tablo]; return liste.sort((a, b) => { const x = a[s], z = b[s], c = typeof x === 'number' ? x - z : String(x == null ? '' : x).localeCompare(String(z == null ? '' : z), 'tr'); return y === 'asc' ? c : -c; }); };
  const suz = (liste, tablo) => Object.entries(d.filtre[tablo]).reduce((l, [k, v]) => l.filter((r) => v.includes(String(r[k] == null ? '' : r[k]))), liste);
  const tarihAralik = (a, b) => (a ? takvimTarihYaz(a) : '-') + ' → ' + (b ? takvimTarihYaz(b) : '-');
  const payHucre = (pay, sol) => h('td', null, E('div', 'pay-cubuk-sar', E('div', 'pay-iz', h('div', { class: 'pay-dolgu', style: 'width:' + Math.min(100, pay).toFixed(1) + '%' + (sol ? ';opacity:.75' : '') })), h('span', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1))' }, '%' + sayi(pay))));
  const agacBtn = (ac, tikla) => h('button', { type: 'button', class: 'agac-btn', onclick: tikla }, ac ? '▾' : '▸');
  const aracSatir = (baslik, aciklama, ...sag) => E('div', 'tablo-arac-satir', h('div', null, h('strong', { style: 'font-size:calc(14px * var(--yk,1))' }, baslik), h('div', { style: 'font-size:calc(11.5px * var(--yk,1));color:var(--soluk)' }, aciklama)), E('div', 'satir', ...sag));
  const bosKart = (m) => E('div', 'kart', h('span', { style: 'color:var(--soluk)' }, m));

  // ---- 1. Proje adam-gün ----
  function projeSekmesi() {
    if (!d.proje.length) return bosKart('Bu dönemde atama yok.');
    const liste = sirala(suz(agacProje(), 'PROJE'), 'PROJE'), toplam = topla(liste, (p) => p.adamGun) || 1;
    const satir = [];
    liste.forEach((p) => {
      const ac = Boolean(d.acik[p.id]);
      satir.push(h('tr', { class: 'grup-ana' }, h('td', null, agacBtn(ac, () => { d.acik[p.id] = !ac; ciz(); }), ' ', E('span', 'sv-hap sv-ANA', 'ANA'), ' ' + p.ad), payHucre((p.adamGun / toplam) * 100), mono(tarihAralik(p.ilk, p.son), false, 'font-size:calc(11.5px * var(--yk,1))'), mono(p.kisi, true), mono(p.gun, true), mono(p.talep, true), mono(sayi(p.adamGun), true, 'color:var(--vurgu)')));
      if (!ac) return;
      p.altlar.forEach((a) => {
        const aa = Boolean(d.acik[a.id]);
        satir.push(h('tr', { class: 'grup-alt' }, h('td', { style: 'padding-left:32px' }, agacBtn(aa, () => { d.acik[a.id] = !aa; ciz(); }), ' ', E('span', 'sv-hap sv-ALT', 'ALT'), ' ' + a.ad), payHucre((a.adamGun / toplam) * 100, true), mono(tarihAralik(a.ilk, a.son), false, 'font-size:calc(11px * var(--yk,1));color:var(--soluk)'), mono(a.kisi, true), mono(a.gun, true), mono(a.talep, true), mono(sayi(a.adamGun), true)));
        if (aa) a.fa.forEach((f) => satir.push(h('tr', null, h('td', { style: 'padding-left:64px;color:var(--soluk)' }, E('span', 'sv-hap sv-PRS', 'FAALİYET'), ' ' + f.ad), mono('%' + sayi((f.adamGun / toplam) * 100), false, 'font-size:calc(11px * var(--yk,1));color:var(--soluk)'), mono(tarihAralik(f.ilk, f.son), false, 'font-size:calc(11px * var(--yk,1));color:var(--soluk)'), mono(f.kisi, true), mono(f.gun, true), mono(f.talep, true), mono(sayi(f.adamGun), true))));
      });
    });
    const hepsi = (ac) => { agacProje().forEach((p) => { d.acik[p.id] = ac; p.altlar.forEach((a) => { d.acik[a.id] = ac; }); }); ciz(); };
    const n = Object.keys(d.filtre.PROJE).length;
    return E('div', null, aracSatir('Proje adam-gün dağılımı (ana proje → alt proje → faaliyet)', 'Başlıklardaki ▾ ile sıralama ve değer bazlı süzme yapabilirsiniz.',
      n ? h('button', { type: 'button', class: 'btn kucuk', onclick: () => { d.filtre.PROJE = {}; ciz(); } }, '✕ Süzgeçleri temizle (' + n + ')') : null, h('button', { type: 'button', class: 'btn kucuk', onclick: () => hepsi(true) }, 'Tümünü aç'), h('button', { type: 'button', class: 'btn kucuk', onclick: () => hepsi(false) }, 'Tümünü daralt')),
      E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, thF('PROJE', 'ad', 'Ana proje / alt proje / faaliyet'), h('th', null, '% pay'), h('th', null, 'Aktif tarih (ilk → son)'), thF('PROJE', 'kisi', 'Kişi', true), thF('PROJE', 'gun', 'Gün', true), thF('PROJE', 'talep', 'Talep', true), thF('PROJE', 'adamGun', 'Adam-gün', true))), h('tbody', null, satir))));
  }

  // ---- 2. Proje kırılımı (ağaç) ----
  function kirilimSekmesi() {
    if (!d.kirilim.length) return bosKart('Bu dönemde atama yok.');
    // Ana → (Alt; "Genel" gizli) → Yerleşke → Personel
    const kok = new Map();
    const al = (m, k, ad, tur) => { if (!m.has(k)) m.set(k, { id: k, ad, tur, alt: new Map(), sicil: new Set(), adamGun: 0, gun: 0 }); return m.get(k); };
    d.kirilim.forEach((r) => {
      const a = al(kok, r.ana, r.ana, 'ANA'); let ust = a; const yol = [a];
      if (r.alt && r.alt !== 'Genel') { ust = al(a.alt, r.ana + '|' + r.alt, r.alt, 'ALT'); yol.push(ust); }
      const y = al(ust.alt, ust.id + '|' + r.yerleske, r.yerleske, analizMerkezMi(r.yerleske) ? 'MERKEZ' : 'SAHA'); yol.push(y);
      const p = al(y.alt, y.id + '|' + r.sicil, r.ad, 'PRS'); yol.push(p);
      yol.forEach((n) => { n.sicil.add(r.sicil); n.adamGun += r.adamGun; n.gun += r.gun; });
    });
    const ara = d.ara.trim().toLowerCase(), toplam = topla([...kok.values()], (x) => x.adamGun) || 1, satir = [];
    const eslesir = (n) => n.ad.toLowerCase().includes(ara) || [...n.alt.values()].some(eslesir);
    const gez = (l, der) => l.forEach((n) => {
      if (ara && !eslesir(n)) return;
      const cocuk = [...n.alt.values()], ac = ara ? true : Boolean(d.acik['K' + n.id]);
      const et = n.tur === 'ANA' ? E('span', 'sv-hap sv-ANA', 'ANA PROJE') : n.tur === 'ALT' ? E('span', 'sv-hap sv-ALT', 'ALT PROJE') : n.tur === 'MERKEZ' ? E('span', 'sv-hap sv-YER-M', '🏢 Merkez') : n.tur === 'SAHA' ? E('span', 'sv-hap sv-YER-S', '🛰️ Saha') : E('span', 'sv-hap sv-PRS', '👷 Personel');
      satir.push(h('tr', { class: n.tur === 'ANA' ? 'grup-ana' : n.tur === 'ALT' ? 'grup-alt' : null }, h('td', null, E('div', null, h('div', { style: 'display:flex;align-items:center;padding-left:' + der * 24 + 'px' }, cocuk.length ? agacBtn(ac, () => { d.acik['K' + n.id] = !ac; ciz(); }) : h('span', { style: 'display:inline-block;width:27px' }), h('span', null, n.ad)))), h('td', null, et), mono(n.sicil.size, true), mono(n.gun, true), mono(sayi(n.adamGun), true, n.tur === 'ANA' ? 'color:var(--vurgu)' : null), payHucre((n.adamGun / toplam) * 100)));
      if (cocuk.length && ac) gez(cocuk, der + 1);
    });
    gez([...kok.values()], 0);
    const hepsi = (ac) => { const g = (l) => l.forEach((n) => { d.acik['K' + n.id] = ac; g([...n.alt.values()]); }); g([...kok.values()]); ciz(); };
    const arama = h('input', { type: 'text', class: 'tarih-inp', style: 'min-width:215px', placeholder: 'Proje, yerleşke veya personel ara…', value: d.ara, 'aria-label': 'Kırılımda ara' });
    arama.addEventListener('input', () => { d.ara = arama.value; ciz(); const y = kap.querySelector('input[aria-label="Kırılımda ara"]'); if (y) { y.focus(); y.setSelectionRange(y.value.length, y.value.length); } });
    return E('div', null, aracSatir('Proje kırılımı (ana proje → alt proje → yerleşke → personel)', 'Alt projesi olmayan ana projelerde "Genel" düğümü gizlenir, yerleşkeler doğrudan ana projeye bağlanır.', arama, h('button', { type: 'button', class: 'btn kucuk', onclick: () => hepsi(true) }, 'Tümünü aç'), h('button', { type: 'button', class: 'btn kucuk', onclick: () => hepsi(false) }, 'Tümünü daralt')),
      E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, h('th', null, 'Hiyerarşi'), h('th', null, 'Düğüm türü'), h('th', { class: 'sayisal' }, 'Kişi'), h('th', { class: 'sayisal' }, 'Gün'), h('th', { class: 'sayisal' }, 'Adam-gün'), h('th', null, 'Dönem payı'))), h('tbody', null, satir))));
  }

  // ---- 3. Personel kapasite ve efor ----
  function personelSekmesi() {
    const ara = d.kisiAra.trim().toLowerCase();
    let liste = kisiSatirlari();
    if (d.bolum) liste = liste.filter((k) => k.bolum === d.bolum);
    if (ara) liste = liste.filter((k) => (k.ad || '').toLowerCase().includes(ara) || String(k.sicil).includes(ara));
    liste = sirala(suz(liste, 'PERSONEL'), 'PERSONEL');
    const arama = h('input', { type: 'text', class: 'tarih-inp', style: 'min-width:185px', placeholder: 'Ad veya sicil ara…', value: d.kisiAra, 'aria-label': 'Personel ara' });
    arama.addEventListener('input', () => { d.kisiAra = arama.value; ciz(); const y = kap.querySelector('input[aria-label="Personel ara"]'); if (y) { y.focus(); y.setSelectionRange(y.value.length, y.value.length); } });
    const bol = h('select', { 'aria-label': 'Bölüm', onchange: (ev) => { d.bolum = ev.target.value; ciz(); } }, h('option', { value: '' }, 'Tüm bölümler'), d.bolumler.map((b) => h('option', { value: b, selected: b === d.bolum }, b)));
    const satir = liste.map((k) => {
      const t = Math.max(1, (k.gun || 0) + (k.izinGun || 0) + (k.raporGun || 0) + (k.musaitGun || 0)), yz = (x) => ((x || 0) / t * 100).toFixed(1) + '%';
      const cubuk = E('div', 'kapasite-cubuk', h('div', { class: 'kap-gorev', style: 'width:' + yz(k.gun) }), yon ? [h('div', { class: 'kap-izin', style: 'width:' + yz(k.izinGun) }), h('div', { class: 'kap-rapor', style: 'width:' + yz(k.raporGun) }), h('div', { class: 'kap-musait', style: 'width:' + yz(k.musaitGun) })] : null);
      return h('tr', { class: 'tiklanabilir', onclick: () => cekmeceAc(k) },
        h('td', null, h('strong', null, k.ad), ' ', h('span', { class: 'mono', style: 'font-size:calc(11px * var(--yk,1));color:var(--soluk)' }, '(#' + k.sicil + ')')), h('td', { style: 'font-size:calc(12px * var(--yk,1))' }, k.bolum || ''), h('td', null, cubuk),
        h('td', { class: 'sayisal' }, yon ? rozet('%' + sayi(k.doluluk), k.doluluk >= 75 ? 'iyi' : 'bilgi') : '—'), mono(sayi(k.adamGun), true, 'color:var(--vurgu)'), mono(k.gun, true),
        yon ? [mono(k.izinGun == null ? '' : sayi(k.izinGun), true, 'color:' + (k.izinGun > 0 ? 'var(--uyari)' : 'var(--soluk)')), mono(k.raporGun == null ? '' : k.raporGun, true, 'color:' + (k.raporGun > 0 ? 'var(--kotu)' : 'var(--soluk)')), mono(k.musaitGun == null ? '' : sayi(k.musaitGun), true, 'color:var(--iyi)'), mono(k.tatilCalismaGun == null ? '' : sayi(k.tatilCalismaGun), true, 'color:' + (k.tatilCalismaGun > 0 ? 'var(--mor)' : 'var(--soluk)'))] : null,
        h('td', null, (k.projeler || []).map((p) => E('span', 'proje-cip', p.ana))));
    });
    return E('div', null, aracSatir('Personel kapasite ve efor analizi', 'Günlük zaman çizelgesini ve görev detaylarını açmak için personel satırına tıklayın.', arama, bol, h('button', { type: 'button', class: 'btn kucuk', onclick: () => excel({ tur: 'personel', bolum: d.bolum, q: d.kisiAra }) }, 'Excel\'e aktar')),
      liste.length ? E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, thF('PERSONEL', 'ad', 'Personel ve sicil'), thF('PERSONEL', 'bolum', 'Bölüm'), h('th', null, yon ? 'Kapasite (görev / izin / rapor / müsait)' : 'Görev doluluk çubuğu'), thF('PERSONEL', 'doluluk', 'Doluluk', true), thF('PERSONEL', 'adamGun', 'Adam-gün', true), h('th', { class: 'sayisal' }, 'Görev günü'),
        yon ? [h('th', { class: 'sayisal' }, 'İzin'), h('th', { class: 'sayisal' }, 'Rapor'), h('th', { class: 'sayisal' }, 'Müsait gün'), h('th', { class: 'sayisal' }, 'Tatilde çalışma')] : null, h('th', null, 'Projeler'))), h('tbody', null, satir))) : bosKart('Bu dönemde personel kaydı yok.'));
  }

  // ---- Personel çekmecesi ----
  async function cekmeceAc(k) {
    let satirlar = [];
    try { satirlar = await Kopru.cagir('analizPersonelDetay', { sicil: k.sicil, bas: d.bas, bit: d.bit }); } catch (e) { hata(e); return; }
    const gun = new Map();
    satirlar.forEach((r) => { const l = gun.get(r.tarih) || []; l.push(r); gun.set(r.tarih, l); });
    const b = new Date(d.bas + 'T00:00:00'), s = new Date(d.bit + 'T00:00:00'), hucre = [];
    for (let x = new Date(b); x <= s && hucre.length < 93; x.setDate(x.getDate() + 1)) {
      const iso = analizIso(x), l = gun.get(iso) || [], hs = x.getDay() === 0 || x.getDay() === 6;
      let durum = 'BOS';
      if (l.some((r) => r.tur === 'RAPOR')) durum = yon ? 'RAPOR' : 'TATIL'; else if (l.some((r) => r.tur === 'IZIN')) durum = yon ? 'IZIN' : 'TATIL';
      else if (l.some((r) => r.tur === 'GOREV')) durum = hs ? 'TATIL_CALISMA' : l.some((r) => r.zaman === 'TAM') ? 'TAM' : l.some((r) => r.zaman === 'OO') ? 'OO' : 'OS'; else if (hs) durum = 'TATIL';
      hucre.push({ x: new Date(x), iso, durum });
    }
    const ad = { TAM: 'TAM (1.0)', OO: 'ÖÖ (0.5)', OS: 'ÖS (0.5)', IZIN: 'İZİN', RAPOR: 'RAPOR', TATIL: 'TATİL', TATIL_CALISMA: 'TATİL+1', BOS: 'MÜSAİT' };
    const bas1 = (hucre[0] && (hucre[0].x.getDay() + 6) % 7) || 0;
    const izgara = E('div', 'takvim-28-izgara', ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'].map((g) => E('div', 'tk-gun-baslik', g)), Array.from({ length: bas1 }, () => h('div')),
      hucre.map((c) => h('div', { class: 'tk-hucre tk-' + c.durum, title: takvimTarihYaz(c.iso) + ' — ' + ad[c.durum] }, E('span', 'tk-gun-no', String(c.x.getDate()).padStart(2, '0') + '.' + String(c.x.getMonth() + 1).padStart(2, '0')), E('span', 'tk-kod', ad[c.durum]))));
    const gorevler = satirlar.filter((r) => r.tur === 'GOREV');
    const durum = { arka: null, esc: null };
    const kapat = () => { if (durum.arka) durum.arka.remove(); document.removeEventListener('keydown', durum.esc); };
    durum.esc = (ev) => { if (ev.key === 'Escape') kapat(); };
    const arka = E('div', 'cekmeceler-arka acik', E('div', 'cekmece-panel',
      E('div', 'cekmece-ust', h('div', null, h('div', { style: 'font-size:calc(11px * var(--yk,1));text-transform:uppercase;opacity:.8' }, 'Personel dönem detayı ve günlük zaman çizelgesi'), h('h2', { style: 'font-size:calc(18px * var(--yk,1));margin:2px 0 0' }, k.ad + ' ', h('span', { class: 'mono', style: 'font-size:calc(13px * var(--yk,1));opacity:.85' }, '(#' + k.sicil + ')')), h('div', { style: 'font-size:calc(12px * var(--yk,1));opacity:.85' }, k.bolum || '')), h('button', { type: 'button', class: 'btn kucuk', onclick: kapat }, '✕ Kapat')),
      E('div', 'cekmece-ic',
        h('div', { style: 'display:flex;flex-wrap:wrap;gap:7px' }, rozet('Toplam efor: ' + sayi(k.adamGun) + ' adam-gün', 'bilgi'), rozet('Görev günü: ' + k.gun, 'iyi'),
          yon ? [rozet('İzin: ' + (k.izinGun == null ? 0 : sayi(k.izinGun)), 'uyari'), rozet('Rapor: ' + (k.raporGun || 0), 'kotu'), rozet('Müsait: ' + (k.musaitGun == null ? 0 : sayi(k.musaitGun)), 'iyi'), rozet('Tatilde çalışma: ' + sayi(k.tatilCalismaGun), 'mor')] : rozet('İzin/rapor kayıtları bu rolde gizlidir', 'uyari')),
        E('div', 'kart', h('strong', { style: 'font-size:calc(13px * var(--yk,1))' }, 'Günlük zaman çizelgesi (' + takvimTarihYaz(d.bas) + ' – ' + takvimTarihYaz(d.bit) + ')'), h('div', { style: 'height:8px' }), izgara),
        E('div', 'kart', h('strong', { style: 'font-size:calc(13px * var(--yk,1));display:block;margin-bottom:9px' }, 'Konum / yerleşke detaylı görev tablosu (' + gorevler.length + ' kayıt)'),
          E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, h('th', null, 'Tarih'), h('th', null, 'Dilim'), h('th', null, 'Ana / alt proje / faaliyet'), h('th', null, 'Kod'), h('th', null, 'Sorumlu'))),
            h('tbody', null, gorevler.map((r) => h('tr', null, mono(takvimTarihYaz(r.tarih) + ' ' + takvimGun(r.tarih), false, 'font-size:calc(11.5px * var(--yk,1))'), h('td', null, rozet(atamaTamAd(r.zaman), 'bilgi')), h('td', null, h('strong', null, r.ana + ' › ' + r.alt), ' › ' + r.faaliyet), mono(r.kod || '', false, 'font-size:calc(11.5px * var(--yk,1))'), h('td', null, r.sorumlu || ''))))))),
        h('div', { class: 'satir' }, h('button', { type: 'button', class: 'btn excel', onclick: () => excel({ tur: 'detay', sicil: k.sicil }) }, '📥 Excel\'e aktar')))));
    durum.arka = arka;
    arka.addEventListener('click', (ev) => { if (ev.target === arka) kapat(); });
    document.addEventListener('keydown', durum.esc);
    kap.append(arka);
  }

  // ---- 4. Arşiv ----
  function arsivSekmesi() {
    const arama = h('input', { type: 'text', class: 'tarih-inp', style: 'min-width:220px', placeholder: 'Kişi, proje ya da görev ara…', value: d.aq, 'aria-label': 'Arşiv ara' });
    arama.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') { d.aq = arama.value; yukle(); } });
    const mod = (k, ad) => h('button', { type: 'button', class: 'btn kucuk' + (d.arsivMod === k ? ' aktif-donem' : ''), onclick: () => { d.arsivMod = k; ciz(); } }, ad);
    const satirYaz = (r, ic) => h('tr', null, h('td', { style: ic ? 'padding-left:32px' : null }, r.personel || ''), h('td', null, r.bolum || ''), h('td', null, r.proje || ''), h('td', null, r.gorevMetni || ''), h('td', null, r.sorumlu || ''));
    let govde = [];
    if (d.arsivMod === 'DUZ') govde = d.arsiv.map((r) => satirYaz(r, false));
    else {
      const anahtar = d.arsivMod === 'PROJE' ? 'proje' : 'personel', g = new Map();
      d.arsiv.forEach((r) => { const a = r[anahtar] || '(belirsiz)'; if (!g.has(a)) g.set(a, []); g.get(a).push(r); });
      g.forEach((l, a) => { const key = d.arsivMod + '_' + a, ac = d.arsivAcik[key] !== false;
        govde.push(h('tr', { class: 'grup-ana' }, h('td', { colspan: 5 }, agacBtn(ac, () => { d.arsivAcik[key] = !ac; ciz(); }), ' ' + a + ' ', E('span', 'rozet mor', l.length + ' kayıt'))));
        if (ac) l.forEach((r) => govde.push(satirYaz(r, true))); });
    }
    return E('div', null, aracSatir('Arşiv — eski araçtan aktarılan geçmiş görevler', 'Tarihi bilinmeyen "kim hangi projeye gitti" kayıtları (en fazla 2000 satır).', arama, h('button', { type: 'button', class: 'btn kucuk', onclick: () => { d.aq = arama.value; yukle(); } }, 'Ara'), mod('DUZ', 'Düz liste'), mod('PROJE', 'Projeye göre'), mod('PERSONEL', 'Personele göre'), h('button', { type: 'button', class: 'btn excel', onclick: () => excel({ tur: 'arsiv', ana: d.ana, q: d.aq }) }, '📥 Excel\'e aktar')),
      d.arsiv.length ? E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, ['Personel', 'Bölüm', 'Proje', 'Görev', 'Sorumlu'].map((x) => h('th', null, x)))), h('tbody', null, govde))) : bosKart('Kayıt yok.'));
  }

  function atanamadiSekmesi() {
    const l = d.atanamayan || [], ozet = new Map();
    l.forEach((r) => ozet.set(r.neden || '(belirtilmemiş)', (ozet.get(r.neden || '(belirtilmemiş)') || 0) + (Number(r.eksik) || 0)));
    return E('div', null, E('div', 'alt', 'Personel bulunamadığı için talepten düşülen gün/dilimler (seçili tarih aralığı). Toplam eksik: ' + l.reduce((a, r) => a + (Number(r.eksik) || 0), 0) + ' kişi-dilim.'),
      ozet.size ? E('div', 'satir', ...[...ozet].map(([n, k]) => E('span', 'rozet mor', n + ': ' + k))) : null,
      l.length ? E('div', 'tablo-sar', h('table', { class: 'veri-tablo' }, h('thead', null, h('tr', null, ['Talep', 'Tarih', 'Dilim', 'Proje', 'Faaliyet', 'Yer', 'Eksik', 'Neden', 'Bildiren', 'Zaman'].map((x) => h('th', null, x)))),
        h('tbody', null, l.map((r) => h('tr', null, h('td', null, r.kod), h('td', null, r.tarih), h('td', null, r.zaman), h('td', null, r.ana || ''), h('td', null, r.faaliyet || ''), h('td', null, r.yerleske || ''), h('td', null, String(r.eksik)), h('td', null, r.neden || ''), h('td', null, r.kaydeden || ''), h('td', null, r.zamani || '')))))) : E('div', 'alt', 'Bu aralıkta atanamayan gün kaydı yok.'));
  }

  function ciz() {
    popKapat();
    const sek = (id, ad) => h('button', { type: 'button', class: 'alt-sekme-btn' + (d.sekme === id ? ' aktif' : ''), role: 'tab', onclick: () => { d.sekme = id; d.detay = null; if (id === 'arsiv' || id === 'atanamadi') yukle(); else ciz(); } }, ad);
    const exc = d.sekme === 'proje' ? () => excel({ tur: 'proje', ana: d.ana }) : d.sekme === 'kirilim' ? () => excel({ tur: 'kirilim', ana: d.ana }) : d.sekme === 'personel' ? () => excel({ tur: 'personel', bolum: d.bolum, q: d.kisiAra }) : () => excel({ tur: 'arsiv', ana: d.ana, q: d.aq });
    const govde = d.yuk ? h('div', { class: 'alt' }, 'Yükleniyor…') : d.sekme === 'proje' ? projeSekmesi() : d.sekme === 'kirilim' ? kirilimSekmesi() : d.sekme === 'personel' ? personelSekmesi() : d.sekme === 'atanamadi' ? atanamadiSekmesi() : arsivSekmesi();
    kap.replaceChildren(h('h1', { style: 'margin:0' }, 'Analiz'),
      E('section', 'kart analiz-ust-kontrol', E('div', 'analiz-alt-sekme-satir', E('div', 'alt-sekme-grup', sek('proje', '📊 Proje adam-gün'), sek('kirilim', '🌳 Proje kırılımı'), sek('personel', '👥 Personel kapasite ve efor'), sek('arsiv', '🗂️ Arşiv'), sek('atanamadi', '🚫 Atanamayan günler')),
        E('div', 'satir', E('span', 'formul-bilgi', 'Tam = 1,0 • ÖÖ = 0,5 • ÖS = 0,5 • Yalnız aktif atamalar' + (yon ? '' : ' • Yalnız kendi talepleriniz')), d.sekme === 'atanamadi' ? null : h('button', { type: 'button', class: 'btn excel', onclick: exc }, '📥 Excel\'e aktar'))), filtre()),
      d.sekme === 'arsiv' || d.sekme === 'atanamadi' ? null : kpiSerit(), d.sekme === 'arsiv' || d.sekme === 'atanamadi' ? null : gorselPanel(), E('section', 'kart', govde), ipucu);
  }

  document.addEventListener('click', popKapat);
  try { d.anaListe = await Kopru.cagir('analizAnaProjeler'); } catch (e) { /* filtre listesi olmadan da çalışır */ }
  try { d.bolumler = await Kopru.cagir('matrisBolumler'); } catch (e) { /* aynı */ }
  ciz(); await yukle();
  return kap;
}
