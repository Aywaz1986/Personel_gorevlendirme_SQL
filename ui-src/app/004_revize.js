// Dilim 8: atanmış talepte iptal, erken bitiş, çıkarma, ikame, revize ve sorumlu devri paneli ("Yönet…").
function revizeDurumAd(d) { return ({ BEKLIYOR: 'Onay bekliyor', ONAYLANDI: 'Uygulandı', REDDEDILDI: 'Reddedildi', GERI_CEKILDI: 'Geri çekildi' })[d] || d; }
function revizeDurumTur(d) { return ({ BEKLIYOR: 'uyari', ONAYLANDI: 'iyi', REDDEDILDI: 'kotu', GERI_CEKILDI: 'soluk' })[d] || 'soluk'; }

async function talepYonetPaneli(talepId, geri, ilkAcik) {
  const yon = S.gorunum === 'YONETICI';
  const st = { t: null, revizeler: [], devir: [], acik: ilkAcik || '', ikame: null, cakisma: null, yeniKisi: null, rv: null, musait: {}, fazla: null, havuz: null, pr: null, atamaPanel: null };
  const kap = h('div', { style: 'display:flex;flex-direction:column;gap:14px;min-width:0' });

  // Vazgeç: formdaki değişiklikleri atar ve Görevi Yönet ekranını kapatır (Dilim 45; eskiden yalnız yeniden çiziyordu, hep görünen formlarda görünür etkisi yoktu).
  function vazgec() { st.acik = ''; st.ikame = null; st.cikar = null; st.yeniKisi = null; st.rv = null; st.pr = null; st.cakisma = null; st.fazla = null; geri(false); }

  // Dilim 73: boş kontenjana (istenen > atanan) Görevi Yönet'ten doğrudan personel atama; atama paneli aynı ekranda açılır.
  async function atamaAc() {
    try { st.atamaPanel = await atamaPaneli(talepId, false, async () => { st.atamaPanel = null; await yukle(); }); ciz(); } catch (e) { hata(e); }
  }
  const eksikSayi = (t) => t.gunler.reduce((n, g) => n + Math.max(0, (Number(g.kisi) || 0) - (g.atananlar || []).length), 0);

  async function yukle() {
    st.t = await Kopru.cagir('talepGetir', { id: talepId });
    st.revizeler = await Kopru.cagir('revizeListe', { talepId });
    st.devir = await Kopru.cagir('sorumluDevirListe', { talepId });
    st.denetim = null;
    if (yon) { try { st.denetim = await Kopru.cagir('talepDenetim', { talepId }); } catch (e) { /* günlük bilgi amaçlıdır; ekranı engellemez */ } }
    st.musait = {};
    for (const x of st.revizeler.filter((r) => r.durum === 'BEKLIYOR' && (r.gunler || []).length)) {
      try { st.musait[x.id] = await Kopru.cagir('revizeMusaitlik', { id: x.id }); } catch (e) { /* bilgi amaçlı; onayı engellemez */ }
    }
    ciz();
  }
  // Onay: kişi sayısı düşürülüyorsa önce çıkarılacak kişiler seçtirilir (Yönetici seçer).
  async function onayla(x) {
    try {
      const f = (x.gunler || []).length ? await Kopru.cagir('revizeFazlalik', { id: x.id }) : [];
      if (!f.length) { await Kopru.cagir('revizeOnayla', { id: x.id, __talepId: talepId, __ozet: [['Revize', x.kod || x.id], ['İsteyen', x.isteyen]] }); toast('Revize uygulandı.'); st.fazla = null; await yukle(); return; }
      st.fazla = { id: x.id, satirlar: f, secili: new Set() }; ciz();
    } catch (e) { hata(e); }
  }
  function fazlaKutusu(x) {
    if (!st.fazla || st.fazla.id !== x.id) return null;
    const grup = new Map();
    for (const r of st.fazla.satirlar) { const k = r.tarih + '|' + r.zaman; if (!grup.has(k)) grup.set(k, []); grup.get(k).push(r); }
    return h('div', { class: 'kart', style: 'margin-top:8px;border-color:var(--uyari,#c60)' },
      h('b', null, 'Kişi sayısı azalıyor: çıkarılacak kişileri seçin'),
      [...grup.values()].map((l) => h('div', { style: 'margin-top:6px' },
        h('div', { class: 'alt' }, takvimTarihYaz(l[0].tarih) + ' · ' + atamaTamAd(l[0].zaman) + ' — ' + l[0].atanmis + ' atanmış, ' + l[0].yeni + ' istenen: ' + l[0].fazla + ' kişi çıkarılmalı'),
        l.map((r) => h('label', { class: 'onay' }, h('input', { type: 'checkbox', checked: st.fazla.secili.has(r.atamaId), onchange: (e) => { if (e.target.checked) st.fazla.secili.add(r.atamaId); else st.fazla.secili.delete(r.atamaId); } }), ' ' + r.ad)))),
      h('div', { class: 'satir', style: 'margin-top:8px' }, h('button', { class: 'ana', type: 'button', onclick: async () => {
        try { await Kopru.cagir('revizeOnayla', { id: x.id, cikar: [...st.fazla.secili], __talepId: talepId, __ozet: [['Çıkarılacak kişi sayısı', String(st.fazla.secili.size)]] }); toast('Seçilenler görevden çıkarıldı, revize uygulandı.'); st.fazla = null; await yukle(); } catch (e) { hata(e); }
      } }, 'Seçilenleri çıkar ve onayla'), h('button', { type: 'button', onclick: () => { st.fazla = null; ciz(); } }, 'Vazgeç')));
  }
  const MUSAIT_AD = { MUSAIT: 'müsait', GOREV: 'başka görevde', IZIN: 'izinli', RAPOR: 'raporlu' };
  function musaitSatiri(x) {
    const m = st.musait[x.id];
    if (!m || !m.length) return null;
    const sorun = m.filter((r) => r.durum !== 'MUSAIT');
    return h('div', { class: sorun.length ? 'mesaj kotu' : 'alt', style: 'margin-top:6px' },
      h('b', null, 'Eklenen günlerde atanmış kişilerin durumu: '),
      sorun.length ? sorun.map((r) => r.ad + ' ' + takvimTarihYaz(r.tarih) + ' ' + atamaTamAd(r.zaman) + ' ' + MUSAIT_AD[r.durum]).join(' · ') : 'hepsi müsait');
  }
  async function dene(is, mesaj, kapat) {
    try { const sonuc = await is(); if (mesaj) toast(mesaj + (sonuc && sonuc.uyari ? ' ' + sonuc.uyari : '')); st.acik = ''; st.ikame = null; st.cakisma = null; st.yeniKisi = null; st.rv = null; st.pr = null; st.havuz = null; if (kapat) geri(true); else await yukle(); } catch (e) { hata(e); }
  }
  const alan = (yer, uz) => h('input', { type: 'text', class: 'metin', placeholder: yer, 'aria-label': yer, maxlength: '300', style: 'flex:1;min-width:' + (uz || 240) + 'px' });

  function cakismaKutusu() {
    if (!st.cakisma) return null;
    return h('section', { class: 'mesaj uyari', style: 'border:2px solid var(--uyari)' }, h('h2', { style: 'margin:0 0 8px;font-size:calc(16px * var(--yk,1))' }, 'Çakışma kararı'), h('div', null, st.cakisma.mesaj),
      h('div', { class: 'alt', style: 'margin:8px 0;color:inherit' }, 'Sistem kendi başına karar vermez. İzin ve rapor çakışmasında bu seçenek yoktur (işlem reddedilir).'),
      h('div', { class: 'alt', style: 'margin:0 0 8px;color:inherit' }, 'Dikkat: çakışan görevden çıkarılan kişinin o gündeki görevi açıkta kalır. Yerine başkasını atayamazsanız o talepte "Atanamadı" ile bildirebilirsiniz ("Personeli eksik günler" kartından görebilirsiniz).'),
      h('div', { class: 'satir' }, h('button', { type: 'button', onclick: () => { st.cakisma = null; ciz(); } }, 'Vazgeç'),
        h('button', { class: 'ana', type: 'button', onclick: () => st.cakisma.devam() }, 'Çakışan görevden çıkar ve ikameyi uygula')));
  }

  function ikameFormu() {
    if (st.acik !== 'ikame' || !st.ikame) return null;
    const bas = h('input', { type: 'text', class: 'metin', placeholder: 'GG.AA.YYYY (boş = bugünden)', style: 'width:200px', 'aria-label': 'İkame başlangıç tarihi' });
    if (st.ikame.bastan) bas.value = takvimTarihYaz(st.ikame.bastan);
    const neden = alan('Neden (isteğe bağlı)');
    if (st.ikame.gun && st.ikame.tek === undefined) st.ikame.tek = true;   // seçim kişi seçilince yeniden çizimde korunur
    const tekGun = st.ikame.gun ? h('input', { type: 'checkbox', id: 'ikame-tek-gun', checked: !!st.ikame.tek, onchange: () => { st.ikame.tek = tekGun.checked; bas.disabled = tekGun.checked; } }) : null;
    if (tekGun) bas.disabled = tekGun.checked;
    async function uygula(karar) {
      if (!st.yeniKisi) { toast('Yeni kişiyi seçin.', 'kotu'); return; }
      let b = '';
      const gun = tekGun && tekGun.checked ? st.ikame.gun : '';
      if (!gun && bas.value.trim()) { b = talepTarihOku(bas.value); if (!b) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; } }
      try {
        const r = await Kopru.cagir('atamaIkame', { talepId, eski: st.ikame.sicil, yeni: st.yeniKisi.sicil, bastan: b, gun, karar, neden: neden.value, __ozet: [['Eski kişi', st.ikame.ad || st.ikame.sicil], ['Yeni kişi', st.yeniKisi.ad]] });
        toast('İkame yapıldı (' + r.degisen + ' kişi-gün).' + (r.uyari ? ' ' + r.uyari : '')); st.acik = ''; st.ikame = null; st.cakisma = null; st.yeniKisi = null; await yukle();
      } catch (e) { if (e.kod === 'cakisma') { st.cakisma = { mesaj: e.message, devam: () => uygula('CIKAR') }; ciz(); } else hata(e); }
    }
    return h('section', { class: 'kart' }, h('h2', null, 'İkame: ' + st.ikame.ad + ' yerine'),
      h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Bu kişinin bu talepteki, seçilen tarihten itibaren tüm aktif günleri yeni kişiye geçer; eski kişi ve yeni kişi bilgilendirilir.'),
      st.yeniKisi ? h('div', { class: 'satir', style: 'align-items:center' }, rozet(st.yeniKisi.ad + ' (' + st.yeniKisi.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { st.yeniKisi = null; ciz(); } }, 'Değiştir'))
        : talepPersonelAra('Yeni kişinin adını yazın…', (p) => { st.yeniKisi = { sicil: p.sicil, ad: p.ad }; ciz(); }),
      tekGun ? h('label', { style: 'display:flex;gap:8px;align-items:center;margin-top:8px;cursor:pointer' }, tekGun, 'Yalnız ' + takvimTarihYaz(st.ikame.gun) + ' günü için (işaret kalkarsa bu günden itibaren tüm günler)') : null,
      h('div', { class: 'satir', style: 'margin-top:8px' }, bas, neden),
      h('div', { class: 'satir', style: 'margin-top:8px' }, h('button', { class: 'ana', type: 'button', onclick: () => uygula('REDDET') }, 'İkameyi uygula'), h('button', { type: 'button', onclick: () => { st.acik = ''; st.ikame = null; ciz(); } }, 'Vazgeç')));
  }

  function cikarFormu() {
    if (st.acik !== 'cikar' || !st.cikar) return null;
    const c = st.cikar, neden = alan('Çıkarma nedeni (zorunlu)');
    return h('section', { class: 'kart' }, h('h2', null, 'Görevden çıkar: ' + c.ad), h('div', { class: 'alt', style: 'margin-bottom:8px' }, (c.tarih ? takvimTarihYaz(c.tarih) + ' ' + atamaTamAd(c.zaman) + ' atamasını' : 'Kişinin bu görevdeki TÜM aktif atamalarını') + ' kaldırır (kişiye ve sorumluya bildirim gider).'),
      h('div', { class: 'satir' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => dene(() => Kopru.cagir('atamaCikar', { talepId, sicil: c.sicil, ...(c.tarih ? { tarih: c.tarih, zaman: c.zaman } : {}), neden: neden.value, __ozet: [['Personel', c.ad]] }), 'Görevden çıkarıldı.') }, 'Çıkar'),
        h('button', { type: 'button', onclick: () => { st.acik = ''; ciz(); } }, 'Vazgeç')));
  }

  function atanamadiFormu() {
    if (st.acik !== 'atanamadi' || !st.atanamadi) return null;
    const c = st.atanamadi, neden = alan('Neden (zorunlu, ör. uygun personel bulunamadı)');
    const eksikler = ((st.t && st.t.gunler) || []).filter((g) => (g.atananlar || []).length < g.kisi);
    const anahtar = (g) => g.tarih + '|' + g.zaman;
    if (!c.secili) c.secili = new Set([c.tarih + '|' + c.zaman]);
    const kutular = eksikler.map((g) => h('label', { style: 'display:flex;gap:8px;align-items:center;padding:3px 0' },
      h('input', { type: 'checkbox', checked: c.secili.has(anahtar(g)), onchange: (e) => { if (e.target.checked) c.secili.add(anahtar(g)); else c.secili.delete(anahtar(g)); } }),
      takvimTarihYaz(g.tarih) + ' ' + atamaTamAd(g.zaman) + ' — eksik ' + (g.kisi - (g.atananlar || []).length)));
    return h('section', { class: 'kart', id: 'atanamadiForm' }, h('h2', null, 'Atama yapılamayan gün(ler)'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Personel atanamayan günleri işaretleyin. Talep reddedilmez; işaretli gün/dilimlerdeki eksik kişiler talepten düşer ve proje sorumlusuna tek bildirimle iletilir.'),
      h('div', { style: 'margin-bottom:8px' }, ...kutular),
      h('div', { class: 'satir' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => {
        const gunler = eksikler.filter((g) => c.secili.has(anahtar(g))).map((g) => ({ tarih: g.tarih, zaman: g.zaman }));
        if (!gunler.length) { hata(new Error('En az bir gün işaretleyin.')); return; }
        dene(() => Kopru.cagir('atamaGunAtanamadi', { talepId, gunler, neden: neden.value }), 'Atanamadı olarak bildirildi.');
      } }, 'Bildir'),
        h('button', { type: 'button', onclick: () => { st.acik = ''; ciz(); } }, 'Vazgeç')));
  }

  function iptalFormu() {
    const neden = alan('İptal nedeni (zorunlu)');
    return h('section', { class: 'kart' }, h('h2', null, 'Görevi iptal et'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Tüm atamalar kaldırılır, atanan kişilere bildirim gider; talep "İptal" olur. Başlamış görevde "Erken bitiş" kullanın.'),
      h('div', { class: 'satir' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => { dene(() => Kopru.cagir('talepIptal', { id: talepId, neden: neden.value }), 'Görev iptal edildi.', true); } }, 'İptal et'),
        h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  function devirFormu() {
    const neden = alan('Neden (isteğe bağlı)');
    return h('section', { class: 'kart yn-kart' }, h('div', { class: 'yn-baslik' }, h('h2', null, '🧍‍♂️ Proje sorumlusu devri'), rozet('Mevcut: ' + st.t.sorumluAdi, 'bilgi')), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Görevin proje sorumluluğunu başka bir yetkiliye doğrudan devredebilirsiniz. Yeni ve eski sorumlu bilgilendirilir.'),
      st.yeniKisi ? h('div', { class: 'satir', style: 'align-items:center' }, rozet(st.yeniKisi.ad + ' (' + st.yeniKisi.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { st.yeniKisi = null; ciz(); } }, 'Değiştir'))
        : talepPersonelAra('Yeni sorumlunun adını yazın…', (p) => { st.yeniKisi = { sicil: p.sicil, ad: p.ad }; ciz(); }),
      h('div', { class: 'satir', style: 'margin-top:8px' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => { if (!st.yeniKisi) { toast('Yeni sorumluyu seçin.', 'kotu'); return; } dene(() => Kopru.cagir('sorumluDevret', { talepId, yeniSicil: st.yeniKisi.sicil, neden: neden.value, __ozet: [['Yeni sorumlu', st.yeniKisi.ad]] }), 'Sorumlu devredildi.', true); } }, 'Devret'),
        h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  // Bekleyen revizenin gün listesi mevcut günlerin saf kaydırması ise yeni ilk günü döndürür (Dilim 67).
  function tasimaTarihi(x) {
    if (x.durum !== 'BEKLIYOR' || !st.t) return null;
    const a = (x.gunler || []).map((g) => g.tarih).sort(), b = st.t.gunler.map((g) => g.tarih).sort();
    if (!a.length || a.length !== b.length) return null;
    const d = Math.round((new Date(a[0] + 'T00:00:00') - new Date(b[0] + 'T00:00:00')) / 86400000);
    return d && a.every((v, i) => Math.round((new Date(v + 'T00:00:00') - new Date(b[i] + 'T00:00:00')) / 86400000) === d) ? a[0] : null;
  }
  // ===== Dilim 75: Görevi Yönet yeni arayüz (tasarım prototipinden): KPI + çekmeceler + gün matrisi, kişi kartları, fark kartları, zaman tüneli =====
  const hsMi = (iso) => [0, 6].includes(new Date(iso + 'T00:00:00').getDay());
  const tr1 = (n) => String(Math.round(n * 10) / 10).replace('.', ',');
  const DIL = { TAM: 'TAM', OO: 'ÖÖ', OS: 'ÖS' };
  const saatNokta = (s) => String(s || '').replace(':', '.');
  const kisalt = (s, n) => { const x = String(s || '').trim(); return x.length > (n || 60) ? x.slice(0, n || 60) + '…' : (x || '—'); };
  const tutar = (g) => (g.zaman === 'TAM' ? 1 : 0.5);
  const gunAnahtar = (g) => g.tarih + '|' + g.zaman;
  function rv() {
    if (!st.rv) st.rv = { metin: st.t.gorevMetni || '', nitelik: st.t.nitelik || '', sb: st.t.saatBaslangic, sbit: st.t.saatBitis, son: null, tasi: null, neden: '', yeniSor: null, gunler: st.t.gunler.map((g) => ({ tarih: g.tarih, zaman: g.zaman, kisi: g.kisi, atanan: (g.atananlar || []).length })) };
    return st.rv;
  }
  const gunSirala = (l) => l.sort((a, b) => (gunAnahtar(a) < gunAnahtar(b) ? -1 : 1));
  function gunDegistiMi() {
    const r = rv(), a = gunSirala(r.gunler.slice()), b = gunSirala(st.t.gunler.map((g) => ({ tarih: g.tarih, zaman: g.zaman, kisi: g.kisi })));
    return a.length !== b.length || a.some((g, i) => g.tarih !== b[i].tarih || g.zaman !== b[i].zaman || g.kisi !== b[i].kisi);
  }
  const saatDegistiMi = () => { const r = rv(); return r.sb.trim() !== st.t.saatBaslangic || r.sbit.trim() !== st.t.saatBitis; };
  const kutu = (...c) => h('section', { class: 'kart yn-kart' }, ...c);
  const baslik = (ad, sag, alt) => h('div', { class: 'yn-baslik' }, h('div', null, h('h2', null, ad), alt ? h('div', { class: 'alt' }, alt) : null), sag || null);
  const alanKutu = (ad, el) => h('label', { class: 'yn-alan' }, h('span', null, ad), el);
  const nedenKutusu = (yer) => { const r = rv(), n = h('input', { type: 'text', class: 'metin', placeholder: yer || 'Revize açıklaması (isteğe bağlı)…', value: r.neden || '', 'aria-label': 'Revize nedeni', style: 'flex:1;min-width:230px' }); n.addEventListener('input', () => { r.neden = n.value; }); return n; };

  // Tek revize isteği; bölüme göre yalnız ilgili alanlar gönderilir. Yönetici anında uygular, Sorumlu onaya düşer.
  function revizeGonder(bolum) {
    const t = st.t, r = rv(), g = { talepId, neden: r.neden || '' };
    if (bolum === 'bilgi') {
      if (r.metin.trim() !== (t.gorevMetni || '')) g.gorevMetni = r.metin;
      if (r.nitelik.trim() !== (t.nitelik || '')) g.nitelik = r.nitelik;
    } else if (bolum === 'sure') {
      if (saatDegistiMi()) { g.saatBaslangic = r.sb.trim(); g.saatBitis = r.sbit.trim(); }
      if (gunDegistiMi()) g.gunler = gunSirala(r.gunler.slice()).map((x) => ({ tarih: x.tarih, zaman: x.zaman, kisi: x.kisi }));
    }
    if (Object.keys(g).length === 2) { toast('Değişen bir alan yok.', 'kotu'); return; }
    dene(() => Kopru.cagir('revizeIste', { ...g, __tasi: !!r.tasi, __ozet: [] }), yon ? 'Revize uygulandı.' : 'Revize isteği gönderildi; Yönetici onayı bekleniyor.');
  }

  // ---- Sekme 1: Görev bilgileri & konum (tek kart) ----
  function projeAlanlari() {
    if (!st.havuz) { Kopru.cagir('havuzListe', {}).then((l) => { st.havuz = l; ciz(); }).catch(hata); return h('div', { class: 'alt' }, 'Proje havuzu yükleniyor…'); }
    const t = st.t;
    if (!st.pr) st.pr = { ana: t.ana, alt: t.alt, faaliyet: t.faaliyet, konum: t.konum };
    const pr = st.pr, hv = st.havuz.filter((x) => x.aktif && !x.birlestirildiId);
    const bul = (sev, ust, ad) => hv.find((x) => x.seviye === sev && (x.ustId || 0) === (ust || 0) && x.ad === ad);
    const anaK = bul(1, 0, pr.ana), altK = anaK && bul(2, anaK.id, pr.alt || 'Genel'), fK = altK && bul(3, altK.id, pr.faaliyet);
    const oner = (sev, ust) => hv.filter((x) => x.seviye === sev && (x.ustId || 0) === (ust || 0)).map((x) => x.ad);
    const girdi = (ad, anahtar, liste) => {
      const id = 'pr-' + anahtar, dl = h('datalist', { id }, liste.map((v) => h('option', { value: v })));
      const i = h('input', { type: 'text', class: 'metin', list: id, value: pr[anahtar] || '', maxlength: '300', 'aria-label': ad, disabled: !yon });
      i.addEventListener('change', () => { pr[anahtar] = i.value.trim(); ciz(); }); i.addEventListener('input', () => { pr[anahtar] = i.value; });
      return alanKutu(ad, h('span', { style: 'display:contents' }, i, dl));
    };
    return h('div', { class: 'yn-izgara4' }, girdi('Ana Proje', 'ana', oner(1, 0)), girdi('Alt Proje', 'alt', anaK ? oner(2, anaK.id) : []), girdi('Faaliyet / İş Paketi', 'faaliyet', altK ? oner(3, altK.id) : []), girdi('📍 Görev Yerleşkesi / Konum', 'konum', fK ? oner(4, fK.id) : []));
  }
  function bilgiSekmesi() {
    const t = st.t, r = rv(), pr = st.pr;
    const projeDegisti = () => yon && pr && (pr.ana !== t.ana || pr.alt !== t.alt || pr.faaliyet !== t.faaliyet || pr.konum !== t.konum);
    const metin = h('textarea', { class: 'metin', rows: '4', maxlength: '1000', 'aria-label': 'Görev açıklaması' }, r.metin), nitelik = h('textarea', { class: 'metin', rows: '4', maxlength: '1000', 'aria-label': 'Saha / Operasyon Notu' }, r.nitelik);
    const sayi = () => (projeDegisti() ? 1 : 0) + (r.metin.trim() !== (t.gorevMetni || '') ? 1 : 0) + (r.nitelik.trim() !== (t.nitelik || '') ? 1 : 0);
    const rz = h('span', { class: 'rozet ' + (sayi() ? 'uyari' : 'iyi'), id: 'yn-bilgi-rozet' }, sayi() ? '● ' + sayi() + ' alan değiştirildi' : '✓ Güncel');
    const guncelle = () => { const n = sayi(); rz.className = 'rozet ' + (n ? 'uyari' : 'iyi'); rz.textContent = n ? '● ' + n + ' alan değiştirildi' : '✓ Güncel'; };
    metin.addEventListener('input', () => { r.metin = metin.value; guncelle(); }); nitelik.addEventListener('input', () => { r.nitelik = nitelik.value; guncelle(); });
    return [kutu(baslik('📝 Proje bağlamı, yerleşke ve görev tanımı', rz, 'Proje hiyerarşisi ve görev açıklaması tek formda. ' + (yon ? 'Yönetici olarak değişiklikleriniz anında uygulanır.' : 'Proje bağlamını yalnız Yönetici değiştirir; metin ve saha notu değişiklikleriniz Yönetici onayına düşer.')),
      projeAlanlari(),
      h('div', { class: 'yn-izgara2', style: 'margin-top:12px' }, alanKutu('Görev açıklaması / yapılacak iş', metin), alanKutu('Saha / Operasyon & Güvenlik Notu', nitelik)),
      h('div', { class: 'yn-alt-sira' }, nedenKutusu(), h('button', { type: 'button', onclick: () => { st.rv = null; st.pr = null; toast('Form değişiklikleri sıfırlandı.', 'uyari'); ciz(); } }, 'Sıfırla'),
        h('button', { type: 'button', class: 'ana', id: 'yn-bilgi-kaydet', onclick: async () => {
          const g = { talepId, neden: r.neden || '' };
          if (r.metin.trim() !== (t.gorevMetni || '')) g.gorevMetni = r.metin;
          if (r.nitelik.trim() !== (t.nitelik || '')) g.nitelik = r.nitelik;
          const pd = projeDegisti();
          if (!pd && Object.keys(g).length === 2) { toast('Değiştirilmiş bir alan bulunmuyor.', 'uyari'); return; }
          if (pd && (!pr.ana.trim() || !pr.faaliyet.trim() || !pr.konum.trim())) { toast('Ana Proje, Faaliyet ve Yerleşke boş olamaz.', 'kotu'); return; }
          dene(async () => {
            if (pd) await Kopru.cagir('talepProjeDegistir', { talepId, ana: pr.ana.trim(), alt: (pr.alt || '').trim(), faaliyet: pr.faaliyet.trim(), konum: pr.konum.trim(), neden: r.neden || '' });
            if (Object.keys(g).length > 2) await Kopru.cagir('revizeIste', { ...g, __ozet: [] });
          }, yon ? 'Bilgiler güncellendi.' : 'Bilgi revizesi gönderildi; Yönetici onayı bekleniyor.');
        } }, yon ? '✓ Bilgileri doğrudan güncelle' : '📤 Bilgi revizesi gönder')))];
  }

  // ---- Sekme 2: Süre & gün planı ----
  function cekmece(ilk, son) {
    const r = rv(), kap2 = (cls, ad, ...c) => h('section', { class: 'kart yn-cekmece ' + cls }, h('div', { class: 'yn-baslik' }, h('h3', null, ad), h('button', { type: 'button', class: 'kucuk', onclick: () => { st.cek = null; ciz(); } }, '✕ Kapat')), h('div', { class: 'yn-satir' }, ...c));
    const tarihGir = (id, ad, deger) => { const i = h('input', { type: 'text', class: 'metin', id, 'aria-label': ad, placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(deger), style: 'width:130px' }); i.iso = () => talepTarihOku(i.value); return i; };
    const ekle = (g) => { r.gunler.push(g); gunSirala(r.gunler); r.tasi = null; r.son = null; };
    const gun = (d) => new Date(d + 'T00:00:00'), iso = (d) => takvimIso(d), ekleGun = (s, n) => iso(new Date(gun(s).getTime() + n * 86400000));
    if (st.cek === 'UZAT') {
      const yeni = tarihGir('yn-uzat-son', 'Yeni bitiş tarihi', ekleGun(son, 3), ekleGun(son, 1)), hsAtla = h('input', { type: 'checkbox', id: 'yn-hs-atla', checked: true });
      return kap2('', '➕ Görev süresini uzat', alanKutu('Mevcut son gün', h('input', { type: 'text', class: 'metin', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(son), disabled: true, style: 'width:130px' })), alanKutu('Yeni bitiş tarihi', yeni),
        h('label', { class: 'yn-onay' }, hsAtla, 'Hafta sonlarını (Cmt–Paz) atla'),
        h('button', { type: 'button', class: 'ana', id: 'yn-uzat', onclick: () => {
          if (!yeni.iso() || !yeni.iso() || yeni.iso() <= son) { toast('Yeni bitiş tarihi mevcut son günden sonra olmalıdır.', 'uyari'); return; }
          const sonKisi = r.gunler[r.gunler.length - 1].kisi; let n = 0;
          for (let d = ekleGun(son, 1); d <= yeni.iso(); d = ekleGun(d, 1)) if (!hsAtla.checked || !hsMi(d)) { r.gunler.push({ tarih: d, zaman: 'TAM', kisi: sonKisi, atanan: 0, yeni: true }); n++; }
          gunSirala(r.gunler); r.tasi = null; r.son = null; st.cek = null; ciz(); toast('+' + n + ' gün plana eklendi.');
        } }, 'Günleri plana ekle'));
    }
    if (st.cek === 'ERKEN') {
      const e = tarihGir('yn-erken-son', 'Yeni son çalışma günü', ekleGun(son, -1), ilk, ekleGun(son, -1));
      const nk = nedenKutusu('Erken bitiş nedeni (atanmış kişi varsa zorunlu, en az 3 karakter)…'); nk.id = 'yn-erken-neden';
      return kap2('uyari', '✂️ Erken bitir / süreyi kısalt', alanKutu('Yeni son çalışma günü', e), alanKutu('Erken bitiş nedeni', nk), h('button', { type: 'button', class: 'uyari-btn', id: 'yn-erken', onclick: () => {
        if (!e.iso() || e.iso() < ilk || e.iso() >= son) { toast('Geçerli bir erken bitiş tarihi seçin.', 'uyari'); return; }
        const cikan = r.gunler.filter((g) => g.tarih > e.iso()), ca = cikan.reduce((a, g) => a + g.atanan, 0);
        if (ca > 0) {
          if (!yon) { toast('Kısaltılan günlerde atanmış kişi var; önce kişileri görevden çıkarın.', 'kotu'); return; }
          if ((r.neden || '').trim().length < 3) { toast('Erken bitiş nedenini yazın (en az 3 karakter).', 'uyari'); nk.focus(); return; }
          dene(() => Kopru.cagir('talepErkenBitir', { id: talepId, yeniSon: e.iso(), neden: r.neden || '', __ozet: [['Kaldırılacak atama', ca + ' (kişilere bildirim gider)']] }), 'Görev ' + takvimTarihYaz(e.iso()) + ' tarihinde bitirildi.'); return;
        }
        r.gunler = r.gunler.filter((g) => g.tarih <= e.iso()); r.tasi = null; r.son = null; st.cek = null; ciz(); toast('Görev ' + takvimTarihYaz(e.iso()) + ' tarihinde bitecek şekilde kısaltıldı.');
      } }, 'Süreyi kısalt'), h('div', { class: 'alt', style: 'flex-basis:100%' }, 'Kısaltılan günlerde atanmış kişi varsa (yalnız Yönetici) işlem hemen uygulanır ve kişilere bildirim gider; atanmış kişi yoksa plana yansır, "Uygula" ile kaydedilir.'));
    }
    if (st.cek === 'GUN_EKLE') {
      const tg = tarihGir('yn-ara-gun', 'Eklenecek gün', ekleGun(son, 3)), z = h('select', { 'aria-label': 'Eklenecek günün zaman dilimi' }, h('option', { value: 'TAM' }, 'Tam gün'), h('option', { value: 'OO' }, 'Öğleden önce'), h('option', { value: 'OS' }, 'Öğleden sonra'));
      return kap2('', '📌 Atlanmış / ara gün ekle', alanKutu('Eklenecek tarih', tg), alanKutu('Dilim', z), h('button', { type: 'button', class: 'ana', id: 'revizeGunEkle', onclick: () => {
        if (!tg.iso()) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'uyari'); return; }
        if (r.gunler.some((g) => g.tarih === tg.iso())) { toast('Bu gün zaten planda.', 'uyari'); return; }
        ekle({ tarih: tg.iso(), zaman: z.value, kisi: r.gunler[r.gunler.length - 1].kisi, atanan: 0, yeni: true }); st.cek = null; ciz();
      } }, 'Plana ekle'), h('div', { class: 'alt', style: 'flex-basis:100%' }, 'Aradaki günleri atlayabilirsiniz (örn. Pzt, Sal, Cum). Eklenen günlere görevdeki kişiler uygunsa (izin/rapor/başka görev yoksa) otomatik atanır.'));
    }
    if (st.cek === 'TASI') {
      const tg = tarihGir('yn-tasi-bas', 'Yeni başlangıç tarihi', ekleGun(ilk, 7));
      return kap2('mor', '🚚 Görevi başka tarihe taşı (ötele / öne al)', alanKutu('Mevcut başlangıç', h('input', { type: 'text', class: 'metin', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(ilk), disabled: true, style: 'width:130px' })), alanKutu('Yeni başlangıç tarihi', tg), h('button', { type: 'button', class: 'ana', id: 'yn-tasi', onclick: () => {
        const o = st.t.gunler.map((g) => g.tarih).sort()[0];
        if (!tg.iso() || tg.iso() === o) return;
        const fark = Math.round((gun(tg.iso()) - gun(o)) / 86400000);
        r.tasi = tg.iso(); r.son = null;
        r.gunler = st.t.gunler.map((g) => ({ tarih: ekleGun(g.tarih, fark), zaman: g.zaman, kisi: g.kisi, atanan: 0, yeni: true })); gunSirala(r.gunler); st.cek = null; ciz();
        toast('Tüm görev ' + (fark > 0 ? '+' + fark : fark) + ' gün ötelendi; kaydetmek için "Uygula"ya basın. Atanan kişiler birlikte kayar (çakışan kişinin ataması çıkar).');
      } }, 'Tüm günleri kaydır'));
    }
    if (st.cek === 'SAAT') {
      const b = h('input', { type: 'time', class: 'metin', id: 'yn-saat-b', value: r.sb, 'aria-label': 'Başlangıç saati' }), s = h('input', { type: 'time', class: 'metin', id: 'yn-saat-s', value: r.sbit, 'aria-label': 'Bitiş saati' });
      return kap2('', '🕒 Standart mesai saatini düzenle', alanKutu('Başlangıç', b), alanKutu('Bitiş', s), h('button', { type: 'button', class: 'ana', id: 'yn-saat', onclick: () => { if (!b.value || !s.value) return; r.sb = b.value; r.sbit = s.value; st.cek = null; ciz(); } }, 'Tam günlere uygula'));
    }
    return null;
  }
  function sureSekmesi() {
    const t = st.t, r = rv(), G = r.gunler, sec = st.sec || (st.sec = new Set());
    const ilk = G[0].tarih, son = G[G.length - 1].tarih;
    const plan = G.reduce((a, g) => a + g.kisi * tutar(g), 0), atn = G.reduce((a, g) => a + g.atanan * tutar(g), 0);
    const topK = G.reduce((a, g) => a + g.kisi, 0), topA = G.reduce((a, g) => a + g.atanan, 0), yuzde = topK ? Math.round(topA / topK * 100) : 0;
    const kpi = (cls, ust, ikon, deger, alt) => h('div', { class: 'yn-kpi ' + cls }, h('div', { class: 'yn-kpi-ust' }, h('span', null, ust), h('span', null, ikon)), h('div', { class: 'yn-kpi-deger' }, deger), h('div', { class: 'alt' }, alt));
    const cb = (id, ad, cls) => h('button', { type: 'button', id: 'yn-cek-' + id, class: st.cek === id ? (cls || 'ana') : '', onclick: () => { st.cek = st.cek === id ? null : id; ciz(); } }, ad);
    const degisti = gunDegistiMi() || saatDegistiMi();
    const dilimDegistir = (g, z) => {
      if (g.atanan > 0) { toast('Bu günde atanmış kişi var; önce Personel sekmesinden çıkarın.', 'uyari'); return; }
      if (G.some((x) => x !== g && x.tarih === g.tarih && x.zaman === z)) { toast('Aynı gün/dilim zaten planda.', 'uyari'); return; }
      g.zaman = z; ciz();
    };
    const saatGun = (g) => (g.zaman === 'OO' ? saatNokta(r.sb) + ' – 12.00' : g.zaman === 'OS' ? '13.00 – ' + saatNokta(r.sbit) : saatNokta(r.sb) + ' – ' + saatNokta(r.sbit));
    const satirlar = G.map((g) => {
      const y = Math.min(100, Math.round(g.atanan / g.kisi * 100)), ek = (st.t.gunler.find((x) => gunAnahtar(x) === gunAnahtar(g)) || {}).atananlar || [];
      const sicilAd = ek.length ? ek.map((a) => h('span', { class: 'yn-chip' }, a.ad)) : [h('span', { class: 'alt' }, 'Atama bekleniyor')];
      return h('tr', { class: [sec.has(gunAnahtar(g)) ? 'secili' : '', g.yeni ? 'yeni' : '', hsMi(g.tarih) ? 'hs' : ''].join(' ').trim() },
        h('td', null, h('input', { type: 'checkbox', 'aria-label': takvimTarihYaz(g.tarih) + ' seç', checked: sec.has(gunAnahtar(g)), onchange: (e) => { if (e.target.checked) sec.add(gunAnahtar(g)); else sec.delete(gunAnahtar(g)); ciz(); } })),
        h('td', { style: 'white-space:nowrap' }, h('strong', null, takvimTarihYaz(g.tarih)), ' ', h('span', { class: 'alt' }, takvimGun(g.tarih)), g.yeni ? ' ' : null, g.yeni ? rozet('Yeni', 'iyi') : null, hsMi(g.tarih) ? ' ' : null, hsMi(g.tarih) ? rozet('Hafta sonu', 'uyari') : null),
        h('td', null, h('div', { class: 'yn-seg' }, ['TAM', 'OO', 'OS'].map((z) => h('button', { type: 'button', class: 'yn-seg-btn' + (g.zaman === z ? ' aktif' + (z === 'TAM' ? '' : ' yarim') : ''), 'aria-label': takvimTarihYaz(g.tarih) + ' ' + DIL[z], title: g.atanan > 0 ? 'Atanmış kişi var; dilim değiştirilemez' : '', onclick: () => dilimDegistir(g, z) }, DIL[z])))),
        h('td', { class: 'mono alt', style: 'white-space:nowrap' }, saatGun(g)),
        h('td', null, h('div', { class: 'yn-sayac' }, h('button', { type: 'button', class: 'kucuk', 'aria-label': takvimTarihYaz(g.tarih) + ' kişi azalt', onclick: () => { if (g.kisi - 1 < Math.max(1, g.atanan)) { toast('Bu günde ' + g.atanan + ' atanmış kişi var; daha aşağı düşürülemez.', 'uyari'); return; } g.kisi--; ciz(); } }, '−'), h('strong', { 'aria-label': takvimTarihYaz(g.tarih) + ' kişi sayısı' }, String(g.kisi)), h('button', { type: 'button', class: 'kucuk', 'aria-label': takvimTarihYaz(g.tarih) + ' kişi artır', onclick: () => { if (g.kisi < 500) { g.kisi++; ciz(); } } }, '+'))),
        h('td', { style: 'min-width:200px' }, h('div', { class: 'yn-ara' }, h('span', null, h('strong', null, g.atanan + ' / ' + g.kisi), ' personel'), h('b', { style: 'color:var(--' + (y === 100 ? 'iyi' : 'uyari') + ')' }, '%' + y)), h('div', { class: 'yn-bar' }, h('div', { class: 'yn-dolu' + (y < 100 ? ' eksik' : ''), style: 'width:' + y + '%' })), h('div', { class: 'yn-chipler' }, ...sicilAd)),
        h('td', { style: 'text-align:right;white-space:nowrap' }, h('button', { type: 'button', class: 'kucuk kotu-btn', 'aria-label': takvimTarihYaz(g.tarih) + ' ' + atamaTamAd(g.zaman) + ' gününü çıkar', disabled: g.atanan > 0 || G.length < 2, title: g.atanan > 0 ? 'Atanmış kişi var; önce Personel sekmesinden görevden çıkarın.' : G.length < 2 ? 'En az bir gün kalmalı (görevin tamamı için iptal kullanın).' : 'Bu günü görevden kaldır', onclick: () => { r.gunler = G.filter((x) => x !== g); sec.delete(gunAnahtar(g)); r.tasi = null; r.son = null; ciz(); } }, '🗑 Çıkar')));
    });
    const topluDilim = (z) => { let n = 0; G.forEach((g) => { if (sec.has(gunAnahtar(g)) && g.atanan === 0 && !G.some((x) => x !== g && x.tarih === g.tarih && x.zaman === z)) { g.zaman = z; n++; } }); sec.clear(); ciz(); toast(n ? 'Seçili günlerin zaman dilimi güncellendi.' : 'Atanmış kişisi olan günlerin dilimi değiştirilemez.', n ? 'iyi' : 'uyari'); };
    return [
      h('section', { class: 'yn-kpiler' }, kpi('', 'Aktif tarih aralığı', '🗓', takvimTarihYaz(ilk) + ' – ' + takvimTarihYaz(son), 'Toplam ' + G.length + ' gün takvimde aktif'), kpi('iyi', 'Planlanan / atanan efor', '⚡', tr1(plan) + ' Adam-Gün', 'Gerçekleşen atama: ' + tr1(atn) + ' Adam-Gün'),
        kpi('mor', 'Mesai saat aralığı', '🕣', saatNokta(r.sb) + ' – ' + saatNokta(r.sbit), 'ÖÖ / ÖS dilimleri otomatik ölçeklenir'), kpi('uyari', 'Kadro doluluk oranı', '👥', '%' + yuzde + ' (' + topA + '/' + topK + ')', topK - topA > 0 ? (topK - topA) + ' kişi-gün atama bekliyor' : 'Tüm kontenjanlar dolu')),
      h('section', { class: 'kart yn-arac' }, h('div', { class: 'yn-satir' }, cb('UZAT', '➕ Süre uzat'), cb('ERKEN', '✂️ Erken bitir / kısalt', 'uyari-btn'), cb('GUN_EKLE', '📌 Ara gün ekle'), cb('TASI', '🚚 Tarihe taşı')), cb('SAAT', '🕒 Mesai saatini düzenle')),
      cekmece(ilk, son),
      h('section', { class: 'kart yn-tablo-kutu' },
        sec.size ? h('div', { class: 'yn-toplu' }, h('div', null, h('strong', null, sec.size + ' gün seçildi'), ' — toplu zaman dilimi uygula:'), h('div', { class: 'yn-satir' }, h('button', { type: 'button', class: 'kucuk ana', onclick: () => topluDilim('TAM') }, 'Tam gün (TAM)'), h('button', { type: 'button', class: 'kucuk', onclick: () => topluDilim('OO') }, 'Öğleden önce (ÖÖ)'), h('button', { type: 'button', class: 'kucuk', onclick: () => topluDilim('OS') }, 'Öğleden sonra (ÖS)'), h('button', { type: 'button', class: 'kucuk', onclick: () => { sec.clear(); ciz(); } }, 'Temizle'))) : null,
        h('div', { style: 'overflow-x:auto' }, h('table', { class: 'yn-matris' }, h('thead', null, h('tr', null, h('th', { style: 'width:36px' }, h('input', { type: 'checkbox', 'aria-label': 'Tüm günleri seç', checked: sec.size === G.length && G.length > 0, onchange: (e) => { if (e.target.checked) G.forEach((g) => sec.add(gunAnahtar(g))); else sec.clear(); ciz(); } })), ...['Tarih & gün', 'Zaman dilimi', 'Saat', 'İstenen', 'Kadro doluluğu & ekip', 'İşlem'].map((x) => h('th', null, x)))), h('tbody', null, ...satirlar)))),
      degisti ? h('section', { class: 'kart yn-kayit' }, h('div', { class: 'yn-satir', style: 'flex:1;min-width:260px' }, rozet('● Kaydedilmemiş süre planı değişikliği', 'uyari'), nedenKutusu()),
        h('div', { class: 'yn-satir' }, h('button', { type: 'button', onclick: () => { st.rv = null; st.cek = null; st.sec = null; ciz(); toast('Değişiklikler geri alındı.', 'uyari'); } }, 'Vazgeç'), h('button', { type: 'button', class: 'iyi', id: 'yn-sure-kaydet', onclick: () => revizeGonder('sure') }, yon ? '✓ Süre planını doğrudan uygula' : '📤 Süre revizesini onaya gönder'))) : null,
    ];
  }

  // ---- Sekme 3: Personel kadrosu & ikame ----
  function personelSekmesi() {
    const t = st.t, kisiler = new Map();
    t.gunler.forEach((g) => (g.atananlar || []).forEach((a) => { const k = kisiler.get(a.sicil) || { sicil: a.sicil, ad: a.ad, gsm: a.gsm, gun: 0, adam: 0, ilk: g.tarih }; k.gun++; k.adam += tutar(g); if (g.tarih < k.ilk) k.ilk = g.tarih; kisiler.set(a.sicil, k); }));
    const eksik = eksikSayi(t), atanabilir = t.durum === 'KISMEN_ATANDI' || t.durum === 'ONAY_BEKLIYOR';
    const eksikGunler = t.gunler.filter((g) => (g.atananlar || []).length < g.kisi);
    const atanamadiAc = () => { st.acik = 'atanamadi'; st.atanamadi = { tarih: eksikGunler[0].tarih, zaman: eksikGunler[0].zaman, eksik: 1, secili: new Set(eksikGunler.map(gunAnahtar)) }; ciz(); setTimeout(() => { const f = document.getElementById('atanamadiForm'); if (f) f.scrollIntoView({ block: 'center' }); }, 50); };
    const atanamadiGun = (g) => { st.acik = 'atanamadi'; st.atanamadi = { tarih: g.tarih, zaman: g.zaman, secili: new Set([gunAnahtar(g)]) }; ciz(); setTimeout(() => { const f = document.getElementById('atanamadiForm'); if (f) f.scrollIntoView({ block: 'center' }); }, 50); };
    const ikameAc = (sicil, ad, bastan, gun) => { st.acik = 'ikame'; st.ikame = { sicil, ad, bastan, gun: gun || '' }; st.yeniKisi = null; ciz(); };
    return [cakismaKutusu(), ikameFormu(), cikarFormu(), atanamadiFormu(),
      eksik > 0 && yon && atanabilir ? h('section', { class: 'kart yn-uyari-bant', id: 'yn-eksik-bandi' }, h('div', null, h('strong', null, '👥 Görevde henüz atanmamış ' + eksik + ' kişi-gün kontenjan bulunuyor.'), h('div', { class: 'alt' }, 'Boş günlere müsait personel atayabilir veya uygun personel yoksa talebi reddetmeden "Atanamadı" bildirebilirsiniz.')),
        h('div', { class: 'yn-satir' }, h('button', { type: 'button', class: 'ana', id: 'yn-eksik-ata', onclick: atamaAc }, '👥 Eksik günlere personel ata…'), h('button', { type: 'button', class: 'uyari-btn', id: 'yn-kalan-atanamadi', onclick: atanamadiAc }, '⚠️ Kalan eksikleri atanamadı bildir'))) : null,
      kutu(baslik('👤 Görevli personel özeti (kişi bazlı)', rozet(kisiler.size + ' aktif personel', 'bilgi')),
        kisiler.size === 0 ? h('div', { class: 'alt' }, 'Bu göreve henüz personel atanmamış.') : h('div', { class: 'yn-izgara2' }, [...kisiler.values()].map((k) => h('div', { class: 'kart yn-kisi' },
          h('div', { class: 'yn-satir', style: 'justify-content:space-between;flex-wrap:nowrap' }, h('div', { class: 'yn-satir', style: 'flex-wrap:nowrap' }, h('div', { class: 'yn-avatar' }, k.ad.split(' ').map((x) => x[0]).join('').slice(0, 3)), h('div', null, h('strong', null, k.ad), ' ', h('span', { class: 'alt' }, '(#' + k.sicil + ')'), k.gsm ? h('div', { class: 'alt' }, k.gsm) : null)),
            h('div', { style: 'text-align:right' }, rozet(k.gun + ' gün', 'iyi'), h('div', { class: 'alt' }, tr1(k.adam) + ' Adam-Gün'))),
          yon ? h('div', { class: 'yn-satir', style: 'justify-content:flex-end;padding-top:8px;border-top:1px solid var(--cizgi)' }, h('button', { type: 'button', class: 'kucuk', 'aria-label': k.ad + ' takvimi', onclick: () => personelTakvimAc(k.sicil, k.ad) }, '📅 Takvim'), h('button', { type: 'button', class: 'kucuk', 'aria-label': k.ad + ' tüm günlerde ikame', onclick: () => ikameAc(k.sicil, k.ad, k.ilk) }, '🔄 Tüm günlerde ikame et…'), h('button', { type: 'button', class: 'kucuk kotu-btn', 'aria-label': k.ad + ' görevden çıkar', onclick: () => { st.acik = 'cikar'; st.cikar = { sicil: k.sicil, ad: k.ad, tarih: null, zaman: null }; ciz(); } }, '✕ Görevden çıkar')) : null)))),
      kutu(baslik('📅 Gün bazlı kadro ve nokta ikame yönetimi', null, 'Belirli bir gün için personel çıkarabilir veya o günden itibaren yerine başka personel atayabilirsiniz.'),
        h('div', { style: 'overflow-x:auto' }, h('table', { class: 'yn-matris' }, h('thead', null, h('tr', null, ...['Tarih & gün', 'Dilim', 'Kadro', 'Atanan personeller & günlük aksiyonlar', 'Boş kontenjan'].map((x) => h('th', null, x)))),
          h('tbody', null, t.gunler.map((g) => { const ek = Math.max(0, g.kisi - (g.atananlar || []).length);
            return h('tr', null, h('td', { style: 'white-space:nowrap' }, h('strong', null, takvimTarihYaz(g.tarih)), ' ', h('span', { class: 'alt' }, takvimGun(g.tarih))), h('td', null, rozet(atamaTamAd(g.zaman), g.zaman === 'TAM' ? 'bilgi' : 'mor')), h('td', null, h('strong', null, (g.atananlar || []).length + ' / ' + g.kisi)),
              h('td', null, h('div', { class: 'yn-chipler' }, (g.atananlar || []).length ? g.atananlar.map((a) => h('span', { class: 'yn-chip' }, '👤 ' + a.ad,
                yon ? h('button', { type: 'button', class: 'kucuk', title: 'Yalnız bu gün için (ya da bu günden itibaren) yerine başkasını ata', 'aria-label': a.ad + ' ' + takvimTarihYaz(g.tarih) + ' ikame', onclick: () => ikameAc(a.sicil, a.ad, g.tarih, g.tarih) }, 'İkame…') : null,
                yon ? h('button', { type: 'button', class: 'kucuk kotu-btn', title: 'Yalnız bu günden çıkar', 'aria-label': a.ad + ' ' + takvimTarihYaz(g.tarih) + ' çıkar', onclick: () => { st.acik = 'cikar'; st.cikar = { sicil: a.sicil, ad: a.ad, tarih: g.tarih, zaman: g.zaman }; ciz(); } }, 'Çıkar') : null)) : [h('span', { class: 'alt' }, '—')])),
              h('td', { style: 'text-align:right;white-space:nowrap' }, ek > 0 ? (yon && atanabilir ? h('span', { class: 'yn-satir', style: 'justify-content:flex-end' }, h('button', { type: 'button', class: 'kucuk ana', onclick: atamaAc }, '+ Personel ata (' + ek + ')'), h('button', { type: 'button', class: 'kucuk uyari-btn', 'aria-label': takvimTarihYaz(g.tarih) + ' ' + atamaTamAd(g.zaman) + ' atanamadı', onclick: () => atanamadiGun(g) }, '⚠ Atanamadı')) : rozet('Eksik ' + ek, 'uyari')) : rozet('✓ Tam', 'iyi'))); }))))),
    ];
  }

  // ---- Sekme 4: Devir & iptal ----
  function devirTalebiFormu() {
    const neden = alan('Devir açıklaması (isteğe bağlı)');
    return kutu(baslik('🧍‍♂️ Proje sorumlusu devri', rozet('Mevcut: ' + st.t.sorumluAdi, 'bilgi'), 'Proje sorumluluğunu devretmek için yeni sorumluyu seçerek Yönetici onayına talep gönderebilirsiniz.'),
      st.yeniKisi ? h('div', { class: 'yn-satir' }, rozet(st.yeniKisi.ad + ' (' + st.yeniKisi.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { st.yeniKisi = null; ciz(); } }, 'Değiştir')) : talepPersonelAra('Yeni sorumlunun adını yazın…', (p) => { st.yeniKisi = { sicil: p.sicil, ad: p.ad }; ciz(); }),
      h('div', { class: 'yn-alt-sira' }, neden, h('button', { type: 'button', class: 'ana', onclick: () => { if (!st.yeniKisi) { toast('Yeni sorumluyu seçin.', 'kotu'); return; } dene(() => Kopru.cagir('revizeIste', { talepId, yeniSorumlu: st.yeniKisi.sicil, neden: neden.value, __ozet: [['Yeni sorumlu', st.yeniKisi.ad]] }), 'Sorumlu devri talebi Yönetici onayına gönderildi.'); } }, '📤 Sorumlu devri talebi gönder')));
  }
  function devirSekmesi() {
    return [h('div', { class: 'yn-izgara2' }, yon ? devirFormu() : devirTalebiFormu(), h('div', { class: 'yn-tehlike' }, h('div', { class: 'yn-baslik' }, h('h2', { style: 'color:var(--kotu)' }, '⛔ Tehlikeli işlem — görevi iptal et'), rozet('Geri alınamaz', 'kotu')),
      h('p', { class: 'alt', style: 'margin-top:0' }, 'Görevi iptal ettiğinizde tüm gün planı kapatılır, atanmış personellerin görevleri düşürülür ve bilgilendirme e-postası gönderilir. Başlamış görevleri kısaltmak için Süre & Gün Planı › Erken bitir kullanın.'), iptalFormu()))];
  }

  // ---- Sekme 5: Geçmiş & onaylar (fark kartları + zaman tüneli) ----
  function revizeFarklari(x) {
    const t = st.t, d = [];
    if (x.saatBaslangic) d.push(['Çalışma saati', saatNokta(t.saatBaslangic) + ' – ' + saatNokta(t.saatBitis), saatNokta(x.saatBaslangic) + ' – ' + saatNokta(x.saatBitis)]);
    if (x.gorevMetni) d.push(['Görev metni', kisalt(t.gorevMetni, 42), kisalt(x.gorevMetni, 42)]);
    if (x.nitelik) d.push(['Saha notu', kisalt(t.nitelik, 42), kisalt(x.nitelik, 42)]);
    if ((x.gunler || []).length) {
      const a = t.gunler.map((g) => g.tarih).sort(), b = x.gunler.map((g) => g.tarih).sort(), tt = tasimaTarihi(x);
      const ozet = (l) => takvimTarihYaz(l[0]) + ' – ' + takvimTarihYaz(l[l.length - 1]);
      d.push([tt ? 'Görev taşıma' : 'Tarih & gün planı', ozet(a) + ' (' + t.gunler.length + ' gün · ' + t.gunler.reduce((n, g) => n + g.kisi, 0) + ' kişi-gün)', ozet(b) + ' (' + x.gunler.length + ' gün · ' + x.gunler.reduce((n, g) => n + (Number(g.kisi) || 0), 0) + ' kişi-gün)']);
    }
    if (x.yeniSorumlu) d.push(['Proje sorumlusu', t.sorumluAdi, x.yeniSorumlu]);
    return d;
  }
  const DENETIM_AD = { ATAMA: 'Atama', ATAMA_CIKARMA: 'Görevden çıkarma', ATAMA_CIKARMA_GERI_AL: 'Çıkarma geri alındı', ATAMA_IKAME: 'İkame', REVIZE_ISTE: 'Revize istendi', REVIZE_UYGULA: 'Revize uygulandı', SORUMLU_DEVIR: 'Sorumlu devri', TALEP_IPTAL: 'Görev iptali', TALEP_GERI_CEK: 'Talep geri çekildi', TALEP_ERKEN_BITIS: 'Erken bitiş' };
  function denetimKutusu() {
    const d = st.denetim;
    if (!d) return null;
    const ad = (o) => DENETIM_AD[o] || o;
    const tur = h('select', { id: 'yn-denetim-tur', 'aria-label': 'İşlem türü süzgeci' }, h('option', { value: '' }, 'Tüm işlemler'), [...new Set(d.map((x) => x.olay))].sort().map((o) => h('option', { value: o, selected: st.dnTur === o }, ad(o))));
    const q = h('input', { type: 'text', id: 'yn-denetim-ara', placeholder: 'Kullanıcı veya ayrıntıda ara', value: st.dnQ || '', style: 'min-width:220px' });
    const govde = h('tbody'); const sayi = rozet('', 'bilgi');
    const suz = () => d.filter((x) => (!st.dnTur || x.olay === st.dnTur) && (!st.dnQ || (String(x.kullanici || '') + ' ' + String(x.ayrinti || '')).toLocaleLowerCase('tr').includes(st.dnQ.toLocaleLowerCase('tr'))));
    const zaman = (z) => String(z).slice(0, 16).replace('T', ' ');
    const doldur = () => {
      const l = suz(); sayi.textContent = l.length + ' / ' + d.length + ' kayıt';
      govde.replaceChildren(...(l.length ? l.map((x) => h('tr', null, h('td', { style: 'white-space:nowrap' }, zaman(x.zaman)), h('td', null, x.kullanici || ''), h('td', null, ad(x.olay)), h('td', null, x.ayrinti || ''), h('td', null, x.olay === 'ATAMA_CIKARMA' && x.sicil ? (/İkame:/.test(x.ayrinti || '')
              ? h('button', { type: 'button', class: 'kucuk', 'aria-label': 'İkameyi geri al ' + x.sicil, title: 'İkameyi geri al: yerine atanan kişi çıkarılır, eski kişi geri gelir (bugün ve sonrası günler)', onclick: () => dene(() => Kopru.cagir('ikameGeriAl', { talepId, sicil: x.sicil, zaman: x.zamanHam, __ozet: [['Kişi', x.ayrinti || x.sicil]] }), 'İkame geri alındı.') }, '↩ İkameyi geri al')
              : h('button', { type: 'button', class: 'kucuk', 'aria-label': 'Çıkarmayı geri al ' + x.sicil, title: 'Bu çıkarmayı geri al (bugün ve sonrası günler)', onclick: () => dene(() => Kopru.cagir('atamaCikarmaGeriAl', { talepId, sicil: x.sicil, zaman: x.zamanHam, __ozet: [['Kişi', x.ayrinti || x.sicil]] }), 'Çıkarma geri alındı.') }, '↩ Geri al')) : ''))) : [h('tr', null, h('td', { colspan: 5, class: 'alt' }, 'Süzgece uyan kayıt yok.'))]));
    };
    tur.onchange = () => { st.dnTur = tur.value; doldur(); };
    q.oninput = () => { st.dnQ = q.value.trim(); doldur(); };
    const csv = h('button', { type: 'button', id: 'yn-denetim-csv', class: 'kucuk', onclick: async () => {
      const l = suz();
      const metin = [['Zaman', 'İşlemi yapan', 'İşlem', 'Ayrıntı']].concat(l.map((x) => [zaman(x.zaman), x.kullanici || '', ad(x.olay), x.ayrinti || ''])).map((r) => r.map((v) => '"' + String(v).replace(/"/g, '""') + '"').join(';')).join('\r\n');
      if (await dosyaKaydet('Gorev_Denetim_' + (st.t.kod || st.t.id) + '.csv', metin)) toast('CSV kaydedildi (' + l.length + ' kayıt)', 'iyi');
    } }, '📥 CSV');
    doldur();
    return kutu(baslik('🗂 Tam denetim günlüğü (Yönetici)', sayi, 'Bu göreve ait atama, çıkarma, ikame, revize, devir ve iptal işlemlerinin tümü; en yeni üstte.'),
      h('div', { class: 'satir', style: 'margin-bottom:8px;align-items:center' }, tur, q, csv),
      h('div', { class: 'kaydir' }, h('table', { class: 'detay-tablo', id: 'yn-denetim-tablo', style: 'width:100%' }, h('thead', null, h('tr', null, ['Zaman', 'İşlemi yapan', 'İşlem', 'Ayrıntı', ''].map((x) => h('th', { style: 'text-align:left' }, x)))), govde)));
  }
  function gecmisSekmesi() {
    const bek = st.revizeler.filter((x) => x.durum === 'BEKLIYOR');
    const kartlar = bek.map((x) => {
      const ret = st.retId === x.id ? (() => { const n = alan('Ret nedeni (zorunlu)'); return h('div', { class: 'yn-satir', style: 'margin-top:10px;padding-top:10px;border-top:1px solid var(--cizgi)' }, n, h('button', { type: 'button', class: 'kotu-solid kucuk', onclick: () => dene(() => Kopru.cagir('revizeReddet', { id: x.id, neden: n.value, __talepId: talepId }), 'Revize reddedildi.') }, 'Reddi kaydet')); })() : null;
      return h('div', { class: 'yn-revize' }, h('div', { class: 'yn-satir', style: 'justify-content:space-between;margin-bottom:8px' }, h('div', { class: 'yn-satir' }, h('strong', { class: 'mono' }, x.kod), rozet('Onay bekliyor', 'uyari'), h('span', { class: 'alt' }, x.isteyen + ' · ' + String(x.tarih).slice(0, 16).replace('T', ' '))),
        h('div', { class: 'yn-satir' }, yon ? h('button', { type: 'button', class: 'iyi kucuk', onclick: () => onayla(x) }, '✓ Onayla ve uygula') : null, yon ? h('button', { type: 'button', class: 'kotu-btn kucuk', onclick: () => { st.retId = st.retId === x.id ? null : x.id; ciz(); } }, '✕ Reddet…') : null,
          h('button', { type: 'button', class: 'kucuk', onclick: () => dene(() => Kopru.cagir('revizeGeriCek', { id: x.id, __talepId: talepId }), 'Revize geri çekildi.') }, '↩ Talebi geri çek'))),
        h('div', { style: 'display:flex;flex-direction:column;gap:6px;margin-bottom:8px' }, revizeFarklari(x).map((f) => h('div', { class: 'yn-fark' }, h('strong', null, f[0] + ':'), h('span', { class: 'yn-eski' }, f[1]), h('span', null, '→'), h('span', { class: 'yn-yeni' }, f[2])))),
        h('div', { class: 'alt' }, '💬 ', h('strong', null, 'Talep nedeni:'), ' ' + (x.neden || '—')), musaitSatiri(x), yon ? fazlaKutusu(x) : null, ret);
    });
    const ozet = (x) => [x.gorevMetni ? 'görev metni' : null, x.nitelik ? 'saha notu' : null, x.saatBaslangic ? 'saat ' + x.saatBaslangic + '–' + x.saatBitis : null, x.yeniSorumlu ? 'sorumlu devri → ' + x.yeniSorumlu : null, (x.gunler || []).length ? 'tarih & gün planı' : null].filter(Boolean).join(', ');
    const tur = { ONAYLANDI: ['ONAY', 'iyi', 'Revize uygulandı'], REDDEDILDI: ['RET', 'kotu', 'Revize reddedildi'], GERI_CEKILDI: ['İPTAL', 'uyari', 'Revize geri çekildi'], BEKLIYOR: ['REVİZE', 'uyari', 'Revize talebi oluşturuldu'] };
    const olaylar = st.revizeler.map((x) => ({ tarih: String(x.tarih).slice(0, 16).replace('T', ' '), tur: tur[x.durum][0], rozet: tur[x.durum][1], baslik: x.kod + ' · ' + tur[x.durum][2], detay: 'Değişen: ' + (ozet(x) || '—') + (x.neden ? ' · ' + x.neden : '') + (x.retNedeni ? ' · Ret nedeni: ' + x.retNedeni : ''), yapan: x.isteyen }))
      .concat(st.devir.map((d) => ({ tarih: String(d.tarih).slice(0, 16).replace('T', ' '), tur: 'DEVİR', rozet: 'bilgi', baslik: 'Proje sorumlusu devredildi', detay: d.eski + ' → ' + d.yeni + (d.neden ? ' · ' + d.neden : ''), yapan: d.hesap || '' })))
      .sort((a, b) => (a.tarih < b.tarih ? 1 : -1));
    return [kutu(baslik('⏳ Onay bekleyen revize talepleri', rozet(bek.length + ' bekleyen', bek.length ? 'uyari' : 'iyi')), bek.length ? h('div', { style: 'display:flex;flex-direction:column;gap:12px' }, ...kartlar) : h('div', { class: 'alt' }, 'Şu an onay bekleyen revize talebi bulunmuyor.')),
      yon ? denetimKutusu() : null,
      kutu(baslik('🕒 Görev işlem zaman tüneli', rozet(olaylar.length + ' kayıt', 'bilgi'), 'Revize ve sorumlu devri kayıtları. Tüm sistem işlemleri için Denetim Merkezi\'ne bakın.'),
        olaylar.length ? h('div', { class: 'yn-zaman' }, olaylar.map((o) => h('div', { class: 'yn-tl ' + o.rozet }, h('div', { class: 'yn-satir', style: 'justify-content:space-between;margin-bottom:3px' }, h('div', null, rozet(o.tur, o.rozet), ' ', h('strong', null, o.baslik)), h('span', { class: 'alt' }, o.tarih + (o.yapan ? ' · ' + o.yapan : ''))), h('div', { class: 'alt' }, o.detay)))) : h('div', { class: 'alt' }, 'Bu görev için kayıt yok.'))];
  }

  // ---- Görevi Yönet ekranı (Dilim 35, "Görevi Yönet" prototipi): özet şeridi + 5 sekme ----
  const SEKMELER = [['BILGI', '📝 Görev Bilgileri & Konum'], ['SURE', '📅 Süre & Gün Planı'], ['PERSONEL', '👥 Personel Kadrosu & İkame'], ['DEVIR', '🔄 Devir & İptal'], ['GECMIS', '📜 Geçmiş & Onaylar']];
  const ACIK_SEKME = { revize: 'SURE', proje: 'BILGI', erken: 'DEVIR', iptal: 'DEVIR', devir: 'DEVIR', ikame: 'PERSONEL', cikar: 'PERSONEL' };
  st.sekme = ACIK_SEKME[ilkAcik] || (SEKMELER.some((x) => x[0] === ilkAcik) ? ilkAcik : 'BILGI');
  const efor = (t) => t.gunler.reduce((n, g) => n + (Number(g.kisi) || 0) * (g.zaman === 'TAM' ? 1 : 0.5), 0);
  function ozetMetni(t) {
    const tar = t.gunler.map((g) => g.tarih).sort(), kisiler = new Map();
    t.gunler.forEach((g) => (g.atananlar || []).forEach((a) => kisiler.set(a.sicil || a.ad, a)));
    return 'Konu: [Görev Güncelleme] ' + t.kod + ' — ' + t.ana + ' (' + t.konum + ')\n\nSayın İlgililer,\n\n' + t.kod + ' numaralı personel görevlendirmesine ait güncel bilgiler aşağıdadır:\n\n'
      + '• Proje Bağlamı : ' + t.ana + ' › ' + t.alt + ' › ' + t.faaliyet + '\n• Yerleşke / Konum: ' + t.konum + '\n• Tarih Aralığı   : ' + takvimTarihYaz(tar[0]) + ' – ' + takvimTarihYaz(tar[tar.length - 1]) + ' (' + t.gunler.length + ' Gün · ' + analizSayi(efor(t)) + ' Adam-Gün)\n'
      + '• Çalışma Saati   : ' + String(t.saatBaslangic).replace(':', '.') + ' – ' + String(t.saatBitis).replace(':', '.') + '\n• Proje Sorumlusu : ' + t.sorumluAdi + '\n• Görevli Ekip    : ' + ([...kisiler.values()].map((a) => a.ad + (a.gsm ? ' (' + a.gsm + ')' : '')).join(', ') || '—')
      + '\n\nGörev Açıklaması:\n' + (t.gorevMetni || '—') + '\n\nSaha Notu:\n' + (t.nitelik || '—');
  }
  function ozetModal() {
    const metin = ozetMetni(st.t); let kapat = () => {};
    const pre = h('pre', { class: 'onizleme-pre' }, metin);
    kapat = pencereAc('📋 Güncel Görev Bilgilendirme Taslağı (.eml / Pano)', h('div', null, h('div', { class: 'alt', style: 'margin-bottom:6px' }, 'Saha ekibine ve proje sorumlusuna iletilmek üzere hazırlanan güncel görev özeti:'), pre,
      h('div', { class: 'satir', style: 'justify-content:flex-end;margin-top:12px' }, h('button', { type: 'button', onclick: () => kapat() }, 'Kapat'),
        h('button', { type: 'button', onclick: async () => { const eml = 'X-Unsent: 1\r\nContent-Type: text/plain; charset=utf-8\r\n' + metin.replace(/^Konu:/, 'Subject:').replace(/\n/g, '\r\n'); if (await dosyaKaydet(st.t.kod + '_gorev_ozeti.eml', eml)) toast('.eml taslağı kaydedildi.'); } }, '✉ .eml olarak kaydet'),
        h('button', { type: 'button', class: 'ana', onclick: async () => { try { await navigator.clipboard.writeText(metin); } catch (e) { const g = h('textarea'); g.value = metin; document.body.append(g); g.select(); document.execCommand('copy'); g.remove(); } kapat(); toast('Güncel görev bilgilendirme özeti panoya kopyalandı.'); } }, '📋 Panoya Kopyala'))));
  }
  // Aynı ekiple devam talebi: kaynak görevin proje bağlamı, yerleşke, saat ve ekibi korunarak bir sonraki Pazartesi'den başlayan 5 iş günü için TASLAK talep.
  function devamModal() {
    const t = st.t, tar = t.gunler.map((g) => g.tarih).sort(), son = new Date(tar[tar.length - 1] + 'T00:00:00');
    const bas = new Date(son); do { bas.setDate(bas.getDate() + 1); } while (bas.getDay() !== 1);
    const gunler = []; for (let i = 0, d = new Date(bas); gunler.length < 5; i++, d.setDate(d.getDate() + 1)) if (d.getDay() >= 1 && d.getDay() <= 5) gunler.push({ tarih: takvimIso(d), zaman: 'TAM', kisi: Math.max(1, ...t.gunler.map((g) => Number(g.kisi) || 1)) });
    const ekip = new Map(); t.gunler.forEach((g) => (g.atananlar || []).forEach((a) => ekip.set(a.sicil, a.ad)));
    let kapat = () => {};
    const sat = (a, v, c) => h('tr', null, h('td', null, a), h('td', { class: c || '' }, v));
    kapat = pencereAc('📑 Aynı Ekiple Devam Talebi Oluştur', h('div', null, h('p', { class: 'alt' }, 'Mevcut görevin proje bağlamı, yerleşkesi ve ekip önerisi korunarak bir sonraki hafta için yeni bir görev talebi taslağı oluşturulacaktır:'),
      h('table', { class: 'detay-tablo' }, sat('Kaynak Görev:', t.kod, 'mono'), sat('Proje & Yerleşke:', h('strong', null, t.ana + ' › ' + t.alt + ' (' + t.konum + ')')),
        sat('Hedef Dönem:', h('strong', null, takvimTarihYaz(gunler[0].tarih) + ' – ' + takvimTarihYaz(gunler[4].tarih) + ' (5 İş Günü)')), sat('Kopyalanacak Ekip:', ekip.size ? [...ekip.values()].join(', ') : 'Atanmış kişi yok')),
      h('div', { class: 'satir', style: 'justify-content:flex-end;margin-top:12px' }, h('button', { type: 'button', onclick: () => kapat() }, 'Vazgeç'),
        h('button', { type: 'button', class: 'iyi', onclick: async () => {
          try {
            const o = await Kopru.cagir('talepKaydet', { id: null, sorumluSicil: yon ? t.sorumluSicil : null, ana: t.ana, alt: t.alt, faaliyet: t.faaliyet, konum: t.konum, saatBaslangic: t.saatBaslangic, saatBitis: t.saatBitis, gorevMetni: t.gorevMetni || '', nitelik: t.nitelik || '', gunler, oneri: [...ekip.keys()], gonder: false });
            kapat(); toast(o.kod + ' devam talebi taslak olarak oluşturuldu (' + takvimTarihYaz(gunler[0].tarih) + ' – ' + takvimTarihYaz(gunler[4].tarih) + '). Bekleyen Talepler > Bekleyen sekmesinden gönderebilirsiniz.');
          } catch (e) { hata(e); }
        } }, '✓ Devam Talebini Oluştur'))));
  }
  function ciz() {
    if (st.atamaPanel) { kap.replaceChildren(st.atamaPanel); return; }
    const t = st.t, acik = t.durum === 'KISMEN_ATANDI' || t.durum === 'TAMAMEN_ATANDI';
    const tar = t.gunler.map((g) => g.tarih).sort(), cakisma = (st.cakisma ? 1 : 0), bek = st.revizeler.filter((r) => r.durum === 'BEKLIYOR').length;
    const sayac = { SURE: t.gunler.length + ' Gün', PERSONEL: st.ikame ? '1 İkame' : new Set(t.gunler.flatMap((g) => (g.atananlar || []).map((a) => a.sicil))).size + ' Kişi', GECMIS: bek ? bek + ' Bekleyen' : '' };
    const ustSatir = h('div', { class: 'satir-aralik' },
      h('div', { class: 'satir' }, h('button', { type: 'button', onclick: () => geri(false) }, '← Geri dön'), h('span', { style: 'font-size:calc(12.5px * var(--yk,1));color:var(--soluk);font-weight:600' }, 'Görevi Yönet › ', h('strong', { class: 'mono', style: 'color:var(--yazi)' }, t.kod))),
      h('div', { class: 'satir' }, h('button', { type: 'button', onclick: ozetModal }, '📋 Özeti Kopyala / .eml Taslağı'), h('button', { type: 'button', onclick: devamModal }, '📑 Aynı Ekiple Devam Talebi')));
    const serit = h('section', { class: 'ozet-serit', 'aria-label': 'Görev Özet Şeridi' },
      h('div', null, h('div', { class: 'satir' }, h('span', { class: 'mono', style: 'font-size:calc(15px * var(--yk,1));color:var(--vurgu)' }, t.kod), rozet(talepDurumAd(t.durum), talepDurumTur(t.durum)), h('span', { style: 'font-weight:800;font-size:calc(14px * var(--yk,1))' }, t.ana + ' › ' + t.alt + ' › ' + t.faaliyet)),
        h('div', { class: 'ozet-meta-izgara' }, h('span', null, '📍 Yerleşke: ', h('strong', null, t.konum)), h('span', null, '🗓 Tarih: ', h('strong', null, takvimTarihYaz(tar[0]) + ' – ' + takvimTarihYaz(tar[tar.length - 1]) + ' (' + t.gunler.length + ' Gün · ' + analizSayi(efor(t)) + ' Adam-Gün)')),
          h('span', null, '🕣 Saat: ', h('strong', { class: 'mono' }, String(t.saatBaslangic).replace(':', '.') + ' – ' + String(t.saatBitis).replace(':', '.'))), h('span', null, '🧍‍♂️ Proje Sorumlusu: ', h('strong', null, t.sorumluAdi)))),
      h('div', null, yon ? h('span', { class: 'rozet bilgi' }, '⚡ Doğrudan Uygulama Modu (Yönetici)') : h('span', { class: 'rozet uyari' }, '📝 Revize Onay Modu (Onaya Düşer)')));
    const nav = h('nav', { class: 'yonetim-sekmeler', role: 'tablist', 'aria-label': 'Görevi Yönet Sekmeleri' }, SEKMELER.map(([id, ad]) => h('button', { type: 'button', class: 'y-sekme-btn' + (st.sekme === id ? ' sec' : ''), onclick: () => { st.sekme = id; st.rv = null; ciz(); } }, h('span', null, ad), sayac[id] ? h('span', { class: 'sekme-rozet' }, sayac[id]) : null)));
    const yok = h('div', { class: 'mesaj bilgi' }, 'Bu durumdaki talepte işlem yapılamaz.');
    let icerik;
    if (st.sekme === 'BILGI') icerik = acik ? bilgiSekmesi() : [yok];
    else if (st.sekme === 'SURE') icerik = acik ? sureSekmesi() : [yok];
    else if (st.sekme === 'PERSONEL') icerik = acik ? personelSekmesi() : [yok];
    else if (st.sekme === 'DEVIR') icerik = acik ? devirSekmesi() : [yok];
    else icerik = gecmisSekmesi();
    const karar = bek && st.sekme !== 'GECMIS' ? h('section', { class: 'kart', id: 'revizeKararBandi', style: 'border-color:#f59e0b;display:flex;gap:10px;align-items:center;flex-wrap:wrap' }, h('b', null, '⏳ Bu görevde onay bekleyen ' + bek + ' revize talebi var.'), yon ? h('span', { class: 'alt', style: 'flex:1' }, 'Onaylamak ya da reddetmek için "Geçmiş & Onaylar" sekmesini açın.') : h('span', { class: 'alt', style: 'flex:1' }, 'Yönetici kararı bekleniyor.'), h('button', { type: 'button', class: 'ana', onclick: () => { st.sekme = 'GECMIS'; st.rv = null; ciz(); } }, yon ? 'Karar ver (Onayla / Reddet)' : 'Revizeleri gör')) : null;
    const eksik = yon && st.sekme !== 'PERSONEL' && (t.durum === 'KISMEN_ATANDI' || t.durum === 'ONAY_BEKLIYOR') ? eksikSayi(t) : 0;
    const eksikBant = eksik > 0 ? h('section', { class: 'kart', id: 'revizeEksikBandi', style: 'border-color:#f59e0b;display:flex;gap:10px;align-items:center;flex-wrap:wrap' }, h('b', null, '👥 Henüz atanmamış ' + eksik + ' kişi-gün kontenjan var.'), h('span', { class: 'alt', style: 'flex:1' }, 'Revize onaylandıktan sonra boşta kalan ya da henüz atanmamış kontenjana buradan personel atayabilirsiniz.'), h('button', { type: 'button', class: 'ana', id: 'revizePersonelAta', onclick: atamaAc }, 'Personel ata…')) : null;
    kap.replaceChildren(...[ustSatir, serit, karar, eksikBant, nav, ...icerik].filter(Boolean));
  }

  await yukle();
  return kap;
}
