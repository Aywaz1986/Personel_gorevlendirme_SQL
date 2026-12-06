// Ayarlar: Görünüm ve yazı (herkes), Kadro, Sistem (Yönetici). Kullanıcı rolleri ve yönetici tanımı "Kullanıcı Yetki" sayfasındadır; işlem günlüğü (Denetim Merkezi, Dilim 43) Ayarlar > İşlem Günlüğü sekmesindedir.
// Görünüm tercihleri bu bilgisayarda (tarayıcı deposu) tutulur; yetki ve veri ayarları sunucudadır.
async function ayarlarSayfa() {
  const yon = S.gorunum === 'YONETICI';
  const sekmeler = [['gorunum', 'Görünüm ve yazı', async () => ayarGorunum()]];
  if (yon) sekmeler.push(['kadro', 'Kadro', kadroSayfa], ['sistem', 'Sistem', sistemIcerik], ['eposta', 'E-posta', epostaSayfa], ['log', 'İşlem Günlüğü', denetimSayfa]);
  if (!sekmeler.some((x) => x[0] === S.ayarSekme)) S.ayarSekme = 'gorunum';
  const kap = h('div', { class: 'ayar-kok', style: 'display:flex;flex-direction:column;gap:14px;min-width:0' });
  const govde = h('div', { style: 'min-width:0' });
  async function ciz() {
    S.yenile = null;
    kap.replaceChildren(h('h1', { style: 'margin:0' }, 'Ayarlar'),
      h('div', { class: 'satir', style: 'align-items:center' }, sekmeler.map(([id, ad]) => h('button', { type: 'button', class: S.ayarSekme === id ? 'ana' : '', onclick: () => { S.ayarSekme = id; ciz(); } }, ad))), govde);
    govde.replaceChildren(h('div', { class: 'alt' }, 'Yükleniyor…'));
    const sek = sekmeler.find((x) => x[0] === S.ayarSekme);
    try { govde.replaceChildren(await sek[2]()); } catch (e) { govde.replaceChildren(mesajKutu('kotu', e.message)); }
  }
  await ciz();
  return kap;
}
