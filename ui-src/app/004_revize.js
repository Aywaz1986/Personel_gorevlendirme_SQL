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

  function gunTablo() {
    const t = st.t;
    return h('div', { style: 'overflow:auto' }, h('table', { style: 'border-collapse:collapse;width:100%' },
      h('thead', null, h('tr', null, ['Tarih', 'Dilim', 'İstenen', 'Atananlar', 'Atanamadı'].map((x) => h('th', { style: 'text-align:left;padding:6px 8px;border-bottom:1px solid var(--cizgi)' }, x)))),
      h('tbody', null, t.gunler.map((g) => h('tr', null,
        h('td', { style: 'padding:6px 8px;border-bottom:1px solid var(--cizgi);white-space:nowrap' }, takvimTarihYaz(g.tarih) + ' ' + takvimGun(g.tarih)),
        h('td', { style: 'padding:6px 8px;border-bottom:1px solid var(--cizgi)' }, atamaTamAd(g.zaman)),
        h('td', { style: 'padding:6px 8px;border-bottom:1px solid var(--cizgi)' }, String(g.kisi)),
        h('td', { style: 'padding:6px 8px;border-bottom:1px solid var(--cizgi)' }, (g.atananlar || []).length ? (g.atananlar || []).map((a) => h('span', { class: 'satir', style: 'display:inline-flex;gap:6px;align-items:center;margin-right:10px' }, a.ad,
          yon ? h('button', { type: 'button', title: 'Bu gün için görevden çıkar', onclick: () => { st.acik = 'cikar'; st.cikar = { sicil: a.sicil, ad: a.ad, tarih: g.tarih, zaman: g.zaman }; ciz(); } }, 'Çıkar') : null,
          yon ? h('button', { type: 'button', title: 'Bu kişinin yerine başkasını ata', onclick: () => { st.acik = 'ikame'; st.ikame = { sicil: a.sicil, ad: a.ad }; st.yeniKisi = null; ciz(); } }, 'İkame…') : null)) : h('span', { style: 'color:var(--soluk)' }, '—')),
        h('td', { style: 'padding:6px 8px;border-bottom:1px solid var(--cizgi)' }, yon && (g.atananlar || []).length < g.kisi && (st.t.durum === 'KISMEN_ATANDI' || st.t.durum === 'ONAY_BEKLIYOR') ? h('button', { type: 'button', class: 'ana', title: 'Bu gün/dilimdeki boş kontenjana personel ata', onclick: atamaAc }, 'Personel ata…') : null, yon && (g.atananlar || []).length < g.kisi ? h('button', { type: 'button', title: 'Bu gün/dilim için personel atanamıyor: talebi reddetmeden bildir', onclick: () => { st.acik = 'atanamadi'; st.sekme = 'PERSONEL'; st.atanamadi = { tarih: g.tarih, zaman: g.zaman, eksik: g.kisi - (g.atananlar || []).length }; ciz(); setTimeout(() => { const f = document.getElementById('atanamadiForm'); if (f) { f.scrollIntoView({ block: 'center' }); const i = f.querySelector('input'); if (i) i.focus(); } }, 50); } }, 'Atanamadı') : h('span', { style: 'color:var(--soluk)' }, '—')))))));
  }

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
    const neden = alan('Neden (isteğe bağlı)');
    async function uygula(karar) {
      if (!st.yeniKisi) { toast('Yeni kişiyi seçin.', 'kotu'); return; }
      let b = '';
      if (bas.value.trim()) { b = talepTarihOku(bas.value); if (!b) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; } }
      try {
        const r = await Kopru.cagir('atamaIkame', { talepId, eski: st.ikame.sicil, yeni: st.yeniKisi.sicil, bastan: b, karar, neden: neden.value, __ozet: [['Eski kişi', st.ikame.ad || st.ikame.sicil], ['Yeni kişi', st.yeniKisi.ad]] });
        toast('İkame yapıldı (' + r.degisen + ' kişi-gün).' + (r.uyari ? ' ' + r.uyari : '')); st.acik = ''; st.ikame = null; st.cakisma = null; st.yeniKisi = null; await yukle();
      } catch (e) { if (e.kod === 'cakisma') { st.cakisma = { mesaj: e.message, devam: () => uygula('CIKAR') }; ciz(); } else hata(e); }
    }
    return h('section', { class: 'kart' }, h('h2', null, 'İkame: ' + st.ikame.ad + ' yerine'),
      h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Bu kişinin bu talepteki, seçilen tarihten itibaren tüm aktif günleri yeni kişiye geçer; eski kişi ve yeni kişi bilgilendirilir.'),
      st.yeniKisi ? h('div', { class: 'satir', style: 'align-items:center' }, rozet(st.yeniKisi.ad + ' (' + st.yeniKisi.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { st.yeniKisi = null; ciz(); } }, 'Değiştir'))
        : talepPersonelAra('Yeni kişinin adını yazın…', (p) => { st.yeniKisi = { sicil: p.sicil, ad: p.ad }; ciz(); }),
      h('div', { class: 'satir', style: 'margin-top:8px' }, bas, neden),
      h('div', { class: 'satir', style: 'margin-top:8px' }, h('button', { class: 'ana', type: 'button', onclick: () => uygula('REDDET') }, 'İkameyi uygula'), h('button', { type: 'button', onclick: () => { st.acik = ''; st.ikame = null; ciz(); } }, 'Vazgeç')));
  }

  function cikarFormu() {
    if (st.acik !== 'cikar' || !st.cikar) return null;
    const c = st.cikar, neden = alan('Çıkarma nedeni (zorunlu)');
    return h('section', { class: 'kart' }, h('h2', null, 'Görevden çıkar: ' + c.ad), h('div', { class: 'alt', style: 'margin-bottom:8px' }, takvimTarihYaz(c.tarih) + ' ' + atamaTamAd(c.zaman) + ' atamasını kaldırır (kişiye ve sorumluya bildirim gider).'),
      h('div', { class: 'satir' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => dene(() => Kopru.cagir('atamaCikar', { talepId, sicil: c.sicil, tarih: c.tarih, zaman: c.zaman, neden: neden.value, __ozet: [['Personel', c.ad]] }), 'Görevden çıkarıldı.') }, 'Çıkar'),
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

  function erkenFormu() {
    const son = h('input', { type: 'text', class: 'metin', placeholder: 'Yeni son gün GG.AA.YYYY', style: 'width:200px', 'aria-label': 'Yeni son gün' }), neden = alan('Neden (zorunlu)');
    return h('section', { class: 'kart' }, h('h2', null, 'Erken bitiş'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Yeni son günden sonraki gün/dilimler ve atamalar kalkar; etkilenen kişilere bildirim gider.'),
      h('div', { class: 'satir' }, son, neden, h('button', { class: 'ana', type: 'button', onclick: () => { const t = talepTarihOku(son.value); if (!t) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; } dene(() => Kopru.cagir('talepErkenBitir', { id: talepId, yeniSon: t, neden: neden.value }), 'Erken bitiş uygulandı.'); } }, 'Uygula'),
        h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  function iptalFormu() {
    const neden = alan('İptal nedeni (zorunlu)');
    return h('section', { class: 'kart' }, h('h2', null, 'Görevi iptal et'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Tüm atamalar kaldırılır, atanan kişilere bildirim gider; talep "İptal" olur. Başlamış görevde "Erken bitiş" kullanın.'),
      h('div', { class: 'satir' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => { dene(() => Kopru.cagir('talepIptal', { id: talepId, neden: neden.value }), 'Görev iptal edildi.', true); } }, 'İptal et'),
        h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  function devirFormu() {
    const neden = alan('Neden (isteğe bağlı)');
    return h('section', { class: 'kart' }, h('h2', null, 'Sorumlu devri'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Şu anki sorumlu: ' + st.t.sorumluAdi + '. Yeni sorumlu ve eski sorumlu bilgilendirilir.'),
      st.yeniKisi ? h('div', { class: 'satir', style: 'align-items:center' }, rozet(st.yeniKisi.ad + ' (' + st.yeniKisi.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { st.yeniKisi = null; ciz(); } }, 'Değiştir'))
        : talepPersonelAra('Yeni sorumlunun adını yazın…', (p) => { st.yeniKisi = { sicil: p.sicil, ad: p.ad }; ciz(); }),
      h('div', { class: 'satir', style: 'margin-top:8px' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => { if (!st.yeniKisi) { toast('Yeni sorumluyu seçin.', 'kotu'); return; } dene(() => Kopru.cagir('sorumluDevret', { talepId, yeniSicil: st.yeniKisi.sicil, neden: neden.value, __ozet: [['Yeni sorumlu', st.yeniKisi.ad]] }), 'Sorumlu devredildi.', true); } }, 'Devret'),
        h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  // Proje bağlamı (Yönetici): Ana › Alt › Faaliyet › Yerleşke yolu; yazılan ad havuzda yoksa oluşturulur, pasif/birleştirilmiş ad reddedilir.
  function projeFormu() {
    if (!st.havuz) { Kopru.cagir('havuzListe', {}).then((l) => { st.havuz = l; ciz(); }).catch(hata); return h('section', { class: 'kart' }, h('div', { class: 'alt' }, 'Proje havuzu yükleniyor…')); }
    if (!st.pr) st.pr = { ana: st.t.ana, alt: st.t.alt, faaliyet: st.t.faaliyet, konum: st.t.konum };
    const pr = st.pr, hv = st.havuz.filter((x) => x.aktif && !x.birlestirildiId);
    const bul = (sev, ust, ad) => hv.find((x) => x.seviye === sev && (x.ustId || 0) === (ust || 0) && x.ad === ad);
    const anaK = bul(1, 0, pr.ana), altK = anaK && bul(2, anaK.id, pr.alt || 'Genel'), fK = altK && bul(3, altK.id, pr.faaliyet);
    const oner = (sev, ust) => hv.filter((x) => x.seviye === sev && (x.ustId || 0) === (ust || 0)).map((x) => x.ad);
    const girdi = (ad, anahtar, liste, kisa) => {
      const id = 'pr-' + anahtar, dl = h('datalist', { id }, liste.map((v) => h('option', { value: v })));
      const i = h('input', { type: 'text', class: 'metin', list: id, value: pr[anahtar] || '', maxlength: '300', style: 'width:100%;box-sizing:border-box', 'aria-label': ad });
      i.addEventListener('change', () => { pr[anahtar] = i.value.trim(); ciz(); });
      i.addEventListener('input', () => { pr[anahtar] = i.value; });
      return h('label', { style: 'display:flex;flex-direction:column;gap:4px;flex:1;min-width:200px' }, h('span', null, ad), i, dl, kisa ? h('span', { class: 'alt' }, kisa) : null);
    };
    const neden = alan('Neden (isteğe bağlı)');
    return h('section', { class: 'kart' }, h('h2', null, 'Proje bağlamını değiştir'),
      h('div', { class: 'alt', style: 'margin-bottom:8px' }, 'Atamalar ve günler korunur; görev yeni yolun altında sayılır, atanan kişilere ve sorumluya bildirim gider. Listede olmayan ad yazarsanız havuzda yeni oluşturulur.'),
      h('div', { class: 'satir' }, girdi('Ana Proje', 'ana', oner(1, 0)), girdi('Alt Proje', 'alt', anaK ? oner(2, anaK.id) : [], 'Boşsa “Genel”'), girdi('Faaliyet', 'faaliyet', altK ? oner(3, altK.id) : []), girdi('Yerleşke', 'konum', fK ? oner(4, fK.id) : [])),
      h('div', { class: 'satir', style: 'margin-top:8px' }, neden, h('button', { class: 'ana', type: 'button', onclick: () => {
        if (!pr.ana.trim() || !pr.faaliyet.trim() || !pr.konum.trim()) { toast('Ana Proje, Faaliyet ve Yerleşke boş olamaz.', 'kotu'); return; }
        dene(() => Kopru.cagir('talepProjeDegistir', { talepId, ana: pr.ana.trim(), alt: (pr.alt || '').trim(), faaliyet: pr.faaliyet.trim(), konum: pr.konum.trim(), neden: neden.value }), 'Proje bağlamı değiştirildi.');
      } }, 'Uygula'), h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç')));
  }

  function revizeFormu(bolum) {
    const t = st.t;
    if (!st.rv) st.rv = { metin: t.gorevMetni || '', nitelik: t.nitelik || '', sb: t.saatBaslangic, sbit: t.saatBitis, son: null, yeniSor: null, neden: '', gunler: t.gunler.map((g) => ({ tarih: g.tarih, zaman: g.zaman, kisi: g.kisi, atanan: (g.atananlar || []).length })) };
    const r = st.rv;
    const metin = h('textarea', { class: 'metin', rows: '3', maxlength: '1000', style: 'width:100%;box-sizing:border-box' }, r.metin);
    const nitelik = h('input', { type: 'text', class: 'metin', maxlength: '1000', value: r.nitelik, style: 'width:100%;box-sizing:border-box', 'aria-label': 'Saha / Operasyon Notu' });
    const sb = h('input', { type: 'text', class: 'metin', value: r.sb, style: 'width:90px', 'aria-label': 'Başlangıç saati' }), sbit = h('input', { type: 'text', class: 'metin', value: r.sbit, style: 'width:90px', 'aria-label': 'Bitiş saati' });
    const neden = alan('Revize nedeni (isteğe bağlı)');
    // Yazılanlar st.rv'de tutulur: ekran yenilenince (tatil listesi, 30 sn'lik yenileme, sorumlu seçimi) forma yazılan değişiklikler kaybolmaz ("Değişiklik yapılmadı" hatasının nedeni).
    neden.value = r.neden || '';
    metin.addEventListener('input', () => { r.metin = metin.value; }); nitelik.addEventListener('input', () => { r.nitelik = nitelik.value; });
    sb.addEventListener('input', () => { r.sb = sb.value; }); sbit.addEventListener('input', () => { r.sbit = sbit.value; }); neden.addEventListener('input', () => { r.neden = neden.value; });
    const sorKutu = r.yeniSor ? h('div', { class: 'satir', style: 'align-items:center' }, rozet(r.yeniSor.ad + ' (' + r.yeniSor.sicil + ')', 'bilgi'), h('button', { type: 'button', onclick: () => { r.yeniSor = null; ciz(); } }, 'Vazgeç'))
      : talepPersonelAra('Sorumluyu devretmek için yeni Proje Sorumlusunun adını yazın (isteğe bağlı)…', (p) => { r.yeniSor = { sicil: p.sicil, ad: p.ad }; ciz(); });
    const kisiler = r.gunler.map((g) => { const i = h('input', { type: 'number', class: 'metin', min: String(Math.max(1, g.atanan)), max: '500', value: String(g.kisi), style: 'width:80px', 'aria-label': takvimTarihYaz(g.tarih) + ' kişi sayısı' }); i.addEventListener('input', () => { g.kisi = Number(i.value) || g.kisi; }); return h('div', { class: 'satir', style: 'align-items:center' }, h('span', { style: 'min-width:190px' }, takvimTarihYaz(g.tarih) + ' ' + takvimGun(g.tarih) + ' · ' + atamaTamAd(g.zaman)), i, h('span', { class: 'alt' }, g.yeni ? '＋ yeni gün' : 'atanan ' + g.atanan),
      // Dilim 74: belirli günleri çıkar (gün atlayarak revize). Atanmış kişi varsa önce görevden çıkarılmalıdır.
      h('button', { type: 'button', class: 'kucuk', 'aria-label': takvimTarihYaz(g.tarih) + ' ' + atamaTamAd(g.zaman) + ' gününü çıkar', disabled: g.atanan > 0 || r.gunler.length < 2, title: g.atanan > 0 ? 'Bu günde atanmış kişi var; önce Personel sekmesinden görevden çıkarın.' : r.gunler.length < 2 ? 'En az bir gün kalmalı (görevin tamamı için iptal kullanın).' : 'Bu günü görevden kaldır', onclick: () => { r.gunler = r.gunler.filter((x) => x !== g); r.tasi = null; r.son = null; ciz(); } }, 'Günü çıkar')); });
    // Dilim 74: aralıkta olmayan / atlanmış bir günü ekle (ör. Pzt-Sal-Cum: Çar-Per atlanır).
    const gunEkleKutu = h('input', { type: 'text', class: 'metin', inputmode: 'numeric', maxlength: '10', placeholder: 'GG.AA.YYYY', style: 'width:120px', 'aria-label': 'Eklenecek gün' });
    gunEkleKutu.addEventListener('input', () => { const x = gunEkleKutu.value.replace(/\D/g, '').slice(0, 8); gunEkleKutu.value = x.length > 4 ? x.slice(0, 2) + '.' + x.slice(2, 4) + '.' + x.slice(4) : x.length > 2 ? x.slice(0, 2) + '.' + x.slice(2) : x; });
    const gunEkleZaman = h('select', { 'aria-label': 'Eklenecek günün zaman dilimi' }, h('option', { value: 'TAM' }, 'Tam gün'), h('option', { value: 'OO' }, 'Öğleden önce'), h('option', { value: 'OS' }, 'Öğleden sonra'));
    const gunEkle = h('div', { class: 'satir', style: 'align-items:center;flex-wrap:wrap' }, h('label', null, 'Gün ekle ', gunEkleKutu), gunEkleZaman, h('button', { type: 'button', id: 'revizeGunEkle', onclick: () => {
      const iso = talepTarihOku(gunEkleKutu.value);
      if (!iso) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; }
      if (r.gunler.some((x) => x.tarih === iso)) { toast('Bu gün zaten planda.', 'kotu'); return; }
      const son = r.gunler[r.gunler.length - 1];
      r.gunler = r.gunler.concat([{ tarih: iso, zaman: gunEkleZaman.value, kisi: son ? son.kisi : 1, atanan: 0, yeni: true }]).sort((x, y) => (x.tarih + x.zaman < y.tarih + y.zaman ? -1 : 1)); r.tasi = null; r.son = null; ciz();
    } }, 'Ekle'), h('span', { class: 'alt' }, 'Aradaki günleri atlayabilirsiniz (örn. Pzt, Sal, Cum). Eklenen günlere görevdeki kişiler uygunsa (izin/rapor/başka görev yoksa) otomatik atanır.'));
    // Süre: yeni son tarih (uzat ya da kısalt). Uzatmada hafta sonu ve tatiller atlanır; kısaltmada sonraki günler çıkar (atanmış kişi varsa Yönetici için "erken bitir" uygulanır).
    if (st.tatil === undefined) { st.tatil = []; izinTatiller().then((l) => { st.tatil = l; ciz(); }).catch(() => {}); }
    const orijSon = t.gunler.map((g) => g.tarih).sort().pop(), ilkGun = t.gunler.map((g) => g.tarih).sort()[0];
    const sonKutu = h('input', { type: 'text', class: 'metin', inputmode: 'numeric', maxlength: '10', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(r.son || orijSon), style: 'width:120px', 'aria-label': 'Yeni son tarih' });
    sonKutu.addEventListener('input', () => { const x = sonKutu.value.replace(/\D/g, '').slice(0, 8); sonKutu.value = x.length > 4 ? x.slice(0, 2) + '.' + x.slice(2, 4) + '.' + x.slice(4) : x.length > 2 ? x.slice(0, 2) + '.' + x.slice(2) : x; });
    sonKutu.addEventListener('change', () => {
      const iso = talepTarihOku(sonKutu.value);
      if (!iso) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; }
      if (iso < ilkGun) { toast('Yeni son tarih görevin ilk gününden önce olamaz; görevi iptal edin.', 'kotu'); return; }
      const eski = new Map(r.gunler.map((g) => [g.tarih + '|' + g.zaman, g]));
      const tutulan = t.gunler.filter((g) => g.tarih <= iso).map((g) => eski.get(g.tarih + '|' + g.zaman) || { tarih: g.tarih, zaman: g.zaman, kisi: g.kisi, atanan: (g.atananlar || []).length });
      let eklenen = [];
      if (iso > orijSon) {
        const bas = takvimIso(new Date(new Date(orijSon + 'T00:00:00').getTime() + 86400000));
        const son = t.gunler.filter((g) => g.tarih === orijSon).pop();
        // Hafta sonu ve tatillerde de görev olabildiğinden uzatmada takvimdeki TÜM günler eklenir (hafta sonu/tatil günleri bilgi satırında belirtilir).
        for (let dd = new Date(bas + 'T00:00:00'); takvimIso(dd) <= iso; dd.setDate(dd.getDate() + 1)) eklenen.push({ tarih: takvimIso(dd), zaman: 'TAM', kisi: son ? son.kisi : 1, atanan: 0, yeni: true });
      }
      r.son = iso; r.tasi = null; r.gunler = tutulan.concat(eklenen); ciz();
    });
    // Dilim 67: görevi başka tarihe taşı (ertele / öne al): tüm günler aynı gün sayısı kadar kayar; "Yeni son tarih" ise yalnız gün ekler/çıkarır.
    const tasiKutu = h('input', { type: 'text', class: 'metin', inputmode: 'numeric', maxlength: '10', placeholder: 'GG.AA.YYYY', value: r.tasi ? takvimTarihYaz(r.tasi) : '', style: 'width:120px', 'aria-label': 'Yeni ilk gün (taşı)' });
    tasiKutu.addEventListener('input', () => { const x = tasiKutu.value.replace(/\D/g, '').slice(0, 8); tasiKutu.value = x.length > 4 ? x.slice(0, 2) + '.' + x.slice(2, 4) + '.' + x.slice(4) : x.length > 2 ? x.slice(0, 2) + '.' + x.slice(2) : x; });
    tasiKutu.addEventListener('change', () => {
      if (!tasiKutu.value.trim()) { r.tasi = null; r.son = null; r.gunler = t.gunler.map((g) => ({ tarih: g.tarih, zaman: g.zaman, kisi: g.kisi, atanan: (g.atananlar || []).length })); ciz(); return; }
      const iso = talepTarihOku(tasiKutu.value);
      if (!iso) { toast('Tarihi GG.AA.YYYY biçiminde yazın.', 'kotu'); return; }
      const fark = Math.round((new Date(iso + 'T00:00:00') - new Date(ilkGun + 'T00:00:00')) / 86400000);
      r.tasi = fark === 0 ? null : iso; r.son = null;
      r.gunler = t.gunler.map((g) => ({ tarih: takvimIso(new Date(new Date(g.tarih + 'T00:00:00').getTime() + fark * 86400000)), zaman: g.zaman, kisi: g.kisi, atanan: fark === 0 ? (g.atananlar || []).length : 0 }));
      ciz();
    });
    const tasiBilgi = r.tasi ? 'Görev ' + takvimTarihYaz(r.tasi) + ' – ' + takvimTarihYaz(takvimIso(new Date(new Date(orijSon + 'T00:00:00').getTime() + Math.round((new Date(r.tasi + 'T00:00:00') - new Date(ilkGun + 'T00:00:00')) / 86400000) * 86400000))) + ' tarihlerine taşınacak; atanan kişiler birlikte kayar (yeni tarihte çakışan kişinin ataması çıkar).' : 'Görevin gününü değiştirmek için yeni ilk günü yazıp Enter\'a basın.';
    const tasiSatiri = h('div', { class: 'satir', style: 'align-items:center;flex-wrap:wrap' }, h('label', null, 'Görevi başka tarihe taşı — yeni ilk gün ', tasiKutu), h('span', { class: 'alt' }, 'Şimdiki: ' + takvimTarihYaz(ilkGun) + (orijSon !== ilkGun ? ' – ' + takvimTarihYaz(orijSon) : '')), h('div', { class: 'alt', style: 'flex-basis:100%' }, tasiBilgi));
    const cikan = t.gunler.filter((g) => r.son && g.tarih > r.son), cikanAtanan = cikan.reduce((n, g) => n + (g.atananlar || []).length, 0);
    const sureBilgi = !r.son || r.son === orijSon ? 'Süreyi değiştirmek için yeni son tarihi yazıp Enter\'a basın.' : r.son > orijSon ? (() => { const y = r.gunler.filter((g) => g.yeni), hs = y.filter((g) => [0, 6].includes(new Date(g.tarih + 'T00:00:00').getDay())).length, tt = y.filter((g) => (st.tatil || []).some((x) => x.zaman === 'TAM' && x.baslangic <= g.tarih && (x.bitis || x.baslangic) >= g.tarih)).length; return '＋ ' + y.length + ' gün eklenecek' + (hs || tt ? ' (' + [hs ? hs + ' hafta sonu' : null, tt ? tt + ' tatil' : null].filter(Boolean).join(', ') + ' günü de göreve dahil edilir)' : '') + '; yeni günlere kişi ataması revize sonrası yapılır.'; })() : '− ' + cikan.length + ' gün çıkarılacak' + (cikanAtanan ? ' · bu günlerde ' + cikanAtanan + ' atama var: ' + (yon ? 'uygulandığında atanmış kişiler görevden çıkarılır (erken bitir).' : 'önce kişilerin görevden çıkarılması gerekir.') : '.');
    const sureSatiri = h('div', { class: 'satir', style: 'align-items:center;flex-wrap:wrap' }, h('label', null, 'Yeni son tarih ', sonKutu), h('span', { class: 'alt' }, 'Şimdiki: ' + takvimTarihYaz(orijSon)), h('div', { class: 'alt', style: 'flex-basis:100%' }, sureBilgi));
    const bilgiAlan = [h('label', null, 'Görev metni'), metin, h('label', null, 'Saha / Operasyon Notu'), nitelik, h('div', { class: 'satir' }, h('label', null, 'Saat ', sb), h('label', null, '– ', sbit)), h('label', null, 'Proje sorumlusu devri (şu anki: ' + (t.sorumluAdi || '—') + ')'), sorKutu];
    const sureAlan = [tasiSatiri, h('label', null, 'Süre (uzat / kısalt)'), sureSatiri, h('label', null, 'Gün planı ve gün başına kişi sayısı'), ...kisiler, gunEkle];
    const baslik = bolum === 'bilgi' ? 'Görev metni, saat ve saha notu' : bolum === 'sure' ? 'Süre uzatma, kısaltma ve günlük kişi planı' : (yon ? 'Revize (doğrudan uygulanır)' : 'Revize iste');
    return h('section', { class: 'kart' }, h('h2', null, baslik),
      h('div', { class: 'alt', style: 'margin-bottom:8px' }, (yon ? 'Değişiklik hemen uygulanır.' : 'Değişiklik Yönetici onayından sonra uygulanır.') + ' Atanmış kişiden az kişi sayısı yazılamaz; önce kişiyi çıkarın. Süre uzatma/kısaltma da buradan yapılır.'),
      h('div', { style: 'display:flex;flex-direction:column;gap:10px' }, ...(bolum === 'bilgi' ? bilgiAlan : bolum === 'sure' ? sureAlan : [...bilgiAlan, ...sureAlan]), neden,
        h('div', { class: 'satir' }, h('button', { class: 'ana', type: 'button', onclick: () => {
          const gonder = { talepId, neden: neden.value };
          if (r.yeniSor) gonder.yeniSorumlu = r.yeniSor.sicil;
          if (metin.value.trim() !== (t.gorevMetni || '')) gonder.gorevMetni = metin.value;
          if (nitelik.value.trim() !== (t.nitelik || '')) gonder.nitelik = nitelik.value;
          if (sb.value.trim() !== t.saatBaslangic || sbit.value.trim() !== t.saatBitis) { gonder.saatBaslangic = sb.value.trim(); gonder.saatBitis = sbit.value.trim(); }
          const gunDegisti = r.gunler.length !== t.gunler.length || r.gunler.some((g, i) => g.tarih !== t.gunler[i].tarih || g.zaman !== t.gunler[i].zaman || g.kisi !== t.gunler[i].kisi);
          const kisalt = r.son && r.son < orijSon && cikanAtanan > 0;
          if (kisalt) {
            if (!yon) { toast('Kısaltılan günlerde atanmış kişi var; önce kişileri görevden çıkarın.', 'kotu'); return; }
                        const diger = Object.keys(gonder).length > 2;
            dene(async () => { await Kopru.cagir('talepErkenBitir', { id: talepId, yeniSon: r.son, neden: neden.value, __ozet: [['Kaldırılacak atama', cikanAtanan + ' (kişilere bildirim gider)']] }); if (diger) await Kopru.cagir('revizeIste', { ...gonder, __onaysiz: true }); }, 'Görev ' + takvimTarihYaz(r.son) + ' tarihinde bitirildi.');
            return;
          }
          if (gunDegisti) gonder.gunler = r.gunler.map((g) => ({ tarih: g.tarih, zaman: g.zaman, kisi: g.kisi }));
          if (Object.keys(gonder).length === 2) { toast('Değişen bir alan yok.', 'kotu'); return; }
          dene(() => Kopru.cagir('revizeIste', { ...gonder, __tasi: !!r.tasi, __ozet: r.yeniSor ? [['Yeni sorumlu', r.yeniSor.ad]] : [] }), yon ? 'Revize uygulandı.' : 'Revize isteği gönderildi; Yönetici onayı bekleniyor.');
        } }, yon ? 'Revizeyi uygula' : 'Revize iste'), h('button', { type: 'button', onclick: () => vazgec() }, 'Vazgeç'))));
  }

  // Bekleyen revizenin gün listesi mevcut günlerin saf kaydırması ise yeni ilk günü döndürür (Dilim 67).
  function tasimaTarihi(x) {
    if (x.durum !== 'BEKLIYOR' || !st.t) return null;
    const a = (x.gunler || []).map((g) => g.tarih).sort(), b = st.t.gunler.map((g) => g.tarih).sort();
    if (!a.length || a.length !== b.length) return null;
    const d = Math.round((new Date(a[0] + 'T00:00:00') - new Date(b[0] + 'T00:00:00')) / 86400000);
    return d && a.every((v, i) => Math.round((new Date(v + 'T00:00:00') - new Date(b[i] + 'T00:00:00')) / 86400000) === d) ? a[0] : null;
  }
  function revizeListesi() {
    if (!st.revizeler.length) return null;
    const ozet = (x) => [x.gorevMetni ? 'metin' : null, x.nitelik ? 'saha notu' : null, x.saatBaslangic ? 'saat ' + x.saatBaslangic + '–' + x.saatBitis : null, x.yeniSorumlu ? 'sorumlu devri → ' + x.yeniSorumlu : null, (x.gunler || []).length ? (tasimaTarihi(x) ? 'görev taşıma → ' + takvimTarihYaz(tasimaTarihi(x)) : 'gün/kişi sayısı') : null].filter(Boolean).join(', ');
    return h('section', { style: 'display:flex;flex-direction:column;gap:8px' }, h('h2', { style: 'margin:0' }, 'Revizeler'),
      st.revizeler.map((x) => {
        const ret = st.retId === x.id ? (() => { const n = alan('Ret nedeni (zorunlu)'); return h('div', { class: 'satir', style: 'margin-top:6px' }, n, h('button', { type: 'button', onclick: () => dene(() => Kopru.cagir('revizeReddet', { id: x.id, neden: n.value, __talepId: talepId }), 'Revize reddedildi.') }, 'Reddi kaydet')); })() : null;
        return h('div', { class: 'kart', style: 'padding:10px 12px' }, h('div', { class: 'satir', style: 'align-items:center' }, h('b', null, x.kod), rozet(revizeDurumAd(x.durum), revizeDurumTur(x.durum)), h('span', { class: 'alt' }, x.isteyen + ' · ' + String(x.tarih).slice(0, 16).replace('T', ' ')), h('span', { style: 'flex:1' }),
          x.durum === 'BEKLIYOR' && yon ? h('button', { class: 'ana', type: 'button', onclick: () => onayla(x) }, 'Onayla') : null,
          x.durum === 'BEKLIYOR' && yon ? h('button', { type: 'button', onclick: () => { st.retId = st.retId === x.id ? null : x.id; ciz(); } }, 'Reddet…') : null,
          x.durum === 'BEKLIYOR' ? h('button', { type: 'button', onclick: () => dene(() => Kopru.cagir('revizeGeriCek', { id: x.id, __talepId: talepId }), 'Revize geri çekildi.') }, 'Geri çek') : null),
          h('div', { class: 'alt', style: 'margin-top:4px' }, 'Değişen: ' + (ozet(x) || '—') + (x.neden ? ' · ' + x.neden : '')),
          x.retNedeni ? h('div', { class: 'alt', style: 'color:var(--kotu,#b00020)' }, 'Ret nedeni: ' + x.retNedeni) : null, x.durum === 'BEKLIYOR' ? musaitSatiri(x) : null, x.durum === 'BEKLIYOR' && yon ? fazlaKutusu(x) : null, ret);
      }));
  }

  // ---- Görevi Yönet ekranı (Dilim 35, "Görevi Yönet" prototipi): özet şeridi + 5 sekme ----
  const SEKMELER = [['BILGI', '📝 Görev Bilgileri & Konum'], ['SURE', '📅 Süre & Gün Planı'], ['PERSONEL', '👥 Personel Kadrosu & İkame'], ['DEVIR', '🔄 Devir, Erken Bitirme & İptal'], ['GECMIS', '📜 Geçmiş & Onaylar']];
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
    if (st.sekme === 'BILGI') icerik = acik ? [yon ? projeFormu() : null, revizeFormu('bilgi')] : [yok];
    else if (st.sekme === 'SURE') icerik = acik ? [revizeFormu('sure'), h('section', { class: 'kart' }, h('h2', null, 'Günlük dilim planı'), gunTablo())] : [h('section', { class: 'kart' }, gunTablo()), yok];
    else if (st.sekme === 'PERSONEL') icerik = [cakismaKutusu(), ikameFormu(), cikarFormu(), atanamadiFormu(), h('section', { class: 'kart' }, h('h2', null, 'Görevli personel kadrosu & ikame yönetimi'), h('div', { class: 'alt', style: 'margin-bottom:8px' }, yon ? 'Bir kişiyi o gün için görevden çıkarabilir ya da yerine başkasını atayabilirsiniz (ikame).' : 'Personel değişiklikleri Yönetici tarafından yapılır.'), gunTablo())];
    else if (st.sekme === 'DEVIR') icerik = acik ? [yon ? devirFormu() : null, erkenFormu(), h('div', { class: 'tehlike-kutu' }, h('div', { style: 'font-weight:800;color:var(--kotu);margin-bottom:6px' }, '⛔ Tehlikeli İşlem — Görevi İptal Et'), iptalFormu())] : [yok];
    else icerik = [revizeListesi(), st.devir.length ? h('section', { class: 'kart' }, h('h2', null, 'Sorumlu devir geçmişi'), st.devir.map((d) => h('div', { class: 'alt' }, String(d.tarih).slice(0, 16).replace('T', ' ') + ' · ' + d.eski + ' → ' + d.yeni + (d.neden ? ' · ' + d.neden : '')))) : null];
    const karar = bek && st.sekme !== 'GECMIS' ? h('section', { class: 'kart', id: 'revizeKararBandi', style: 'border-color:#f59e0b;display:flex;gap:10px;align-items:center;flex-wrap:wrap' }, h('b', null, '⏳ Bu görevde onay bekleyen ' + bek + ' revize talebi var.'), yon ? h('span', { class: 'alt', style: 'flex:1' }, 'Onaylamak ya da reddetmek için "Geçmiş & Onaylar" sekmesini açın.') : h('span', { class: 'alt', style: 'flex:1' }, 'Yönetici kararı bekleniyor.'), h('button', { type: 'button', class: 'ana', onclick: () => { st.sekme = 'GECMIS'; st.rv = null; ciz(); } }, yon ? 'Karar ver (Onayla / Reddet)' : 'Revizeleri gör')) : null;
    const eksik = yon && (t.durum === 'KISMEN_ATANDI' || t.durum === 'ONAY_BEKLIYOR') ? eksikSayi(t) : 0;
    const eksikBant = eksik > 0 ? h('section', { class: 'kart', id: 'revizeEksikBandi', style: 'border-color:#f59e0b;display:flex;gap:10px;align-items:center;flex-wrap:wrap' }, h('b', null, '👥 Henüz atanmamış ' + eksik + ' kişi-gün kontenjan var.'), h('span', { class: 'alt', style: 'flex:1' }, 'Revize onaylandıktan sonra boşta kalan ya da henüz atanmamış kontenjana buradan personel atayabilirsiniz.'), h('button', { type: 'button', class: 'ana', id: 'revizePersonelAta', onclick: atamaAc }, 'Personel ata…')) : null;
    kap.replaceChildren(...[ustSatir, serit, karar, eksikBant, nav, ...icerik].filter(Boolean));
  }

  await yukle();
  return kap;
}
