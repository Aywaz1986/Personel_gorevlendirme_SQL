// Ayarlar › E-posta (Dilim 48): bildirimlerden otomatik e-posta (işlemi yapan kişinin Outlook'u). Adres Özlük'ten gelir (e_mail_int, yoksa e_mail).
async function epostaSayfa() {
  const ozetKutu = h('div', { class: 'sayilar' });
  const uyari = h('div');
  const turGovde = h('tbody');
  const listeGovde = h('tbody');
  const durumSec = h('select', { 'aria-label': 'Durum süzgeci' }, [['', 'Tümü'], ['BEKLIYOR', 'Bekleyen'], ['HATA', 'Hatalı'], ['ATLANDI', 'Atlanan (adres yok)'], ['GONDERILDI', 'Gönderilen']].map(([v, a]) => h('option', { value: v }, a)));
  const genel = h('input', { type: 'checkbox', id: 'eposta-genel', 'aria-label': 'Otomatik e-posta açık' });
  const DURUM = { BEKLIYOR: ['Bekliyor', 'uyari'], GONDERILIYOR: ['Gönderiliyor', 'uyari'], GONDERILDI: ['Gönderildi', 'iyi'], HATA: ['Hata', 'kotu'], ATLANDI: ['Atlandı', 'uyari'] };
  const sayiKutu = (d, a) => h('div', { class: 'sayi' }, h('b', null, d ?? '-'), h('span', null, a));
  async function ozet() {
    const o = await Kopru.cagir('epostaOzet');
    genel.checked = !!o.genelAcik;
    ozetKutu.replaceChildren(sayiKutu(o.benimBekleyen, 'Bu bilgisayarın bekleyeni'), sayiKutu(o.toplamBekleyen, 'Toplam bekleyen'), sayiKutu(o.toplamHata, 'Hatalı'),
      sayiKutu(o.toplamAtlanan, 'Atlanan (adres yok)'), sayiKutu(o.toplamGonderilen, 'Gönderilen'));
    uyari.replaceChildren(...[
      o.yonetici ? mesajKutu('kotu', "Uygulama YÖNETİCİ yetkisiyle çalışıyor: Outlook normal yetkideyse posta gönderilemez (0x80080005). Uygulamayı ve Outlook'u normal yetkiyle açın.") : null,
      o.adresimVar ? null : mesajKutu('uyari', "Sizin için Özlük'te e-posta adresi tanımlı değil; kadro eşitlendikten sonra adresiniz gelir. Postalar Outlook'unuzun varsayılan hesabından gider.")].filter(Boolean));
  }
  async function turler() {
    const l = await Kopru.cagir('epostaTurListe');
    turGovde.replaceChildren(...l.map((t) => {
      const cb = h('input', { type: 'checkbox', 'aria-label': t.ad + ' için e-posta' }); cb.checked = !!t.acik;
      cb.onchange = async () => { try { await Kopru.cagir('epostaTurKaydet', { tur: t.tur, acik: cb.checked }); toast(t.ad + ': e-posta ' + (cb.checked ? 'açıldı' : 'kapatıldı'), 'iyi'); } catch (e) { cb.checked = !cb.checked; hata(e); } };
      return h('tr', null, h('td', null, cb), h('td', null, t.ad), h('td', { class: 'yt-alt' }, t.tur));
    }));
  }
  async function liste() {
    const l = await Kopru.cagir('epostaListe', { durum: durumSec.value });
    listeGovde.replaceChildren(...(l.length ? l.map((x) => { const d = DURUM[x.durum] || [x.durum, 'uyari'];
      return h('tr', null, h('td', null, x.olusturma || '-'), h('td', null, x.alici), h('td', null, x.adres || '—'), h('td', null, x.konu), h('td', null, rozet(d[0], d[1])), h('td', { style: 'font-size:12px;color:var(--soluk)' }, x.hata || (x.gonderim ? 'Gönderim: ' + x.gonderim : ''))); })
      : [h('tr', null, h('td', { colspan: '6', style: 'text-align:center;padding:18px;color:var(--soluk)' }, 'Kayıt yok.'))]));
  }
  async function tumu() { try { await Promise.all([ozet(), turler(), liste()]); } catch (e) { hata(e); } }
  genel.onchange = async () => { try { await Kopru.cagir('epostaGenelKaydet', { acik: genel.checked }); toast('Otomatik e-posta ' + (genel.checked ? 'açıldı' : 'kapatıldı'), 'iyi'); await ozet(); } catch (e) { genel.checked = !genel.checked; hata(e); } };
  durumSec.onchange = () => liste().catch(hata);
  const gonder = h('button', { type: 'button', class: 'ana', id: 'eposta-gonder', onclick: async () => {
    gonder.disabled = true;
    try {
      const r = await Kopru.cagir('epostaGonder');
      toast(r.gonderilen + ' posta gönderildi' + (r.hatali ? ', ' + r.hatali + ' hata' : '') + (r.sonHata ? ' — ' + r.sonHata : ''), r.hatali ? 'uyari' : 'iyi');
      await tumu();
    } catch (e) { hata(e); } finally { gonder.disabled = false; }
  } }, 'Bekleyenleri şimdi gönder');
  const ustlen = h('button', { type: 'button', id: 'eposta-ustlen', onclick: async () => {
    if (!confirm("Hatalı, adresi sonradan gelen ve 1 saatten uzun süredir başka bilgisayarda bekleyen postalar bu bilgisayara alınıp gönderilsin mi?")) return;
    try { const r = await Kopru.cagir('epostaUstlen'); toast(r.adet + " posta bu bilgisayara alındı; birkaç saniye içinde gönderilir.", 'iyi'); await tumu(); } catch (e) { hata(e); }
  } }, 'Takılanları bu bilgisayara al');
  await tumu();
  return h('div', { class: 'icerik', style: 'padding:0' },
    h('div', null, h('h1', null, 'E-posta bildirimleri'), h('p', { class: 'alt' }, "Uygulama içi bildirimler ilgili kişiye e-posta olarak da gider. Posta, işlemi yapan kişinin bilgisayarında, kendi Outlook'u (varsayılan hesabı) ile gönderilir; alıcı adresi Özlük'ten gelir. Kişi kendi işlemi için kendine posta almaz.")),
    uyari,
    h('section', { class: 'kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center' },
      h('label', { class: 'satir', style: 'align-items:center;gap:8px;cursor:pointer' }, genel, h('strong', null, 'Otomatik e-posta açık')), h('div', { class: 'satir' }, ustlen, gonder)), ozetKutu),
    h('section', { class: 'kart' }, h('strong', null, 'Hangi olaylarda posta gitsin?'), h('p', { class: 'alt' }, 'İşaretli olaylar posta üretir. Başlangıçta hepsi açıktır.'),
      h('div', { class: 'kaydir' }, h('table', { style: 'min-width:480px' }, h('thead', null, h('tr', null, ['Açık', 'Olay', 'Kod'].map((x) => h('th', null, x)))), turGovde))),
    h('section', { class: 'kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center;margin-bottom:10px' }, h('strong', null, 'Son postalar'), durumSec),
      h('div', { class: 'kaydir' }, h('table', { style: 'min-width:760px' }, h('thead', null, h('tr', null, ['Zaman', 'Alıcı', 'Adres', 'Konu', 'Durum', 'Not'].map((x) => h('th', null, x)))), listeGovde))));
}
