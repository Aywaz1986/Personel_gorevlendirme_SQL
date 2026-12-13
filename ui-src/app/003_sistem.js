// Sistem sayfası (sürüm kapısı, şema kurulumu, sunucu denetimi).
async function sistemIcerik() {
  const kart = h('section', { class: 'kart' }, h('h2', null, 'Durum'));
  const liste = h('dl'); const msj = h('div'); const islem = h('div', { hidden: true });
  const denetim = h('section', { class: 'kart', hidden: true }, h('h2', null, 'Sunucu denetimi'));
  const govde = h('tbody');
  denetim.append(h('div', { class: 'kaydir' }, h('table', null, h('thead', null, h('tr', null, h('th', null, 'Denetim'), h('th', null, 'Durum'), h('th', null, 'Ayrıntı'))), govde)));
  const kur = h('button', { class: 'ana', hidden: true, onclick: async () => {
    kur.disabled = true;
    try {
      const r = await Kopru.cagir('semaUygula', {});
      islem.className = 'mesaj iyi'; islem.textContent = r.uygulananlar.length ? 'Uygulandı: ' + r.uygulananlar.join(', ') : 'Uygulanacak betik yok.'; islem.hidden = false;
    } catch (e) { islem.className = 'mesaj kotu'; islem.textContent = e.message; islem.hidden = false; }
    kur.disabled = false; await yenile();
  } }, 'Şemayı kur / yükselt');
  async function yenile() {
    liste.replaceChildren();
    const ekle = (a, d) => liste.append(h('dt', null, a), h('dd', null, d));
    try {
      const s = await Kopru.cagir('surumDurum'); S.surum = s;
      ekle('Uygulama sürümü', s.uygulama);
      ekle('Şema sürümü', (s.sema ?? 'kurulu değil') + ' (bu exe: ' + s.hedefSema + ')');
      ekle('Asgari uygulama sürümü', s.asgari ?? '-');
      ekle('Ortam', s.ortam ? rozet(s.ortam, s.ortam === 'CANLI' ? 'kotu' : 'iyi') : '-');
      ekle('Hesap', s.hesap || '-');
      try { const ty = await Kopru.cagir('baglantiTani'); ekle('Çalışma yeri', ty.calismaYeri || '-'); } catch (e) { /* çalışma yeri okunamazsa satır gösterilmez */ }
      msj.replaceChildren(mesajKutu(s.durum === 'tamam' ? 'iyi' : (s.engelle ? 'kotu' : 'uyari'), s.mesaj));
      const d = await Kopru.cagir('semaDurum').catch(() => null);
      kur.hidden = !(d && d.bekleyen.length > 0 && d.sahipUygun);
      if (d && !d.sahipUygun) msj.replaceChildren(mesajKutu('kotu', "'gorev' şemasının sahibi beklenen değil (" + d.semaSahibi + '). Kurulum durduruldu.'));
    } catch (e) { msj.replaceChildren(mesajKutu('kotu', e.message)); }
  }
  const dnt = h('button', { onclick: async () => {
    govde.replaceChildren();
    try {
      const r = await Kopru.cagir('sunucuDenetimi');
      for (const x of r.sonuc) govde.append(h('tr', null, h('td', null, x.ad), h('td', null, rozet(x.durum, { tamam: 'iyi', hata: 'kotu' }[x.durum] || 'uyari')), h('td', null, x.ayrinti)));
      denetim.hidden = false;
    } catch (e) { hata(e); }
  } }, 'Sunucu denetimi');
  kart.append(liste, msj, h('div', { class: 'satir', style: 'margin-top:12px' }, kur, dnt,
    h('button', { onclick: yenile }, 'Yenile'),
    h('button', { onclick: async () => { await Kopru.cagir('baglantiKapat'); S.kimlik = null; baglantiFormu(); } }, 'Bağlantı ayarları')), islem);
  await yenile();
  return h('div', { class: 'icerik', style: 'padding:0' }, h('h1', null, 'Sistem'), kart, await ayarKart(yenile), bekletmeKart(yenile), await canliKart(yenile), denetim);
}

