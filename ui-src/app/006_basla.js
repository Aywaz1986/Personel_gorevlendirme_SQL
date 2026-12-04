// Açılış akışı: bağlantı → sürüm kapısı → kimlik → rol görünümü.
async function baslaSonrasi() {
  const s = await Kopru.cagir('surumDurum'); S.surum = s;
  if (s.durum !== 'tamam') {                       // şema yok/eski ya da sürüm engeli: yalnızca Sistem sayfası
    if (s.engelle) Kopru.cagir('oturumBildir', { durum: 'surum_red', ayrinti: String(s.mesaj || '').slice(0, 300) }).catch(() => {});
    baglantiPenceresi();
    goster(h('div', { class: 'kabuk' }, h('div', { class: 'ust' }, h('strong', null, 'Personel Görevlendirme')), h('div', { class: 'icerik' }, await sistemIcerik())));
    return;
  }
  const k = await Kopru.cagir('ben', { tercih: tercihOku() }); S.kimlik = k;
  if (!k.kayitli) { Kopru.cagir('oturumBildir', { durum: 'yetkisiz', ayrinti: 'Windows hesabı uygulamada tanımlı değil ya da rolü yok; veri gösterilmedi.' }).catch(() => {}); yetkisizSayfa(k); return; }
  Kopru.cagir('oturumBildir', { durum: 'ac', ayrinti: 'Windows kimlik doğrulaması başarılı. Roller: ' + ((k.gorunumler || []).join(', ') || '-') + '.' }).catch(() => {});
  S.gorunum = k.varsayilan; S.sayfa = null;
  try { const ay = await Kopru.cagir('arayuzAyar'); S.pencere = ay.pencere || null; S.kurumLogo = ay.logo || null; logoUygula(); } catch (e) { /* ayar okunamazsa varsayılan konum/logo */ }
  await kabukCiz();
}
// Sessiz bağlantı: önce exe klasöründeki ortak dosya (ya da kullanıcıya özel kayıt); form yalnızca yönetici bağlantısıyla açılır.
async function otoBaglan() {
  try {
    const r = await Kopru.cagir('baglantiDene');
    if (!r.kayit) { bilgiEkrani('yok'); return; }
    S.baglanti = { sunucu: r.sunucu, veritabani: r.veritabani, kaynak: r.kaynak };
    await baslaSonrasi();
  } catch (e) { bilgiEkrani('baglanamadi', e.message); }
}
(async () => {
  try { gorunumUygula(); } catch (e) { /* görünüm tercihi okunamazsa varsayılan */ }
  try { logoUygula(); } catch (e) { /* logo okunamazsa yok say */ }
  await otoBaglan();
})();
