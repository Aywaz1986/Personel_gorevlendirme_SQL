/* Kişi bazlı aylık takvim (Dilim 80): görev, izin ve rapor günleri; yalnız Yönetici. */
function personelTakvimAc(sicil, ad) {
  const AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
  const bugun = new Date();
  let yil = bugun.getFullYear(), ay = bugun.getMonth() + 1;
  const govde = h('div'), baslik = h('strong', { id: 'pt-baslik' });
  const perde = h('div', { class: 'perde', id: 'pt-perde' });
  let esc = null;
  const kapat = () => { document.removeEventListener('keydown', esc); perde.remove(); };
  esc = (e) => { if (e.key === 'Escape') kapat(); };
  const iso = (d) => yil + '-' + String(ay).padStart(2, '0') + '-' + String(d).padStart(2, '0');
  async function yukle() {
    baslik.textContent = AYLAR[ay - 1] + ' ' + yil;
    govde.replaceChildren(h('div', { class: 'alt' }, 'Yükleniyor…'));
    let satir = [];
    try { satir = await Kopru.cagir('personelTakvim', { sicil, yil, ay }); } catch (e) { govde.replaceChildren(h('div', { class: 'mesaj kotu' }, e.message)); return; }
    const gun = {}; satir.forEach((x) => { (gun[x.tarih] = gun[x.tarih] || []).push(x); });
    const ilk = new Date(yil, ay - 1, 1), gunSayisi = new Date(yil, ay, 0).getDate(), bosluk = (ilk.getDay() + 6) % 7;
    const hucre = [];
    for (let i = 0; i < bosluk; i++) hucre.push(h('div', { class: 'pt-bos' }));
    for (let d = 1; d <= gunSayisi; d++) {
      const k = gun[iso(d)] || [], hs = ((bosluk + d - 1) % 7) >= 5;
      const cakisma = k.filter((x) => x.tur === 'GOREV').length > 1 || (k.some((x) => x.tur === 'GOREV') && k.some((x) => x.tur !== 'GOREV'));
      hucre.push(h('div', { class: 'pt-gun' + (hs ? ' hs' : '') + (cakisma ? ' cakisma' : ''), 'data-tarih': iso(d) }, h('div', { class: 'pt-no' }, String(d)),
        ...k.map((x) => h('div', { class: 'pt-oge ' + x.tur.toLowerCase(), title: x.etiket + (x.zaman !== 'TAM' ? ' (' + x.zaman + ')' : '') }, (x.tur === 'IZIN' ? '🌴 ' : x.tur === 'RAPOR' ? '🩺 ' : '') + x.etiket))));
    }
    govde.replaceChildren(h('div', { class: 'pt-izgara' }, ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'].map((x) => h('div', { class: 'pt-baslik' }, x)), ...hucre),
      h('div', { class: 'alt', style: 'margin-top:8px' }, 'Kırmızı çerçeve: aynı gün birden fazla görev ya da görevle izin/rapor çakışması. Toplam ' + satir.length + ' kayıt.'));
  }
  const git = (n) => () => { ay += n; if (ay < 1) { ay = 12; yil--; } if (ay > 12) { ay = 1; yil++; } yukle(); };
  perde.append(h('div', { class: 'pencere', role: 'dialog', 'aria-modal': 'true', 'aria-label': ad + ' takvimi', style: 'max-width:900px;width:96%' },
    h('div', { class: 'pbas' }, h('h2', { style: 'margin:0' }, '📅 ' + ad + ' (#' + sicil + ')')),
    h('div', { class: 'satir', style: 'align-items:center;justify-content:center;margin:8px 0' }, h('button', { type: 'button', id: 'pt-onceki', onclick: git(-1) }, '‹'), baslik, h('button', { type: 'button', id: 'pt-sonraki', onclick: git(1) }, '›')),
    govde,
    h('div', { class: 'satir', style: 'justify-content:flex-end;margin-top:10px' }, h('button', { type: 'button', id: 'pt-kapat', onclick: kapat }, 'Kapat'))));
  document.addEventListener('keydown', esc);
  document.body.append(perde);
  yukle();
}
