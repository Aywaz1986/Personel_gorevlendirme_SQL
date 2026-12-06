// Logo (Dilim 17): sol üst köşede küçük logo + ekranın arkasında silik filigran. Kurum logosu veritabanında (Dilim 56, Yönetici belirler; herkeste aynı); yoksa bu bilgisayarın kendi ayarı (tarayıcı deposu).
const LOGO_MAX = 300 * 1024;
function logoOku() {
  const bs = (v) => Math.max(10, Math.min(200, Math.round(Number(v)) || 46));
  const k = S.kurumLogo;
  if (k && typeof k.img === 'string' && k.img) return { img: k.img, ust: k.ust !== false, filigran: k.filigran !== false, opak: Math.max(2, Math.min(30, Number(k.opak) || 8)), boyut: bs(k.boyut), kurum: true };
  let a = {};
  try { a = JSON.parse(lsOku('ayar.logo') || '{}') || {}; } catch (e) { a = {}; }
  return { img: typeof a.img === 'string' && /^data:image\/(png|jpeg|svg\+xml|webp);base64,/.test(a.img) ? a.img : '', ust: a.ust !== false, filigran: a.filigran !== false, opak: Math.max(2, Math.min(30, Number(a.opak) || 8)), boyut: bs(a.boyut) };
}
function logoYaz(a) { lsYaz('ayar.logo', JSON.stringify(a)); }
function logoUygula() {
  const a = logoOku();
  let f = document.getElementById('filigran');
  if (!a.img || !a.filigran) { if (f) f.remove(); return; }
  if (!f) { f = document.createElement('div'); f.id = 'filigran'; f.setAttribute('aria-hidden', 'true'); document.body.append(f); }
  f.style.backgroundImage = 'url("' + a.img + '")';
  f.style.opacity = String(a.opak / 100);
  f.style.backgroundSize = 'min(' + a.boyut + 'vw, ' + a.boyut + 'vh)';
}
function logoKutusu() {
  const a = logoOku();
  return a.img && a.ust ? h('img', { class: 'logo-img', src: a.img, alt: 'Logo' }) : h('div', { class: 'logo' }, '👥');
}
function ayarLogo() {
  const a = logoOku();
  const kap = h('section', { class: 'kart' }, h('h2', null, 'Logo ve filigran'));
  const yon = !!(S.kimlik && S.kimlik.yonetici);
  const kaydet = () => {
    logoYaz(a); logoUygula();
    if (yon && a.img) Kopru.cagir('logoYaz', { img: a.img, ust: a.ust, filigran: a.filigran, opak: a.opak, boyut: a.boyut }).then(() => { S.kurumLogo = { img: a.img, ust: a.ust, filigran: a.filigran, opak: a.opak, boyut: a.boyut }; }).catch((e) => toast('Kurum logosu kaydedilemedi: ' + (e.message || e), 'kotu'));
  };
  const kaldir = () => { a.img = ''; logoYaz(a); logoUygula(); if (yon) Kopru.cagir('logoYaz', { sil: true }).then(() => { S.kurumLogo = null; logoUygula(); ciz(); }).catch((e) => toast('Kurum logosu kaldırılamadı: ' + (e.message || e), 'kotu')); ciz(); };
  function ciz() {
    const dosya = h('input', { type: 'file', accept: 'image/png,image/jpeg,image/svg+xml,image/webp', 'aria-label': 'Logo dosyası' });
    dosya.addEventListener('change', () => {
      const d = dosya.files && dosya.files[0]; if (!d) return;
      if (d.size > LOGO_MAX) { toast('Logo en çok 300 KB olabilir.', 'kotu'); return; }
      const fr = new FileReader();
      fr.onload = () => { a.img = String(fr.result); kaydet(); ciz(); toast('Logo kaydedildi.'); };
      fr.readAsDataURL(d);
    });
    const SG = 'width:260px;min-width:200px;height:24px;accent-color:var(--vurgu,#2563eb);cursor:pointer';
    const opakDeger = h('b', { style: 'min-width:44px' }, '%' + a.opak);
    const opak = h('input', { type: 'range', min: 2, max: 30, step: 1, value: a.opak, 'aria-label': 'Filigran koyuluğu', style: SG });
    opak.addEventListener('input', () => { a.opak = +opak.value; opakDeger.textContent = '%' + a.opak; kaydet(); });
    const boyutDeger = h('b', { style: 'min-width:44px' }, '%' + a.boyut);
    const boyut = h('input', { type: 'range', min: 10, max: 200, step: 1, value: a.boyut, 'aria-label': 'Filigran boyutu', style: SG });
    boyut.addEventListener('input', () => { a.boyut = +boyut.value; boyutDeger.textContent = '%' + a.boyut; kaydet(); });
    kap.replaceChildren(h('h2', null, 'Logo ve filigran'),
      h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Seçtiğiniz logo sol üst köşede görünür; ekranın arkasında silik filigran olarak da durur. PNG, JPG, SVG veya WebP; en çok 300 KB. ' + (yon ? 'Yönetici olarak kaydettiğiniz logo, boyut ve koyuluk veritabanında saklanır ve tüm personelde aynı görünür.' : 'Kurum logosu Yönetici tarafından belirlenir; yoksa yalnız bu bilgisayarda saklanır.')),
      h('div', { class: 'satir', style: 'align-items:center' },
        a.img ? h('img', { src: a.img, alt: 'Logo önizleme', style: 'height:48px;max-width:160px;object-fit:contain;border:1px solid var(--cizgi);border-radius:8px;padding:4px;background:#fff' }) : h('span', { class: 'alt' }, 'Henüz logo seçilmedi.'),
        dosya,
        a.img ? h('button', { type: 'button', onclick: kaldir }, 'Logoyu kaldır') : null),
      h('div', { class: 'satir', style: 'align-items:center;margin-top:10px' },
        h('label', { class: 'onay' }, h('input', { type: 'checkbox', checked: a.ust, onchange: (e) => { a.ust = e.target.checked; kaydet(); } }), ' Sol üstte göster'),
        h('label', { class: 'onay' }, h('input', { type: 'checkbox', checked: a.filigran, onchange: (e) => { a.filigran = e.target.checked; kaydet(); } }), ' Arka planda filigran'),
        null),
      h('div', { class: 'satir', style: 'align-items:center;margin-top:10px;gap:10px' }, h('span', { style: 'min-width:130px' }, 'Filigran koyuluğu'), opak, opakDeger),
      h('div', { class: 'satir', style: 'align-items:center;margin-top:6px;gap:10px' }, h('span', { style: 'min-width:130px' }, 'Filigran boyutu'), boyut, boyutDeger),
      h('div', { class: 'alt', style: 'margin-top:6px' }, 'Değişiklik üst çubuktaki logoda bir sonraki sayfa değişiminde görünür.'));
  }
  ciz();
  return kap;
}
