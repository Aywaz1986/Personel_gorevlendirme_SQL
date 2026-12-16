// Ayarlar › E-posta (Dilim 48/49): 15 olay için yönetilebilir taslak + olay bazında CC + kuyruk. Posta işlemi yapanın Outlook'uyla gider; adres Özlük'ten gelir.
const EPOSTA_YER = [['{alici_adi}', 'Alıcı adı'], ['{talep_no}', 'Talep no'], ['{proje_adi}', 'Proje (Ana › Alt)'], ['{faaliyet}', 'Faaliyet'], ['{konum}', 'Konum'], ['{tarih_araligi}', 'Tarih aralığı (+gün)'], ['{saat}', 'Saat'], ['{saha_personeli}', 'Saha personeli'], ['{sorumlu}', 'Proje sorumlusu'], ['{sorumlu_tel}', 'Sorumlu tel'], ['{vekalet_acan}', 'Vekâleten açan'], ['{ret_nedeni}', 'Ret gerekçesi'], ['{karar}', 'Karar'], ['{izin_sahibi}', 'İzin sahibi'], ['{izin_turu}', 'İzin türü'], ['{izin_tarih}', 'İzin tarihleri'], ['{izin_kapsami}', 'İzin kapsamı'], ['{izin_aciklama}', 'İzin açıklaması'], ['{isbasi}', 'İşbaşı tarihi'], ['{rapor_sahibi}', 'Rapor/raporlu personel'], ['{rapor_tarih}', 'Rapor tarihleri'], ['{rapor_dosya}', 'Rapor belgesi'], ['{rapor_aciklama}', 'Rapor açıklaması'], ['{uygulama_linki}', 'Uygulama bağlantısı'], ['{mesaj}', 'Sistem iletisi'], ['{revize_ozeti}', 'Revize özeti (istenen değişiklikler)'], ['{islem_yapan}', 'İşlemi yapan'], ['{proje}', 'Proje yolu (eski)'], ['{yerleske}', 'Konum (eski)'], ['{tarih}', 'Tarih (eski)']];
const EPOSTA_ORNEK = { alici_adi: 'Ayşe Yılmaz', talep_no: 'TLP-0042', proje: 'Ana Proje › Alt Proje › Faaliyet', yerleske: 'Örnek Yerleşke', tarih: '12.01.2027 – 14.01.2027', saat: '08:30 - 17:30', sorumlu: 'Mehmet Demir', sorumlu_tel: '0555 000 00 00', mesaj: 'Örnek sistem iletisi (olaya göre değişir).', revize_ozeti: '🔁 Revize Kodu: REV-0001\n✏️ İstenen değişiklikler:\n   • Neden: Saat değişti\n   • Saat: 09:00 - 17:00\n   • Gün planı: 12.01.2027 Tam gün (2 kişi)', islem_yapan: 'Murat Kaya', proje_adi: 'İhtar', faaliyet: 'Kabul', konum: 'Mersin', tarih_araligi: '30 Kasım - 4 Aralık (5 gün)', saha_personeli: 'Taha Bingöl', vekalet_acan: 'Murat Ünal', ret_nedeni: 'Örnek gerekçe', karar: 'Onaylandı', karar_buyuk: 'ONAYLANDI', izin_sahibi: 'Taha Bingöl', izin_turu: 'Yıllık İzin', izin_tarih: '30 Kasım - 4 Aralık (5 gün)', izin_kapsami: 'Tam Gün', izin_aciklama: 'Planlı izin', isbasi: '7 Aralık Pazartesi', rapor_sahibi: 'Taha Bingöl', rapor_tarih: '30 Kasım - 4 Aralık (5 gün)', rapor_dosya: 'rapor.pdf', rapor_aciklama: 'İstirahat raporu', uygulama_linki: 'https://ornek/uygulama' };
const EPOSTA_CC_TIP = [['YONETICILER', 'Merkez Yöneticiler'], ['TALEP_SORUMLUSU', 'Talebin proje sorumlusu'], ['TALEP_ACAN', 'Talebi açan']];
function epostaOnizle(m) { return String(m || '').replace(/\{(\w+)\}/g, (x, k) => (k in EPOSTA_ORNEK ? EPOSTA_ORNEK[k] : x)); }
async function epostaSayfa() {
  const ozetKutu = h('div', { class: 'sayilar' });
  const uyari = h('div');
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
  const olayGovde = h('tbody');
  const duzenKutu = h('div');
  let olaylar = [];
  let secili = null;
  let odak = null;   // tablodaki "Alıcıyı/CC'yi değiştir" düğmesi: detayda ilgili bölüme kaydırır
  async function olayYukle() { olaylar = await Kopru.cagir('epostaOlayListe'); olayCiz(); if (secili != null) duzenCiz(); }
  function aliciOzet(o) { const ek = (o.ekAlici || []).map((c) => (EPOSTA_CC_TIP.find((t) => t[0] === c.tip) || [0, c.ad || c.sicilNo])[1]); return (o.standartAlici === false ? 'Standart alıcı KAPALI' : o.alici) + (ek.length ? ' + ' + ek.join(', ') : ''); }
  function ccOzet(o) { return o.cc.length ? o.cc.map((c) => (EPOSTA_CC_TIP.find((t) => t[0] === c.tip) || [0, c.ad || c.sicilNo])[1]).join(', ') : '—'; }
  function olayCiz() {
    olayGovde.replaceChildren(...olaylar.map((o) => {
      const cb = h('input', { type: 'checkbox', 'aria-label': o.baslik + ' için e-posta' }); cb.checked = !!o.acik; cb.disabled = !!o.zorunlu;
      cb.onchange = async () => { try { await Kopru.cagir('epostaOlayAc', { olay: o.olay, acik: cb.checked }); o.acik = cb.checked; toast(o.baslik + ': e-posta ' + (cb.checked ? 'açıldı' : 'kapatıldı'), 'iyi'); } catch (e) { cb.checked = !cb.checked; hata(e); } };
      const dz = h('button', { type: 'button', 'aria-label': o.baslik + ' taslağını gör', onclick: () => { secili = o.olay; duzenCiz(); duzenKutu.scrollIntoView({ block: 'nearest' }); } }, 'Taslak / CC');
      return h('tr', { class: secili === o.olay ? 'secili' : '' }, h('td', null, String(o.olay)),
        h('td', null, h('strong', null, o.baslik), o.degistirilmis ? rozet('düzenlendi', 'uyari') : null, h('div', { class: 'yt-alt' }, o.turler)),
        h('td', null, aliciOzet(o), h('div', null, h('button', { type: 'button', class: 'kucuk', id: 'eposta-alici-degistir-' + o.olay, 'aria-label': o.baslik + ' alıcılarını değiştir', onclick: () => { secili = o.olay; odak = 'alici'; duzenCiz(); } }, 'Alıcıyı değiştir'))), h('td', null, ccOzet(o), h('div', null, h('button', { type: 'button', class: 'kucuk', id: 'eposta-cc-degistir-' + o.olay, 'aria-label': o.baslik + ' CC listesini değiştir', onclick: () => { secili = o.olay; odak = 'cc'; duzenCiz(); } }, 'CC’yi değiştir'))), h('td', null, o.zorunlu ? rozet('Zorunlu', 'kotu') : ''), h('td', null, cb), h('td', null, dz));
    }));
  }
  function duzenCiz() {
    const o = olaylar.find((x) => x.olay === secili); if (!o) { duzenKutu.replaceChildren(); return; }
    const konu = h('input', { type: 'text', id: 'eposta-konu', maxlength: '300', style: 'width:100%', 'aria-label': 'Konu' }); konu.value = o.konu;
    const govde = h('textarea', { id: 'eposta-govde', rows: '12', maxlength: '3500', style: 'width:100%;font-family:inherit', 'aria-label': 'Gövde' }); govde.value = o.govde;
    const onizle = h('pre', { id: 'eposta-onizle', style: 'white-space:pre-wrap;font-family:inherit;background:var(--yuzey2,#f4f4f4);padding:10px;border-radius:6px;margin:0' });
    const guncelle = () => { onizle.textContent = 'Konu: ' + epostaOnizle(konu.value) + '\n\n' + epostaOnizle(govde.value); };
    konu.oninput = guncelle; govde.oninput = guncelle; guncelle();
    let son = konu;
    konu.onfocus = () => { son = konu; }; govde.onfocus = () => { son = govde; };
    const yerBtn = EPOSTA_YER.map(([k, a]) => h('button', { type: 'button', class: 'kucuk', title: a, onclick: () => {
      const e = son, bas = e.selectionStart ?? e.value.length, bit = e.selectionEnd ?? bas;
      e.value = e.value.slice(0, bas) + k + e.value.slice(bit); e.focus(); e.selectionStart = e.selectionEnd = bas + k.length; guncelle();
    } }, k));
    const kaydet = h('button', { type: 'button', class: 'ana', id: 'eposta-taslak-kaydet', onclick: async () => {
      try { await Kopru.cagir('epostaOlayKaydet', { olay: o.olay, konu: konu.value, govde: govde.value }); toast('Taslak kaydedildi', 'iyi'); await olayYukle(); } catch (e) { hata(e); }
    } }, 'Taslağı kaydet');
    const sifirla = h('button', { type: 'button', id: 'eposta-taslak-sifirla', onclick: async () => {
      if (!confirm('Bu olayın taslağı varsayılan metne döndürülsün mü?')) return;
      try { await Kopru.cagir('epostaOlaySifirla', { olay: o.olay }); toast('Varsayılana döndürüldü', 'iyi'); await olayYukle(); } catch (e) { hata(e); }
    } }, 'Varsayılana döndür');
    const kopya = h('button', { type: 'button', onclick: async () => { try { await navigator.clipboard.writeText(onizle.textContent); toast('Önizleme kopyalandı', 'iyi'); } catch (e) { hata(e); } } }, 'Önizlemeyi kopyala');
    // Alıcı (Kime) ve CC düzenleyicileri aynı biçimde çalışır: tür kutuları + kişi arama
    function kisiDuzenleyici(ilk, ayar) {
      const tipler = new Set(ilk.filter((c) => c.tip !== 'KISI').map((c) => c.tip));
      let kisiler = ilk.filter((c) => c.tip === 'KISI').map((c) => ({ sicilNo: c.sicilNo, ad: c.ad || c.sicilNo }));
      const kisiKutu = h('div', { class: 'satir', style: 'flex-wrap:wrap;gap:6px' });
      const kisiCiz = () => kisiKutu.replaceChildren(...(kisiler.length ? kisiler.map((k) => h('span', { class: 'rozet' }, k.ad + ' ', h('button', { type: 'button', class: 'kucuk', 'aria-label': k.ad + ' ' + ayar.ad + ' listesinden çıkar', onclick: () => { kisiler = kisiler.filter((z) => z.sicilNo !== k.sicilNo); kisiCiz(); } }, '×'))) : [h('span', { class: 'yt-alt' }, 'Kişi eklenmedi')]));
      kisiCiz();
      const tipKutu = EPOSTA_CC_TIP.map(([k, a]) => { const c = h('input', { type: 'checkbox', 'aria-label': ayar.ad + ': ' + a }); c.checked = tipler.has(k); c.onchange = () => { c.checked ? tipler.add(k) : tipler.delete(k); }; return h('label', { class: 'satir', style: 'gap:6px;align-items:center' }, c, a); });
      const ara = h('input', { type: 'text', placeholder: ayar.yer, id: ayar.araId, 'aria-label': ayar.ad + ' kişi ara', style: 'min-width:260px' });
      const sonuc = h('div', { class: 'satir', style: 'flex-wrap:wrap;gap:6px' });
      let zm = null;
      ara.oninput = () => { clearTimeout(zm); zm = setTimeout(async () => {
        if (ara.value.trim().length < 2) { sonuc.replaceChildren(); return; }
        try { const l = await Kopru.cagir('personelAra', { q: ara.value.trim() });
          sonuc.replaceChildren(...l.map((p) => h('button', { type: 'button', class: 'kucuk', onclick: () => { if (!kisiler.some((z) => z.sicilNo === p.sicil)) kisiler.push({ sicilNo: p.sicil, ad: p.ad }); kisiCiz(); sonuc.replaceChildren(); ara.value = ''; } }, '+ ' + p.ad + (p.bolum ? ' (' + p.bolum + ')' : '')))); } catch (e) { hata(e); } }, 250); };
      return { liste: () => [...tipler].map((tip) => ({ tip })).concat(kisiler.map((k) => ({ tip: 'KISI', sicilNo: k.sicilNo }))),
        govde: h('div', null, h('div', { class: 'satir', style: 'flex-wrap:wrap;gap:14px' }, ...tipKutu), kisiKutu, h('div', { class: 'satir', style: 'gap:8px;margin-top:6px' }, ara), sonuc) };
    }
    const ccD = kisiDuzenleyici(o.cc, { ad: 'CC', araId: 'eposta-cc-ara', yer: 'CC’ye kişi ekle (en az 2 harf: müdür, ekip lideri…)' });
    const aliciD = kisiDuzenleyici(o.ekAlici || [], { ad: 'Alıcı', araId: 'eposta-alici-ara', yer: 'Alıcıya kişi ekle (en az 2 harf)' });
    const standart = h('input', { type: 'checkbox', id: 'eposta-alici-standart', 'aria-label': 'Standart alıcıya da gönder' });
    standart.checked = o.standartAlici !== false; standart.disabled = !!o.zorunlu;
    const ccKaydet = h('button', { type: 'button', class: 'ana', id: 'eposta-cc-kaydet', onclick: async () => {
      try { await Kopru.cagir('epostaCcKaydet', { olay: o.olay, liste: ccD.liste() }); toast('CC listesi kaydedildi', 'iyi'); await olayYukle(); } catch (e) { hata(e); }
    } }, 'CC listesini kaydet');
    const aliciKaydet = h('button', { type: 'button', class: 'ana', id: 'eposta-alici-kaydet', onclick: async () => {
      try { await Kopru.cagir('epostaAliciKaydet', { olay: o.olay, liste: aliciD.liste(), standart: standart.checked }); toast('Alıcı listesi kaydedildi', 'iyi'); await olayYukle(); } catch (e) { hata(e); }
    } }, 'Alıcıları kaydet');
    const aliciBolum = h('section', { id: 'eposta-alici-bolum', style: 'margin:8px 0' }, h('strong', null, 'Alıcılar (Kime)'),
      h('p', { class: 'alt' }, 'Standart alıcı: ' + o.alici + (o.zorunlu ? ' · Zorunlu bildirim: standart alıcı kapatılamaz.' : '') + ' Aşağıdan bu olaya ek alıcı ekleyebilir, istersen standart alıcıyı kapatabilirsiniz (kapatırsanız en az bir ek alıcı seçin). İşlemi yapan kişi kendi işleminin postasını almaz; adresi olmayan atlanır.'),
      h('label', { class: 'satir', style: 'gap:6px;align-items:center;margin-bottom:6px' }, standart, 'Standart alıcıya da gönder'),
      aliciD.govde, h('div', { style: 'margin-top:8px' }, aliciKaydet));
    const ccBolum = h('section', { id: 'eposta-cc-bolum', style: 'margin:8px 0' }, h('strong', null, 'Bilgi (CC) alıcıları'), h('p', { class: 'alt' }, 'Bu olayda posta giderken bilgiye eklenecekler. İşlemi yapan ve asıl alıcı CC’de tekrar yazılmaz; adresi olmayan atlanır.'),
      ccD.govde, h('div', { style: 'margin-top:8px' }, ccKaydet));
    duzenKutu.replaceChildren(h('section', { class: 'kart' },
      h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center' }, h('strong', null, '#' + o.olay + ' — ' + o.baslik), h('button', { type: 'button', onclick: () => { secili = null; duzenKutu.replaceChildren(); olayCiz(); } }, 'Kapat')),
      aliciBolum, ccBolum, h('hr'),
      h('label', null, 'Konu', konu), h('label', null, 'Gövde', govde),
      h('div', { class: 'satir', style: 'flex-wrap:wrap;gap:6px;margin:6px 0' }, h('span', { class: 'yt-alt' }, 'Yer tutucu ekle:'), ...yerBtn),
      h('div', { class: 'satir', style: 'gap:8px;margin:8px 0' }, kaydet, sifirla, kopya),
      h('strong', null, 'Önizleme (örnek değerlerle)'), onizle));
    olayCiz();
    if (odak) { const el = document.getElementById('eposta-' + odak + '-bolum'); odak = null; if (el && el.scrollIntoView) el.scrollIntoView({ block: 'center' }); } else duzenKutu.scrollIntoView({ block: 'nearest' });
  }
  async function liste() {
    const l = await Kopru.cagir('epostaListe', { durum: durumSec.value });
    listeGovde.replaceChildren(...(l.length ? l.map((x) => { const d = DURUM[x.durum] || [x.durum, 'uyari'];
      return h('tr', null, h('td', null, x.olusturma || '-'), h('td', null, x.alici), h('td', null, x.adres || '—'), h('td', { style: 'font-size:calc(12px * var(--yk,1))' }, x.cc || ''), h('td', null, x.konu), h('td', null, rozet(d[0], d[1])), h('td', { style: 'font-size:calc(12px * var(--yk,1));color:var(--soluk)' }, x.hata || (x.gonderim ? 'Gönderim: ' + x.gonderim : ''))); })
      : [h('tr', null, h('td', { colspan: '7', style: 'text-align:center;padding:18px;color:var(--soluk)' }, 'Kayıt yok.'))]));
  }
  async function tumu() { try { await Promise.all([ozet(), olayYukle(), liste()]); } catch (e) { hata(e); } }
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
  const taniKutu = h('div', { id: 'eposta-tani-sonuc', 'aria-live': 'polite' });
  const tani = h('button', { type: 'button', id: 'eposta-tani', title: 'Yetki düzeylerini denetler ve kendinize sınama postası gönderir', onclick: async () => {
    tani.disabled = true; taniKutu.replaceChildren(mesajKutu('bilgi', 'Outlook sınanıyor… Outlook sınıflandırma / güvenlik sınıfı penceresi açarsa onaylayın (en çok 45 sn beklenir).'));
    try {
      const r = await Kopru.cagir('epostaTani');
      const ev = (b) => (b === null || b === undefined ? 'okunamadı' : b ? 'YÖNETİCİ' : 'normal');
      taniKutu.replaceChildren(mesajKutu(r.gonderildi ? 'iyi' : 'kotu', r.yorum),
        h('p', { class: 'alt' }, 'Uygulama yetkisi: ' + ev(r.uygulamaYonetici) + ' · Outlook: ' + (r.outlookCalisiyor ? 'çalışıyor, yetkisi ' + ev(r.outlookYonetici) : 'çalışmıyor') + (r.hesap ? ' · Hesap: ' + r.hesap : '') + ' · Süre: ' + r.sureMs + ' ms'),
        r.yetkiDusurme ? h('p', { class: 'alt' }, 'Yetki düşürme günlüğü: ' + r.yetkiDusurme) : null);
    } catch (e) { hata(e); taniKutu.replaceChildren(); } finally { tani.disabled = false; }
  } }, 'Outlook sınaması');
  const ustlen = h('button', { type: 'button', id: 'eposta-ustlen', onclick: async () => {
    if (!confirm("Hatalı, adresi sonradan gelen ve 1 saatten uzun süredir başka bilgisayarda bekleyen postalar bu bilgisayara alınıp gönderilsin mi?")) return;
    try { const r = await Kopru.cagir('epostaUstlen'); toast(r.adet + " posta bu bilgisayara alındı; birkaç saniye içinde gönderilir.", 'iyi'); await tumu(); } catch (e) { hata(e); }
  } }, 'Takılanları bu bilgisayara al');
  const tumAc = h('button', { type: 'button', id: 'eposta-tumunu-ac', onclick: async () => { try { await Kopru.cagir('epostaOlayAc', { acik: true }); toast('Tüm olaylar açıldı', 'iyi'); await olayYukle(); } catch (e) { hata(e); } } }, 'Tümünü aç');
  const tumKapat = h('button', { type: 'button', id: 'eposta-tumunu-kapat', onclick: async () => { if (!confirm('Zorunlu olmayan tüm olaylar kapatılsın mı?')) return; try { await Kopru.cagir('epostaOlayAc', { acik: false }); toast('Zorunlu olmayan olaylar kapatıldı', 'uyari'); await olayYukle(); } catch (e) { hata(e); } } }, 'Tümünü kapat');
  // Uygulama kısayolu (Dilim 59): tüm postaların "Uygulama Bağlantısı" satırı buradan gelir.
  const kisayol = h('input', { type: 'text', id: 'eposta-kisayol', maxlength: 500, placeholder: 'Uygulama kısayolu / bağlantısı (örn. \\\\sunucu\\paylasim\\Gorevlendirme.exe veya https://…)', 'aria-label': 'Uygulama kısayolu', style: 'flex:1;min-width:320px' });
  // Önizleme: postada ne olacağı (baglanti boşsa tıklanır bağlantı ÇIKMAZ — gönderen yalnız işlem adını görür)
  const kisayolOnizleme = h('p', { class: 'alt', id: 'eposta-kisayol-onizleme', style: 'margin:6px 0 0' });
  const onizle = (r) => {
    if (r && r.baglanti) kisayolOnizleme.replaceChildren(h('span', null, '✔ Postada tıklanır bağlantı olarak gider: '), h('code', null, r.baglanti));
    else kisayolOnizleme.replaceChildren(h('b', { style: 'color:#b45309' }, '⚠ Bu adresle postada TIKLANIR BAĞLANTI ÇIKMAZ ('), h('span', null, r && r.deger ? 'adres tanınmadı; ağ yolu \\\\sunucu\\paylaşım\\Gorevlendirme.exe, sürücü yolu C:\\… veya https://… yazın' : 'ayar boş'), h('b', { style: 'color:#b45309' }, ').'));
  };
  const kisayolKaydet = h('button', { type: 'button', class: 'ana', id: 'eposta-kisayol-kaydet', onclick: async () => {
    try { const r = await Kopru.cagir('epostaKisayolKaydet', { deger: kisayol.value.trim() }); kisayol.value = r.deger || ''; onizle(r); toast('Uygulama kısayolu kaydedildi', 'iyi'); } catch (e) { hata(e); } } }, 'Kaydet');
  try { const r = await Kopru.cagir('epostaKisayol'); kisayol.value = r.deger || ''; onizle(r); } catch (e) { hata(e); }
  const kisayolKart = h('section', { class: 'kart' }, h('strong', null, 'Uygulama kısayolu'),
    h('p', { class: 'alt' }, 'Bağlantıyı buraya yapıştırın; tüm e-postalardaki "🔗 [işlem adı]" bağlantısı buradan alınır; alıcı açık adresi değil işlem adını (ör. "Talebi İncele ve Onayla") görür. Boş bırakılırsa işlem adı bağlantısız yazılır. Şablonlarda [işlem adı]({uygulama_linki}) biçimi kullanılır.'),
    h('div', { class: 'satir', style: 'gap:8px;align-items:center' }, kisayol, kisayolKaydet), kisayolOnizleme);
  await tumu();
  // Dilim 87: haftalık özet e-postası (eskiden Sistem sayfasındaydı) buradan, düğmeyle açılan pencerede yönetilir
  async function haftalikAc() {
    let kapat = null;
    const kur = async () => { try { const kart = await haftalikKart(async () => { if (kapat) kapat(); await kur(); }); if (kapat) kapat(); kapat = pencereAc('📅 Haftalık özet e-postası', kart); } catch (e) { hata(e); } };
    await kur();
  }
  let eksik = []; try { eksik = await Kopru.cagir('epostaEksikListe'); } catch (e) { /* rapor yoksa sayfa yine açılır */ }
  const eksikKart = eksik.length ? h('section', { class: 'kart', id: 'eposta-eksik-kart' }, h('strong', null, '⚠ E-posta adresi olmayan kişiler (' + eksik.length + ')'),
    h('p', { class: 'alt' }, 'Bu kişilere e-posta ve haftalık özet gitmez (adres Özlük kadrosunda boş). Adresleri Özlük\'te tamamlayıp kadroyu eşitleyin.'),
    h('div', { class: 'kaydir' }, h('table', null, h('thead', null, h('tr', null, ['Kişi', 'Bölüm', 'Neden listede'].map((x) => h('th', null, x)))),
      h('tbody', null, eksik.map((k) => h('tr', null, h('td', null, k.ad, ' (', k.sicil, ')'), h('td', null, k.bolum || '-'), h('td', null, k.neden || '-'))))))) : null;
  return h('div', { class: 'icerik', style: 'padding:0' },
    h('div', null, h('h1', null, 'E-posta bildirimleri'), h('p', { class: 'alt' }, "Uygulama içi bildirimler ilgili kişiye e-posta olarak da gider. Posta, işlemi yapan kişinin bilgisayarında, kendi Outlook'u (varsayılan hesabı) ile gönderilir; alıcı adresi Özlük'ten gelir. Kişi kendi işlemi için kendine posta almaz.")),
    uyari, eksikKart, kisayolKart,
    h('section', { class: 'kart', id: 'eposta-haftalik-kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center' },
      h('div', null, h('strong', null, 'Haftalık özet e-postası'), h('div', { class: 'alt' }, 'Pazartesi sabahı otomatik gönderim, alıcılar ve elle gönderim.')),
      h('button', { type: 'button', id: 'hz-ac', onclick: haftalikAc }, '📅 Haftalık özet e-postası…'))),
    h('section', { class: 'kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center' },
      h('label', { class: 'satir', style: 'align-items:center;gap:8px;cursor:pointer' }, genel, h('strong', null, 'Otomatik e-posta açık')), h('div', { class: 'satir' }, tani, ustlen, gonder)), taniKutu, ozetKutu),
    h('section', { class: 'kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center' }, h('strong', null, 'Olaylar, taslaklar ve bilgi (CC) alıcıları'),
        h('div', { class: 'satir' }, tumAc, tumKapat)),
      h('p', { class: 'alt' }, 'Her olayın e-posta metni (taslak) ve CC alıcıları buradan yönetilir; başlangıçta hepsi açıktır. Zorunlu olay kapatılamaz.'),
      h('div', { class: 'kaydir' }, h('table', { style: 'min-width:760px' }, h('thead', null, h('tr', null, ['#', 'Olay', 'Alıcı', 'Bilgi (CC)', '', 'Açık', ''].map((x) => h('th', null, x)))), olayGovde))),
    duzenKutu,
    h('section', { class: 'kart' }, h('div', { class: 'satir', style: 'justify-content:space-between;align-items:center;margin-bottom:10px' }, h('strong', null, 'Son postalar'), durumSec),
      h('div', { class: 'kaydir' }, h('table', { style: 'min-width:860px' }, h('thead', null, h('tr', null, ['Zaman', 'Alıcı', 'Adres', 'CC', 'Konu', 'Durum', 'Not'].map((x) => h('th', null, x)))), listeGovde))));
}
