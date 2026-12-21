// Dilim 99 (yalnız Merkez Yönetici): Kadro Tahmini (önümüzdeki günler: gerekli / atanmış / eksik / müsait saha personeli) ve Yük Dengesi (kişi başı doluluk).
// Yetki sunucudadır (sp_kadro_tahmin, sp_yuk_dengesi: IF gorev.fn_yonetici_mi() = 0 THROW 50023). Tam gün = 1,0; ÖÖ/ÖS = 0,5. Excel dışa aktarımı her sekmededir.
const PLAN_DONEM = [
  ['SON30', 'Son 30 gün', () => [planGunEkle(-29), planGunEkle(0)]],
  ['BUAY', 'Bu ay', () => { const b = new Date(); return [new Date(b.getFullYear(), b.getMonth(), 1), planGunEkle(0)]; }],
  ['SON90', 'Son 90 gün', () => [planGunEkle(-89), planGunEkle(0)]],
  ['ILERI14', 'Önümüzdeki 14 gün', () => [planGunEkle(0), planGunEkle(13)]],
  ['ILERI30', 'Önümüzdeki 30 gün', () => [planGunEkle(0), planGunEkle(29)]],
];
function planGunEkle(n) { const b = new Date(); b.setDate(b.getDate() + n); return b; }
function planSayi(n) { return Number(n || 0).toLocaleString('tr-TR', { minimumFractionDigits: 1, maximumFractionDigits: 1 }); }
function planYuzde(x) { return x == null ? '-' : '%' + Math.round(Number(x) * 100); }
const PLAN_GUN = ['Paz', 'Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt'];