/* Sistem ayarları (Dilim 79): asgari uygulama sürümü ve atama ufku. Yalnız Yönetici; kaydetmeden önce onay kutusu. */
async function ayarKart(sonra) {
  const kart = h('section', { class: 'kart', id: 'sistem-ayar-kart' }, h('h2', null, 'Sistem ayarları'));
  let liste = [];
  try { liste = await Kopru.cagir('sistemAyarListe'); } catch (e) { kart.append(mesajKutu('kotu', e.message)); return kart; }
  const AD = { MIN_UYGULAMA_SURUMU: ['Asgari uygulama sürümü', 'Bu sürümden eski exe bağlanamaz. Yeni sürümü herkese dağıttıktan sonra yükseltin; çalışan sürümünüzden büyük girilemez.', '0.1.80'], GUNCELLEME_YOLU: ['Güncelleme yolu', 'Asgari sürüm yükselince eski exe kullanan kişiye "Yeni sürümü şuradan alın" diye gösterilir (paylaşım yolu ya da adres; boş bırakılabilir).', '\\\\sunucu\\paylasim\\Gorevlendirme'], ATAMA_UFKU_GUN: ['Atama ufku (gün)', 'Bugünden itibaren en fazla kaç gün ileriye atama yapılabilir (1–365).', '14'] };
  const girdi = {};
  const satirlar = Object.keys(AD).map((k) => {
    const r = liste.find((x) => x.anahtar === k) || { deger: '', guncelleme: '' };
    const i = h('input', { type: 'text', id: 'ayar-' + k, value: r.deger || '', placeholder: AD[k][2], style: 'max-width:160px', 'aria-label': AD[k][0] });
    girdi[k] = { i, ilk: r.deger || '' };
    const kay = h('button', { type: 'button', class: 'ana', id: 'ayar-kaydet-' + k, onclick: async () => {
      const yeni = i.value.trim(); if (yeni === girdi[k].ilk) { toast('Değişiklik yok', 'uyari'); return; }
      try { await Kopru.cagir('sistemAyarKaydet', { anahtar: k, deger: yeni, __ozet: [[AD[k][0], (girdi[k].ilk || '(yok)') + ' → ' + yeni]] }); toast('Kaydedildi', 'iyi'); await sonra(); }
      catch (e) { if (!e.iptal) hata(e); }
    } }, 'Kaydet');
    return h('div', { style: 'margin:0 0 12px' }, h('label', { style: 'font-weight:600' }, AD[k][0]), h('div', { class: 'alt', style: 'margin:2px 0 6px' }, AD[k][1] + (r.guncelleme ? ' Son değişiklik: ' + String(r.guncelleme).replace('T', ' ') : '')), h('div', { class: 'satir' }, i, kay));
  });
  kart.append(...satirlar);
  return kart;
}

/* Veri bekletme (Dilim 80): eski e-posta kuyruğu satırlarını say / sil. İşlem günlüğü değişmez tasarımdır, silinmez. Yalnız Yönetici. */
function bekletmeKart(sonra) {
  const kart = h('section', { class: 'kart', id: 'sistem-bekletme-kart' }, h('h2', null, 'Veri bekletme'));
  const ay = h('input', { type: 'text', id: 'bek-ay', value: '18', style: 'max-width:80px', 'aria-label': 'Bekletme süresi (ay)', inputmode: 'numeric' });
  const sonuc = h('div', { class: 'alt', id: 'bek-sonuc', style: 'margin:8px 0' }, 'Önce "Say" ile kaç kaydın silineceğini görün.');
  const sil = h('button', { type: 'button', class: 'kotu-btn', id: 'bek-sil', disabled: true }, 'Sil');
  const al = () => parseInt(ay.value, 10) || 0;
  const say = h('button', { type: 'button', id: 'bek-say', onclick: async () => {
    try {
      const r = await Kopru.cagir('eskiKayitTemizle', { ay: al(), sadeceSay: true });
      sonuc.textContent = r.sinirTarih + ' tarihinden eski, gönderilmiş/atlanmış e-posta kaydı: ' + r.epostaSilinecek + ' (kuyrukta toplam ' + r.epostaToplam + '). İşlem günlüğü ' + r.gunlukToplam + ' satır, değişmez.';
      sil.disabled = !(r.epostaSilinecek > 0); sil.textContent = r.epostaSilinecek > 0 ? r.epostaSilinecek + ' kaydı sil' : 'Silinecek kayıt yok';
    } catch (e) { hata(e); }
  } }, 'Say');
  sil.onclick = async () => {
    try { const r = await Kopru.cagir('eskiKayitTemizle', { ay: al(), sadeceSay: false, __ozet: [['Süre', al() + ' aydan eski e-posta kuyruğu kayıtları']] }); toast(r.epostaSilinen + ' kayıt silindi', 'iyi'); await sonra(); }
    catch (e) { if (!e.iptal) hata(e); }
  };
  kart.append(h('div', { class: 'alt' }, 'Gönderilmiş ya da atlanmış eski e-posta kuyruğu satırlarını temizler. İşlem günlüğü (denetim kaydı) hiçbir zaman silinmez.'),
    h('div', { class: 'satir', style: 'align-items:center;margin-top:8px' }, h('label', null, 'Şu aydan eskiler (6–120):'), ay, say, sil), sonuc);
  return kart;
}

