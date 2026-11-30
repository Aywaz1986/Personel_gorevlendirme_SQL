// Arayüz hareketleri (Dilim 43): düğme/sekme tıklamaları ve süzgeç seçimleri kuyruğa alınır, 10 sn'de bir tek köprü çağrısıyla (olayToplu) sunucuya gider.
// Yalnızca düğme/sekme/liste ADI kaydedilir; kutulara yazılan değerler, tablo hücreleri ve kişisel veriler ASLA toplanmaz. Denetim Merkezi'nin kendi tıklamaları kaydedilmez.
const OLAY_ARALIK_MS = 10000, OLAY_EN_FAZLA = 300;
const olayKuyruk = [];
let olayZamanlayici = null, olayGonderiliyor = false;

// Sayfa kimliği (S.sayfa; Ayarlar için "ayarlar:<sekme>") → uygulama alanı. C# DenetimService.SayfaAlani ile aynı tablo.
function denetimSayfaKodu() { return S.sayfa === 'ayarlar' ? 'ayarlar:' + (S.ayarSekme || 'gorunum') : (S.sayfa || ''); }
function denetimAlani(kod) {
  switch (kod) {
    case 'talep': return 'TALEP';
    case 'gorevim': case 'izin': return 'IZIN_RAPOR';
    case 'matris': return 'HAFTALIK';
    case 'analiz': case 'ayarlar:eskiveri': return 'ANALIZ';
    case 'havuz': case 'takvim': return 'HAVUZ_TAKVIM';
    case 'yetki': case 'ayarlar:kadro': return 'YETKI_KADRO';
    default: return 'SISTEM_OTURUM';
  }
}
function olayEtiket(el) {
  const t = (el.getAttribute('aria-label') || el.textContent || el.title || '').replace(/\s+/g, ' ').trim();
  return t.length > 60 ? t.slice(0, 59) + '…' : t;
}
function olayKuyrukla(tur, ad) {
  if (!ad || !S.kimlik || !S.kimlik.kayitli) return;
  if (olayKuyruk.length >= OLAY_EN_FAZLA) olayKuyruk.shift();
  olayKuyruk.push({ a: denetimAlani(denetimSayfaKodu()), t: tur, ad });
}
async function olayGonder() {
  if (olayGonderiliyor || !olayKuyruk.length) return;
  olayGonderiliyor = true;
  const paket = olayKuyruk.splice(0, olayKuyruk.length);
  try { await Kopru.cagir('olayToplu', { olaylar: paket }); } catch (e) { /* denetim izi en iyi çabadır; ekranı bozmaz */ }
  olayGonderiliyor = false;
}
function olayIzleBaslat() {
  if (S.olayIzleme) return;
  S.olayIzleme = true;
  document.addEventListener('click', (e) => {
    const el = e.target && e.target.closest ? e.target.closest('button, [role="tab"], [role="button"]') : null;
    if (!el || el.closest('.dn') || el.disabled) return;
    const tur = el.closest('.sekmeler, [role="tablist"]') ? 'Sekme' : 'Düğme', ad = olayEtiket(el);
    setTimeout(() => olayKuyrukla(tur, ad), 0);   // sayfa değişimi işlendikten sonra: sekme olayı HEDEF sayfanın alanına yazılır
  }, true);
  document.addEventListener('change', (e) => {
    const el = e.target;
    if (!el || !el.matches || !el.matches('select') || el.closest('.dn')) return;
    olayKuyrukla('Filtre', olayEtiket(el) || el.id || 'Seçim');
  }, true);
  olayZamanlayici = setInterval(olayGonder, OLAY_ARALIK_MS);
  document.addEventListener('visibilitychange', () => { if (document.hidden) olayGonder(); });
}