async function planlamaSayfa() {
  const d = { sekme: 'tahmin', gun: 14, tahmin: [], donem: 'SON30', bas: takvimIso(planGunEkle(-29)), bit: takvimIso(planGunEkle(0)), yuk: [], durum: '', bekle: false };
  const kap = h('div', { style: 'display:flex;flex-direction:column;gap:12px;min-width:0' });

  async function yukle() {
    d.bekle = true; ciz();
    try {
      if (d.sekme === 'tahmin') d.tahmin = await Kopru.cagir('kadroTahmin', { gun: d.gun });
      else d.yuk = await Kopru.cagir('yukDengesi', { bas: d.bas, bit: d.bit });
    } catch (e) { hata(e); }
    d.bekle = false; ciz();
  }
  S.yenile = yukle;

  async function excel() {
    try {
      const r = await Kopru.cagir('planlamaExcel', d.sekme === 'tahmin' ? { tur: 'tahmin', gun: d.gun } : { tur: 'yuk', bas: d.bas, bit: d.bit });
      if (!r.iptal) toast('Excel kaydedildi (' + r.satir + ' satır).');
    } catch (e) { hata(e); }
  }

  // Eksik görevlere git: Bekleyen Talepler sayfası yalnız bu görevlerle açılır (Eksik Kadro kartıyla aynı yol).
  function gorevlereGit(l) {
    const ids = [...new Set(l.map((x) => x.talepId))];
    if (!ids.length) return;
    S.sayfa = 'talep'; S.eksikKadro = ids; kabukCiz();
  }

  const DURUM = { TAMAM: ['Tamam', 'iyi'], ACIK: ['Eksik var', 'uyari'], RISK: ['Risk: müsait yetmiyor', 'kotu'] };

  function tahminGovde() {
    const l = d.tahmin;
    const toplamEksik = l.reduce((t, x) => t + Number(x.eksik || 0), 0);
    const risk = l.filter((x) => x.durum === 'RISK');
    const acik = l.filter((x) => x.durum === 'ACIK');
    const gunSec = h('select', { 'aria-label': 'Kaç gün ilerisi', onchange: (e) => { d.gun = Number(e.target.value); yukle(); } },
      [7, 14, 21, 28].map((n) => h('option', { value: n, selected: d.gun === n }, 'Bugünden ' + n + ' gün')));
    const ozet = h('div', { class: 'mesaj ' + (risk.length ? 'kotu' : acik.length ? 'uyari' : 'iyi'), style: 'margin:0' },
      risk.length ? '⚠ ' + risk.length + ' günde eksik kadro müsait saha personelinden fazla: bu günler doldurulamayabilir. Toplam eksik: ' + planSayi(toplamEksik) + ' kişi-gün.'
        : acik.length ? acik.length + ' günde eksik kadro var; müsait personel yetiyor. Toplam eksik: ' + planSayi(toplamEksik) + ' kişi-gün.'
          : 'Önümüzdeki ' + d.gun + ' günde eksik kadro görünmüyor.');
    const satir = (x) => {
      const dt = new Date(x.tarih + 'T00:00:00');
      const [dm, ds] = DURUM[x.durum] || [x.durum, 'bilgi'];
      return h('tr', { class: x.durum === 'RISK' ? 'plan-risk' : null },
        h('td', null, h('b', null, takvimTarihYaz(x.tarih)), ' ', h('span', { class: 'alt' }, PLAN_GUN[dt.getDay()]), x.tatil ? [' ', rozet('Tatil', 'bilgi')] : null),
        h('td', { class: 'sayisal' }, planSayi(x.gerekli)), h('td', { class: 'sayisal' }, planSayi(x.atanan)),
        h('td', { class: 'sayisal' }, h('b', null, planSayi(x.eksik))), h('td', { class: 'sayisal' }, planSayi(x.musait)),
        h('td', null, rozet(dm, ds)),
        h('td', null, x.talepler.length ? h('div', { style: 'display:flex;gap:6px;align-items:center;flex-wrap:wrap' },
          x.talepler.slice(0, 3).map((t) => h('span', { class: 'rozet bilgi', title: t.gorev }, t.kod + ' ' + t.sorumlu + ' (' + t.eksik + ')')),
          x.talepler.length > 3 ? h('span', { class: 'alt' }, '+' + (x.talepler.length - 3)) : null,
          h('button', { type: 'button', class: 'btn kucuk', 'aria-label': takvimTarihYaz(x.tarih) + ' eksik görevlerini göster', onclick: () => gorevlereGit(x.talepler) }, 'Göster')) : ''));
    };
    return [
      h('div', { class: 'satir', style: 'align-items:center;gap:8px' }, gunSec, h('span', { style: 'flex:1' }),
        h('button', { type: 'button', class: 'btn excel', id: 'plan-excel', onclick: excel }, '⬇ Excel')),
      ozet,
      h('div', { class: 'kart', style: 'padding:0;overflow:auto' }, h('table', { style: 'width:100%;min-width:760px' },
        h('thead', null, h('tr', null, ['Tarih', 'Gerekli', 'Atanmış', 'Eksik', 'Müsait saha', 'Durum', 'Eksik görevler'].map((x) => h('th', null, x)))),
        h('tbody', null, l.length ? l.map(satir) : h('tr', null, h('td', { colspan: '7', class: 'alt' }, 'Veri yok.'))))),
      h('div', { class: 'alt' }, 'Kişi-gün: Tam gün = 1,0 • ÖÖ/ÖS = 0,5. Müsait saha = saha rolündeki kişilerin atama, onaylı izin ve rapor düşüldükten sonra boş kalan günü; hafta sonu ve tam gün tatilde 0 sayılır. Yalnız onay bekleyen, kısmen ve tamamen atanmış görevler hesaba girer.')];
  }

  function yukGovde() {
    const l = d.yuk;
    const sayim = (k) => l.filter((x) => x.durum === k).length;
    const ort = l.length ? l[0].ortalama : null;
    const gorunen = d.durum ? l.filter((x) => x.durum === d.durum) : l;
    const donemler = PLAN_DONEM.map(([kod, ad, f]) => h('button', { type: 'button', class: 'btn kucuk' + (d.donem === kod ? ' aktif-donem' : ''),
      onclick: () => { const [b, s] = f(); d.donem = kod; d.bas = takvimIso(b); d.bit = takvimIso(s); yukle(); } }, ad));
    const durumSec = h('select', { 'aria-label': 'Durum süzgeci', onchange: (e) => { d.durum = e.target.value; ciz(); } },
      [['', 'Tümü'], ['YUKSEK', 'Yüksek yük'], ['DUSUK', 'Düşük yük'], ['BOSTA', 'Boşta']].map(([v, a]) => h('option', { value: v, selected: d.durum === v }, a)));
    const YD = { BOSTA: ['Boşta', 'bilgi', 'var(--soluk)'], YUKSEK: ['Yüksek yük', 'kotu', 'var(--kotu)'], DUSUK: ['Düşük yük', 'uyari', 'var(--uyari)'], DENGELI: ['Dengeli', 'iyi', 'var(--iyi)'] };
    const satir = (x) => {
      const [m, s, renk] = YD[x.durum] || [x.durum, 'bilgi', 'var(--soluk)'];
      const w = x.doluluk == null ? 0 : Math.min(100, Math.round(Number(x.doluluk) * 100));
      return h('tr', null,
        h('td', null, h('b', null, x.ad), h('div', { class: 'alt' }, x.bolum || '')),
        h('td', { class: 'sayisal' }, planSayi(x.adamGun)), h('td', { class: 'sayisal' }, x.gun), h('td', { class: 'sayisal' }, x.gorev),
        h('td', { class: 'sayisal' }, planSayi(x.izinGun)), h('td', { class: 'sayisal' }, x.raporGun), h('td', { class: 'sayisal' }, planSayi(x.calisilabilir)),
        h('td', { style: 'min-width:140px' }, h('div', { style: 'display:flex;align-items:center;gap:6px' },
          h('div', { style: 'flex:1;height:8px;border-radius:4px;background:var(--kart-alt);overflow:hidden', role: 'img', 'aria-label': 'Doluluk ' + planYuzde(x.doluluk) },
            h('div', { style: 'height:100%;width:' + w + '%;background:' + renk })), h('b', null, planYuzde(x.doluluk)))),
        h('td', null, rozet(m, s)));
    };
    return [
      h('div', { class: 'satir', style: 'align-items:center;gap:6px;flex-wrap:wrap' }, donemler, h('span', { style: 'flex:1' }), durumSec,
        h('button', { type: 'button', class: 'btn excel', id: 'plan-excel', onclick: excel }, '⬇ Excel')),
      h('div', { class: 'mesaj bilgi', style: 'margin:0' }, takvimTarihYaz(d.bas) + ' – ' + takvimTarihYaz(d.bit) + ' • ' + l.length + ' saha personeli • Ortalama doluluk: ' + planYuzde(ort) +
        ' • Yüksek yük: ' + sayim('YUKSEK') + ' • Düşük yük: ' + sayim('DUSUK') + ' • Boşta: ' + sayim('BOSTA')),
      h('div', { class: 'kart', style: 'padding:0;overflow:auto' }, h('table', { style: 'width:100%;min-width:820px' },
        h('thead', null, h('tr', null, ['Personel', 'Adam-gün', 'Görev günü', 'Görev', 'İzin', 'Rapor', 'Çalışılabilir gün', 'Doluluk', 'Durum'].map((x) => h('th', null, x)))),
        h('tbody', null, gorunen.length ? gorunen.map(satir) : h('tr', null, h('td', { colspan: '9', class: 'alt' }, 'Bu dönemde gösterilecek personel yok.'))))),
      h('div', { class: 'alt' }, 'Doluluk = adam-gün ÷ çalışılabilir gün (iş günü − onaylı izin − rapor). Yüksek yük: ortalamanın 1,25 katından fazla; düşük yük: ortalamanın yarısından az. Yalnız aktif saha personeli ve aktif atamalar.')];
  }

  function ciz() {
    const sek = (id, ad) => h('button', { type: 'button', class: 'alt-sekme-btn' + (d.sekme === id ? ' aktif' : ''), role: 'tab', 'aria-selected': d.sekme === id ? 'true' : 'false', onclick: () => { d.sekme = id; yukle(); } }, ad);
    kap.replaceChildren(
      h('div', { class: 'satir', style: 'align-items:center' }, h('h1', { style: 'margin:0' }, 'Kadro Tahmini & Yük Dengesi')),
      h('div', { class: 'alt-sekme-grup', role: 'tablist' }, sek('tahmin', '🔮 Kadro tahmini'), sek('yuk', '⚖️ Yük dengesi')),
      ...(d.bekle ? [h('div', { class: 'alt' }, 'Yükleniyor…')] : d.sekme === 'tahmin' ? tahminGovde() : yukGovde()));
  }
  await yukle();
  return kap;
}