/* Canlıya geçiş kontrolü (Dilim 10): zorunlu maddeler tamamsa tek yönlü TEST → CANLI. */
async function canliKart(sonra) {
  const kart = h('section', { class: 'kart' }, h('h2', null, 'Canlıya geçiş'));
  // Ortam zaten CANLI ise geçiş kontrol listesi anlamsızdır (tek yönlü geçiş yapıldı): tek satır göster.
  try {
    const ilk = await Kopru.cagir('canliKontrol');
    const ort = ilk.find((k) => k.sira === 1);
    if (ort && !ort.tamam && /CANLI/.test(String(ort.ayrinti))) {
      kart.append(mesajKutu('iyi', 'Sistem CANLI ortamda. Canlıya geçiş tamamlandı; sıfırlama ve eski veri aktarımı kapalıdır.'));
      return kart;
    }
  } catch (e) { /* kontrol okunamazsa normal kart akışı hatayı gösterir */ }
  const govde = h('tbody'); const msj = h('div');
  const onay = h('input', { class: 'metin', placeholder: 'onay için CANLI yazın', style: 'max-width:200px' });
  const minS = h('input', { class: 'metin', placeholder: 'asgari sürüm (örn. 1.0.0)', style: 'max-width:200px' });
  const gec = h('button', { class: 'ana', disabled: true, onclick: async () => {
    try {
      await Kopru.cagir('canliyaGec', { onay: onay.value.trim(), minSurum: minS.value.trim() });
      toast('Sistem CANLI ortama alındı.'); await sonra();
      msj.replaceChildren(mesajKutu('iyi', 'Canlıya geçildi. Sıfırlama ve eski veri geri alma artık kapalıdır.'));
    } catch (e) { hata(e); }
  } }, 'Canlıya geç');
  let kontrol = [];
  async function yukle() {
    govde.replaceChildren();
    try {
      kontrol = await Kopru.cagir('canliKontrol');
      for (const k of kontrol) govde.append(h('tr', null, h('td', null, k.kontrol), h('td', null, rozet(k.tamam ? 'Tamam' : (k.zorunlu ? 'Eksik' : 'Uyarı'), k.tamam ? 'iyi' : (k.zorunlu ? 'kotu' : 'uyari'))), h('td', null, k.ayrinti)));
      const eksik = kontrol.some((k) => k.zorunlu && !k.tamam);
      gec.disabled = eksik;
      msj.replaceChildren(mesajKutu(eksik ? 'uyari' : 'iyi', eksik ? 'Zorunlu maddeler tamamlanmadan canlıya geçilemez.' : 'Zorunlu maddeler tamam. Geçiş tek yönlüdür; geri dönüş yalnız veritabanı yöneticisinin betiğiyle yapılır.'));
    } catch (e) { msj.replaceChildren(mesajKutu('kotu', e.message)); }
  }
  kart.append(h('p', { class: 'alt', style: 'margin:0 0 8px' }, 'Pilot bittiğinde sistemi CANLI ortama alır. Geçişten sonra sıfırlama ve kaldırma betikleri çalışmaz.'),
    h('div', { class: 'kaydir' }, h('table', null, h('thead', null, h('tr', null, h('th', null, 'Kontrol'), h('th', null, 'Durum'), h('th', null, 'Ayrıntı'))), govde)), msj,
    h('div', { class: 'satir', style: 'margin-top:10px;align-items:center' }, minS, onay, gec, h('button', { onclick: yukle }, 'Kontrolü yenile')));
  await yukle();
  return kart;
}
