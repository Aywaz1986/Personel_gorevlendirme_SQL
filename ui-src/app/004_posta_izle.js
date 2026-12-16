// Gönderim takibi (Dilim 51): kişinin kendi gönderdiği postaların durumu. Köşede küçük rozet (herkes, her rol), tıklanınca durum penceresi.
// Outlook sınıflandırma / güvenlik sınıfı onayı bekleyen posta olursa üstte uyarı bandı çıkar, Outlook penceresi bir kez öne getirilir.
const POSTA_DURUM = { BEKLIYOR: ['Sırada', 'uyari'], GONDERILIYOR: ['Gönderiliyor', 'uyari'], GONDERILDI: ['Gönderildi', 'iyi'], HATA: ['Gönderilemedi', 'kotu'] };
const POSTA_BEKLE_SN = 10;   // bu kadar sn "Gönderiliyor"da kalırsa onay bekliyor sayılır

function postaIzleBaslat() {
  if (S.postaIzleme) return;
  S.postaIzleme = true;
  let liste = [], onceki = null, gizliHata = new Set(), onegetirilen = new Set(), panel = null;
  const rozetEl = h('button', { type: 'button', id: 'posta-rozet', hidden: true, style: 'position:fixed;right:16px;bottom:16px;z-index:9000;padding:8px 14px;border-radius:999px;font-weight:600;cursor:pointer', onclick: () => panelAc() });
  const bandEl = h('div', { id: 'posta-bant', class: 'mesaj uyari', role: 'alert', hidden: true, style: 'position:fixed;left:50%;top:12px;transform:translateX(-50%);z-index:99998;max-width:760px;box-shadow:0 4px 18px rgba(0,0,0,.25)' });
  document.body.append(rozetEl, bandEl);

  const bekleyen = () => liste.filter((x) => x.durum === 'BEKLIYOR' || x.durum === 'GONDERILIYOR');
  const onayBekleyen = () => liste.filter((x) => x.durum === 'GONDERILIYOR' && Number(x.bekleSn || 0) >= POSTA_BEKLE_SN);
  const hatali = () => liste.filter((x) => x.durum === 'HATA' && !gizliHata.has(x.id));

  async function outlookOneGetir() { try { return await Kopru.cagir('epostaOutlookOneGetir'); } catch (e) { return null; } }

  function ciz() {
    const b = bekleyen(), hh = hatali(), ob = onayBekleyen();
    rozetEl.hidden = !!S.onayAcik || !(b.length || hh.length);   // Özet onay kutusu açıkken gönderim durumu kutunun içinde gösterilir
    const parca = [];
    if (b.length) parca.push('Gönderiliyor: ' + b.length);
    if (hh.length) parca.push('Gönderilemedi: ' + hh.length);
    rozetEl.textContent = '✉ ' + parca.join(' · ');
    rozetEl.className = hh.length ? 'rozet kotu' : 'rozet uyari';
    rozetEl.setAttribute('aria-label', 'Posta gönderim durumu: ' + parca.join(', '));
    bandEl.hidden = !!S.onayAcik || !ob.length;
    if (ob.length) {
      bandEl.replaceChildren(h('strong', null, '✉ Outlook onayı bekleniyor. '),
        "Postanız gönderilmek üzere ama Outlook'ta açık bir SINIFLANDIRMA / GÜVENLİK SINIFI penceresi onayınızı bekliyor olabilir. Pencereyi bulup seçimi yapın ve onaylayın. ",
        h('button', { type: 'button', id: 'posta-onegetir', onclick: async () => { const r = await outlookOneGetir(); toast(r && r.bulundu ? "Outlook öne getirildi" : "Outlook penceresi bulunamadı", r && r.bulundu ? 'iyi' : 'uyari'); } }, "Outlook'u öne getir"));
    }
    if (panel && !panel.govde.isConnected) panel = null;
    if (panel) panelDoldur();
  }

  async function yukle() {
    if (document.hidden || !S.kimlik || !S.kimlik.kayitli) return;
    try { liste = await Kopru.cagir('epostaBenim'); } catch (e) { return; }
    if (!Array.isArray(liste)) liste = [];
    // yeni gönderilenleri bildir (ilk yüklemede bildirim yok)
    if (onceki) for (const x of liste) if (x.durum === 'GONDERILDI' && onceki.get(x.id) && onceki.get(x.id) !== 'GONDERILDI') toast('✉ Posta gönderildi: ' + (x.alici || x.adres), 'iyi');
    if (onceki) for (const x of liste) if (x.durum === 'HATA' && onceki.get(x.id) && onceki.get(x.id) !== 'HATA') toast('✉ Posta gönderilemedi: ' + (x.alici || x.adres), 'kotu');
    onceki = new Map(liste.map((x) => [x.id, x.durum]));
    // onay bekleyen postada Outlook penceresini bir kez öne getir
    for (const x of onayBekleyen()) if (!onegetirilen.has(x.id)) { onegetirilen.add(x.id); outlookOneGetir(); }
    ciz();
  }

  function panelDoldur() {
    const g = panel.govde;
    const hasHata = liste.some((x) => x.durum === 'HATA');
    const satirlar = liste.map((x) => {
      const d = POSTA_DURUM[x.durum] || [x.durum, ''];
      const not = x.durum === 'HATA' ? (x.hata || '') : (x.durum === 'GONDERILIYOR' && Number(x.bekleSn || 0) >= POSTA_BEKLE_SN ? 'Outlook onayı bekleniyor (' + x.bekleSn + ' sn)' : (x.durum === 'GONDERILDI' && x.gonderim ? x.gonderim : ''));
      const tek = x.durum === 'HATA' ? h('button', { type: 'button', class: 'kucuk', 'aria-label': 'Bu postayı tekrar dene', onclick: async () => { try { await Kopru.cagir('epostaTekrar', { id: x.id }); toast('Sıraya alındı', 'iyi'); await yukle(); } catch (e) { hata(e); } } }, 'Tekrar dene') : '';
      return h('tr', null, h('td', null, x.olusturma || '-'), h('td', null, x.alici || '-', h('div', { style: 'font-size:calc(12px * var(--yk,1));color:var(--soluk)' }, x.adres || '')), h('td', null, x.konu),
        h('td', null, rozet(d[0], d[1])), h('td', { style: 'font-size:calc(12px * var(--yk,1))' }, not), h('td', null, tek));
    });
    g.replaceChildren(...[
      onayBekleyen().length ? mesajKutu('uyari', "Outlook'ta sınıflandırma / güvenlik sınıfı penceresi onay bekliyor olabilir. Pencereyi onaylayınca posta gider.") : null,
      h('div', { class: 'satir', style: 'gap:8px;margin-bottom:8px;flex-wrap:wrap' }, ...[
        h('button', { type: 'button', id: 'posta-yenile', onclick: yukle }, 'Yenile'),
        h('button', { type: 'button', id: 'posta-panel-onegetir', onclick: async () => { const r = await outlookOneGetir(); toast(r && r.bulundu ? 'Outlook öne getirildi' : 'Outlook penceresi bulunamadı', r && r.bulundu ? 'iyi' : 'uyari'); } }, "Outlook'u öne getir"),
        hasHata ? h('button', { type: 'button', id: 'posta-hepsini-dene', onclick: async () => { try { await Kopru.cagir('epostaTekrar', {}); toast('Hatalılar sıraya alındı', 'iyi'); await yukle(); } catch (e) { hata(e); } } }, 'Hatalıları tekrar dene') : null,
        hasHata ? h('button', { type: 'button', id: 'posta-gizle', onclick: () => { liste.filter((x) => x.durum === 'HATA').forEach((x) => gizliHata.add(x.id)); ciz(); } }, 'Hata uyarısını gizle') : null].filter(Boolean)),
      liste.length ? h('div', { class: 'kaydir' }, h('table', { style: 'min-width:720px' }, h('thead', null, h('tr', null, ['Zaman', 'Alıcı', 'Konu', 'Durum', 'Not', ''].map((x) => h('th', null, x)))), h('tbody', null, satirlar)))
        : h('p', { class: 'alt' }, 'Son 48 saatte sizin gönderdiğiniz posta yok.'),
      h('p', { class: 'alt' }, "Postalar sizin Outlook'unuzdan gider: Outlook açık ve uygulama ile aynı yetki düzeyinde (ikisi de normal) olmalı.")].filter(Boolean));
  }
  function panelAc() {
    if (panel && panel.govde.isConnected) return;
    const govde = h('div', { id: 'posta-panel' });
    const kapat = pencereAc('Posta gönderim durumu', govde);
    panel = { govde };
    panelDoldur();
    yukle();
  }
  yukle();
  // Dilim 92: sunucuya her 5 sn'de tam liste sorulmaz; yalnız gönderim sürerken (süre/durum izlenir) ya da nabızdaki posta işaretçisi değişince.
  let sonPosta;
  setInterval(() => { if (bekleyen().length || S.nabizPosta !== sonPosta) { sonPosta = S.nabizPosta; yukle(); } }, 5000);
}
