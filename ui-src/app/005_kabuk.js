// Kabuk (Dilim 14, yeni tasarım): iki katmanlı koyu üst çubuk, yetkiye göre rol düğmeleri, KPI kartları, sekme şeridi, alt bilgi.
const SAYFALAR = {
  YONETICI: [['talep', 'Bekleyen Talepler', talepSayfa], ['matris', 'Haftalık Özet', matrisSayfa],
    ['analiz', 'Ana Proje & Personel Analizi', analizSayfa], ['planlama', 'Kadro Tahmini & Yük', planlamaSayfa], ['havuz', 'Proje Havuzu', havuzSekmesi], ['takvim', 'Akademik Takvim', takvimSekmesi], ['yetki', 'Kullanıcı Yetki', yetkiSayfa], ['ayarlar', 'Ayarlar', ayarlarSayfa]],
  SORUMLU: [['talep', 'Yeni Görev Talebi & Aktif Taleplerim', talepSayfa], ['matris', 'Haftalık Özet', matrisSayfa], ['analiz', 'Ana Proje & Personel Analizi', analizSayfa], ['izin', 'İzin / Rapor Bilgisi', izinBilgiSayfa], ['takvim', 'Akademik Takvim', takvimSekmesi], ['ayarlar', 'Ayarlar', ayarlarSayfa]],
  SAHA: [['gorevim', 'Görevlerim, İzin Talebi & Rapor Beyanı', izinRaporSayfa], ['matris', 'Haftalık Özet', matrisSayfa], ['takvim', 'Akademik Takvim', takvimSekmesi], ['ayarlar', 'Ayarlar', ayarlarSayfa]],
};
const MENU_SIMGE = { talep: '📥', gorevim: '📋', matris: '🗓️', analiz: '📊', planlama: '🔮', havuz: '🗂️', takvim: '🎓', yetki: '🔐' };
const ROL_DUGME = { YONETICI: 'Merkez Yönetici Paneli', SORUMLU: 'Proje Sorumlusu Talep Arayüzü', SAHA: 'Saha Personeli İzleme & Beyan' };
const SAYFA_BASLIK = {
  YONETICI: ['Merkez Yönetici ve Atama Paneli', 'Kesin manuel onay ilkesi • Eşzamanlı ÖÖ/ÖS zaman dilimi kilidi ve vekalet yönetimi'],
  SORUMLU: ['Proje Sorumlusu Görev Talep ve Takip Arayüzü', 'Hiyerarşik proje talebi, geçmiş görev kopyalama, erken bitiş ve sorumlu devri yönetimi'],
};

// Boşta kalma zaman aşımı (Dilim 33): Sorumlu ve Saha rollerinde 20 dk işlem olmazsa uygulama kapanır (açık unutulmasına karşı).
// Yönetici yetkisi olan kişi muaftır. 19. dakikada uyarı bandı çıkar; fare/klavye/dokunma hareketi sayacı sıfırlar.
const BOSTA_SINIR_DK = 20;
function bostaIzleBaslat() {
  if (S.bostaIzleme) return;
  S.bostaIzleme = true;
  let son = Date.now(), uyari = null;
  const sifirla = () => { son = Date.now(); if (uyari) { uyari.remove(); uyari = null; } };
  for (const o of ['mousedown', 'keydown', 'wheel', 'touchstart', 'click']) document.addEventListener(o, sifirla, true);
  let hareket = 0; document.addEventListener('mousemove', () => { const t = Date.now(); if (t - hareket > 2000) { hareket = t; sifirla(); } }, true);
  setInterval(async () => {
    const k = S.kimlik;
    if (!k || !k.kayitli || (k.gorunumler || []).includes('YONETICI')) return;
    const gecen = Date.now() - son, sinir = BOSTA_SINIR_DK * 60000;
    if (gecen >= sinir) {
      document.body.replaceChildren(h('div', { class: 'tam' }, h('div', { class: 'kutu' }, h('h1', { style: 'font-size:calc(20px * var(--yk,1));margin:0' }, 'Oturum zaman aşımı'), h('p', { style: 'margin:0' }, BOSTA_SINIR_DK + ' dakika işlem yapılmadığı için uygulama kapatılıyor.'))));
      try { await olayGonder(); await Kopru.cagir('uygulamaKapat', { neden: 'zamanAsimi' }); } catch (e) { /* kapanmazsa pencere açık kalır; veri gösterilmez */ }
    } else if (gecen >= sinir - 60000 && !uyari) {
      uyari = h('div', { class: 'toast uyari', role: 'alert', style: 'position:fixed;left:50%;bottom:24px;transform:translateX(-50%);z-index:99999' }, 'Uzun süredir işlem yapılmadı: uygulama 1 dakika içinde kapanacak. Devam etmek için fareyi oynatın ya da bir tuşa basın.');
      document.body.append(uyari);
    }
  }, 15000);
}

async function kabukCiz() {
  bostaIzleBaslat();
  olayIzleBaslat();
  postaIzleBaslat();
  const k = S.kimlik;
  { const eb = document.getElementById('bglPen'); if (eb && eb.parentNode !== document.body) document.body.append(eb); }   // sol menüden çıkar: goster() eski menüyü siler (Dilim 57)
  if (!document.getElementById('bglPen')) baglantiPenceresi();
  const gl = k.gorunumler;
  const sayfalar = SAYFALAR[S.gorunum];
  if (S.gorunum === 'YONETICI' && S.sayfa === 'izin') { S.sayfa = 'talep'; S.talepSekme = 'IZIN'; }   // İzin Onayları, Bekleyen Talepler içinde alt sekme
  if (!S.sayfa || !sayfalar.some((x) => x[0] === S.sayfa)) S.sayfa = sayfalar[0][0];
  const icerik = h('div', { class: 'icerik' });
  const rozetler = {};
  const kpiKutu = h('div', { class: 'kpiler', hidden: true });
  const sekmeler = h('nav', { class: 'sekmeler', 'aria-label': 'Ana menü' });
  for (const [id, ad] of sayfalar) {
    if (id === 'ayarlar') continue;   // Ayarlar sekme değil; Yenile düğmesinin yanındaki ⚙ düğmesiyle açılır
    const r = h('span', { class: 'sayac', hidden: true });
    rozetler[id] = r;
    sekmeler.append(h('button', { class: id === S.sayfa ? 'secili' : '', title: ad, onclick: () => { S.sayfa = id; kabukCiz(); } }, h('span', { class: 'mik', 'aria-hidden': 'true' }, MENU_SIMGE[id] || '•'), h('span', { class: 'mad' }, ad), r));
  }
  const solMenu = gorunumOku().menu === 'sol';
  const kpiKart = (t, ad, n, cip, ek) => h('div', { class: 'kpi ' + t + (ek || '') }, h('div', { class: 'ad' }, ad), h('div', { class: 'alt2' }, h('div', { class: 'n' }, n), h('span', { class: 'cp' }, cip)));
  // Sayaçlar (30 sn): Yönetici → KPI kartları + sekme rozetleri; Sorumlu → Talepler; Saha → Görevlerim (okunmamış bildirim).
  async function sayacYukle() {
    try {
      const c = await Kopru.cagir('sayaclar', {});
      S.sonYenileme = Date.now();
      const topla = (...a) => a.reduce((t, x) => t + (Number(x) || 0), 0);
      const yon = S.gorunum === 'YONETICI';
      const ver = { talep: yon ? topla(c.bekleyenTalep, c.revizeBekleyen, c.ikameUyari, c.izinOnay, c.raporOnay) : topla(c.onaylanan, c.reddedilen, c.revizeBekleyen, c.ikameUyari), izin: yon ? topla(c.izinOnay, c.raporOnay) : 0, revize: topla(c.revizeBekleyen, c.ikameUyari), gorevim: topla(c.bildirim) };
      const ipucu = { talep: yon ? 'Bekleyen talep ' + (c.bekleyenTalep || 0) : 'Onaylanan ' + (c.onaylanan || 0) + ' · reddedilen ' + (c.reddedilen || 0) + ' · revize bekleyen ' + (c.revizeBekleyen || 0) + ' · ikame ihtiyacı ' + (c.ikameUyari || 0),
        izin: 'Onay bekleyen izin ' + (c.izinOnay || 0) + ' · rapor ' + (c.raporOnay || 0), revize: 'Revize ' + (c.revizeBekleyen || 0) + ' · ikame uyarısı ' + (c.ikameUyari || 0), gorevim: 'Okunmamış bildirim ' + (c.bildirim || 0) };
      const renk = { talep: '', izin: 'sari', revize: 'kirmizi', gorevim: '' };
      for (const id of Object.keys(rozetler)) { const n = ver[id] || 0; rozetler[id].hidden = n === 0; rozetler[id].textContent = String(n); rozetler[id].title = ipucu[id] || ''; rozetler[id].className = 'sayac ' + (renk[id] || ''); }
      if (yon) {
        kpiKutu.hidden = false;
        kpiKutu.replaceChildren(kpiKart('t1', 'Bekleyen Talepler', c.bekleyenTalep || 0, 'Onay / Kısmi'), kpiKart('t2', 'İzin / Rapor Onayları', (c.izinOnay || 0) + (c.raporOnay || 0), 'İzin ' + (c.izinOnay || 0) + ' · Rapor ' + (c.raporOnay || 0), c.raporOnay > 0 ? ' acil' : ''), kpiKart('t3', 'Revize Talepleri', c.revizeBekleyen || 0, 'Süre / Kişi'),
          kpiKart('t4', 'Rapor Kaynaklı İkame', c.ikameUyari || 0, 'Acil İkame', c.ikameUyari > 0 ? ' acil' : ''),
          kpiKart('t5', 'Aktif Sahadaki Personel', h('span', null, String(c.sahadaBugun || 0), ' ', h('small', null, '/ ' + (c.sahaToplam || 0))), 'Bugün Sahada'));
        // Dilim 80/86: başlamasına 5 gün kalıp kadrosu eksik görevler
        try {
          const ek = await Kopru.cagir('eksikKontenjan', { gun: 5 });
          if (ek.length) {
            const k = kpiKart('t3', 'Eksik Kadro', ek.length, 'Önümüzdeki 5 gün · aç', ' acil');
            Object.assign(k, { id: 'kpi-eksik-kadro', title: ek.slice(0, 5).map((x) => x.kod + ' ' + x.sorumlu + ' (' + x.eksikKisiGun + ' kişi-gün)').join('\n'), tabIndex: 0 }); k.setAttribute('role', 'button'); k.style.cursor = 'pointer';
            const git = () => { S.sayfa = 'talep'; S.eksikKadro = ek.map((x) => x.talepId); kabukCiz(); };
            k.onclick = git; k.onkeydown = (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); git(); } };
            kpiKutu.append(k);
          }
        } catch (e) { /* uyarı kartı bilgi amaçlıdır */ }
        // Dilim 79: herhangi bir göndericinin gönderilemeyen e-postası varsa Yönetici ana ekranda görür (posta izleme yalnız kişinin kendi postasını izler).
        try {
          const eo = await Kopru.cagir('epostaOzet');
          if (Number(eo.toplamHata) > 0) {
            const k = kpiKart('t4', 'E-posta Hatası', eo.toplamHata, 'Gönderilemeyen · aç', ' acil');
            Object.assign(k, { id: 'kpi-eposta-hata', title: 'E-posta ayarlarını ve hatalı postaları aç', tabIndex: 0 }); k.setAttribute('role', 'button'); k.style.cursor = 'pointer';
            const git = () => { S.sayfa = 'ayarlar'; S.ayarSekme = 'eposta'; kabukCiz(); };
            k.onclick = git; k.onkeydown = (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); git(); } };
            kpiKutu.append(k);
          }
        } catch (e) { /* e-posta özeti okunamazsa kart gösterilmez */ }
      }
    } catch (e) { /* sayaç yüklenemezse menü yine çalışır */ }
  }
  S.sayacYukle = sayacYukle;
  // Açık pencere (modal) ya da yazılmakta olan alan varken arka plan yenilemesi yapılmaz.
  const mesgul = () => {
    if (document.querySelector('.perde, .modal-backdrop.open')) return true;
    const a = document.activeElement;
    return !!(a && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) && icerik.contains(a));
  };
  // Yetki/rol/kimlik yeniden okunur (yönetici yetkisi, saha/sorumlu rolü, istisna, bölüm eşleştirmesi, kadro). Değişiklik varsa kabuk yeniden kurulur; uygulamayı kapatıp açmak gerekmez.
  async function kimlikYenile() {
    try {
      const y = await Kopru.cagir('ben', { tercih: S.gorunum || tercihOku() });
      const imza = (x) => JSON.stringify([x.kayitli, x.gorunumler, x.yonetici, x.sorumlu, x.saha, x.sicilNo, x.adiSoyadi, x.bolum, x.hesap]);
      if (imza(y) === imza(S.kimlik)) return false;
      S.kimlik = y;
      if (!y.kayitli) { yetkisizSayfa(y); return true; }
      if (!(y.gorunumler || []).includes(S.gorunum)) { S.gorunum = y.varsayilan; S.sayfa = null; }
      await kabukCiz();
      return true;
    } catch (e) { return false; }   // okunamazsa mevcut yetkiyle devam; sunucu zaten her komutta yetkiyi yeniden denetler
  }
  async function elleYenile() {   // Yenile = tüm program: önbellekler, kimlik/yetki, sayaçlar/KPI, bildirimler ve etkin sayfa baştan kurulur (kısmi yenileme işlem kontrolünü eksik bırakıyordu)
    if (S.onayAcik) return;
    for (const a of Object.keys(talepRolOnbellek)) delete talepRolOnbellek[a];
    S.filtreGeri = S.sayfa === 'talep' ? S.talepFiltre : null;   // Bekleyen Talepler'de seçili sekme (Revize, İzin, Kapalı…) yenilemeyle kaybolmasın
    try { if (await kimlikYenile()) { toast('Yetki ve rol değişiklikleri uygulandı.'); return; } } catch (e) { /* kimlik okunamazsa tam yenilemeye devam */ }
    if (S.sayfa !== 'talep' && S.yenile) {   // diğer sayfalar (matris, analiz, izin…): kendi tam yenilemeleri; hafta/filtre konumu korunur
      try { await sayacYukle(); await S.yenile(); } catch (e) { hata(e); return; }
    } else {
      try { await kabukCiz(); } catch (e) { hata(e); return; }
    }
    toast('Tüm program yenilendi.');
  }
  const sayacEl = h('b', null, '10 sn');
  S.sonYenileme = Date.now();
  const ortam = S.surum && S.surum.ortam;
  const camSinif = () => (document.documentElement.getAttribute('data-cam') === '1' ? ' cam' : '');
  const ust1 = h('div', { class: 'ust1' + camSinif() },
    h('div', { class: 'g' }, h('span', { class: 'yesil' }, h('span', { class: 'nokta' }), 'SQL Server: Aktif' + (S.surum && S.surum.uygulama ? ' (v' + S.surum.uygulama + ')' : '')), h('span', null, '|'),
      h('span', null, 'Windows Oturumu: ', h('b', null, k.hesap + (k.adiSoyadi ? ' (' + k.adiSoyadi + ')' : ''))),
      ortam ? h('span', { class: 'cip', style: ortam === 'CANLI' ? 'background:#7f1d1d;color:#fff' : '' }, ortam) : null,
      gl.length > 1 ? h('span', { class: 'cip' }, 'Kurulumsuz Merkezi Ağ İstemcisi • Çoklu Rol Yetkili') : h('span', { class: 'cip' }, 'Kurulumsuz Merkezi Ağ İstemcisi')),
    h('div', { class: 'g' }, h('span', { class: 'say', title: 'Değişiklik olup olmadığına 10 saniyede bir hafifçe bakılır; değişmişse ekran kendiliğinden yenilenir' }, 'Oto-Yenileme: ', sayacEl),
      h('button', { class: 'yen', onclick: elleYenile, title: 'Verileri şimdi yenile' }, '⟳ Yenile'),
      h('button', { class: 'yen' + (S.sayfa === 'ayarlar' ? ' secili' : ''), title: 'Ayarlar (görünüm, yazı, kadro, sistem)', 'aria-label': 'Ayarlar', onclick: () => { S.sayfa = 'ayarlar'; kabukCiz(); } }, '⚙ Ayarlar')));
  // Yetkisi olmayan rollere ait düğmeler hiç gösterilmez; yalnızca kişinin rolleri listelenir.
  const rolDugmeleri = h('div', { class: 'rolsec' }, h('span', { class: 'et' }, gl.length > 1 ? 'Görünüm geçişi:' : 'Görünüm:'),
    gl.filter((g) => ROL_DUGME[g]).map((g) => h('button', { class: g === S.gorunum ? 'secili' : '', title: ROLAD[g], onclick: () => { if (g === S.gorunum) return; S.gorunum = g; S.sayfa = null; tercihYaz(g); kabukCiz(); } }, ROL_DUGME[g])));
  const ust2 = h('div', { class: 'ust2' + camSinif() },
    h('div', { class: 'marka' }, logoKutusu(), h('div', null, h('h1', null, 'Merkezi Personel Görevlendirme, Talep ve İzleme Sistemi'),
      h('p', { class: 'alt' }, 'Özlük Entegreli Operasyon Planlama • Tam Gün (1.0) / ÖÖ (0.5) / ÖS (0.5) Zaman Dilimi Motoru'))), rolDugmeleri);

  // Sayfa başlığı: Yönetici/Sorumlu için başlık bloğu; Saha için kimlik şeridi.
  let baslik = null;
  if (SAYFA_BASLIK[S.gorunum]) {
    const [t, a] = SAYFA_BASLIK[S.gorunum];
    baslik = h('div', { class: 'sayfabas' }, h('div', null, h('h1', null, t), h('p', { class: 'alt' }, a)),
      S.gorunum === 'YONETICI' ? h('div', { class: 'gorunum' }, h('button', { class: 'ana', 'aria-haspopup': 'true', style: 'background:var(--nav);border-color:var(--baslik);border-radius:10px;padding:10px 18px;font-weight:600', onclick: (ev) => {
        const var_ = ev.currentTarget.parentNode.querySelector('.acilir'); if (var_) { var_.remove(); return; }
        const git = (sayfa, acilis) => { S.sayfa = sayfa; S.acilis = acilis || null; kabukCiz(); };
        ev.currentTarget.parentNode.append(h('div', { class: 'acilir' },
          h('button', { onclick: () => git('talep', 'yeniTalep') }, 'Görev talebi gir (vekâleten)'), h('button', { onclick: () => git('izin', 'izin') }, 'İzin girişi (vekâleten)'), h('button', { onclick: () => git('izin', 'rapor') }, 'Rapor girişi (vekâleten)')));
      } }, '+ Doğrudan Görev / İzin / Rapor Girişi (Vekalet)')) : null);
  } else if (S.gorunum === 'SAHA') {
    baslik = h('div', { class: 'kart', style: 'background:linear-gradient(90deg,var(--nav2),var(--celik));color:#fff;border:0;display:flex;flex-wrap:wrap;gap:10px;align-items:center;justify-content:space-between' },
      h('div', null, h('div', { style: 'font-size:calc(11px * var(--yk,1));font-weight:700;letter-spacing:.06em;opacity:.85' }, 'SAHA PERSONELİ İZLEME VE BEYAN GÖRÜNÜMÜ'),
        h('div', { style: 'font-size:calc(22px * var(--yk,1));font-weight:700' }, k.adiSoyadi, h('span', { style: 'font-size:calc(13px * var(--yk,1));font-weight:400;opacity:.9' }, '  (' + [k.sicilNo ? 'Sicil: ' + k.sicilNo : null, 'Windows: ' + k.hesap, k.bolum].filter(Boolean).join(' • ') + ')'))));
  }

  const altbilgi = h('footer', { class: 'altbilgi' },
    h('span', null, h('b', null, 'Merkezi Görevlendirme Sistemi' + (S.surum && S.surum.uygulama ? ' v' + S.surum.uygulama : '')), ' • Özlük kadro kaynağı: ', h('code', null, 'gorev.personel')),
    h('span', null, 'Standart Adam-Gün: ', h('b', null, 'Tam = 1.0'), ' | ', h('b', null, 'ÖÖ = 0.5'), ' | ', h('b', null, 'ÖS = 0.5')));
  // Menü düzeni (Dilim 57): Ayarlar › Görünüm'den "Solda" seçilirse aynı sekme düğmeleri dikey menü olur (rozet/sayaç kodu aynı kalır).
  let govdeKap = null;
  if (solMenu) {
    const dar = !!gorunumOku().menuDar;
    const yeniT = (S.gorunum === 'YONETICI' || S.gorunum === 'SORUMLU') ? h('button', { class: 'yeni', type: 'button', title: 'Yeni talep', onclick: () => { S.sayfa = 'talep'; S.acilis = 'yeniTalep'; kabukCiz(); } }, h('span', { class: 'mik' }, '＋'), h('span', { class: 'mad' }, 'Yeni talep')) : null;
    const daralt = h('button', { class: 'daralt', type: 'button', title: dar ? 'Menüyü genişlet' : 'Menüyü daralt', 'aria-label': dar ? 'Menüyü genişlet' : 'Menüyü daralt', onclick: (ev) => { const g = gorunumOku(); g.menuDar = !g.menuDar; gorunumYaz(g); const b = ev.currentTarget, d = !!g.menuDar; (b.closest('.govde2') || document).classList.toggle('dar', d); (b.closest('.yanmenu') || document).classList.toggle('dar', d); b.title = d ? 'Menüyü genişlet' : 'Menüyü daralt'; b.setAttribute('aria-label', b.title); b.firstChild.textContent = d ? '▶' : '◀'; } }, dar ? '▶' : '◀', h('span', { class: 'mad' }, ' Menüyü daralt'));
    const yanKap = h('aside', { class: 'yanmenu' + (dar ? ' dar' : ''), 'aria-label': 'Yan menü' }, yeniT, yeniT ? h('div', { class: 'ayrac' }) : null, sekmeler, h('div', { class: 'yanalt', id: 'yanAlt' }, daralt));
    sekmeler.classList.add('dikey');
    govdeKap = h('div', { class: 'govde2' + (dar ? ' dar' : '') }, yanKap, icerik);
  }
  goster(h('div', { class: 'kabuk' }, ust1, ust2, h('main', { class: 'icerik', style: 'flex:1' }, baslik, S.gorunum === 'YONETICI' ? kpiKutu : null, solMenu ? govdeKap : sekmeler, solMenu ? null : icerik), altbilgi));
  { const bp = document.getElementById('bglPen'); if (bp && bp.dispatchEvent) bp.dispatchEvent(new CustomEvent('menuYer')); }
  // icerik, main içinde: sayfa gövdesi ayrı kapta
  icerik.className = 'sayfa-govde'; icerik.style.cssText = 'display:grid;gap:16px;min-width:0';
  const sayfa = sayfalar.find((x) => x[0] === S.sayfa);
  S.yenile = null;
  clearInterval(S.zaman); clearInterval(S.saniye);
  sayacYukle();
  S.saniye = setInterval(() => { if (!sekmeler.isConnected) { clearInterval(S.saniye); return; } sayacEl.textContent = Math.max(0, 10 - Math.floor((Date.now() - (S.sonNabiz || Date.now())) / 1000)) + ' sn'; }, 1000);
  // Dilim 92: hafif yoklama. Her ~10 sn yalnız sp_nabiz (4 sayı) sorulur; değer değişmedikçe sayaç/liste yenilenmez.
  // Değişince: rozetler + yalnız açık sayfa yenilenir. Güvenlik ağı: 5 dk'da bir tam yenileme. Pencere gizliyken ya da modal/alan doluyken durur.
  S.sonTam = Date.now(); S.sonNabiz = Date.now(); S.nabizAnahtar = null; S.yenilemeBekliyor = false; let kimlikTur = 0;
  async function nabizOku() {
    const n = await Kopru.cagir('nabiz', {});
    S.nabizPosta = n.posta;
    return [n.islem, n.bildirim, n.okunmamis, n.posta].join('|');
  }
  async function tamYenile() {
    S.sonTam = Date.now(); S.yenilemeBekliyor = false;
    sayacYukle();
    if (S.yenile) { try { await S.yenile(); } catch (e) { /* sessiz */ } }
  }
  S.nabizTur = async () => {
    if (!sekmeler.isConnected) { clearInterval(S.zaman); return; }
    if (document.hidden) return;
    S.sonNabiz = Date.now();
    if (!mesgul() && (++kimlikTur % 3 === 0) && await kimlikYenile()) return;   // yetki değişimi ~30 sn'de bir sorulur
    let k;
    try { k = await nabizOku(); } catch (e) { return; }
    const degisti = S.nabizAnahtar !== null && k !== S.nabizAnahtar;
    S.nabizAnahtar = k;
    if (degisti) S.yenilemeBekliyor = true;
    if (!S.yenilemeBekliyor && Date.now() - S.sonTam > 300000) S.yenilemeBekliyor = true;
    if (S.yenilemeBekliyor && !mesgul()) await tamYenile();
    else if (degisti) sayacYukle();   // pencere açıkken bile rozetler güncel kalır
  };
  // Kendi yazma komutundan sonra: rozetler anında (500 ms birleştirmeli) yenilenir, nabız taban değeri güncellenir (çifte yenileme olmasın).
  let yazZaman = null;
  Kopru.kanca.yazildi = S.yazildi = () => {
    clearTimeout(yazZaman);
    yazZaman = setTimeout(async () => {
      if (!sekmeler.isConnected) return;
      sayacYukle();
      try { S.nabizAnahtar = await nabizOku(); } catch (e) { /* sonraki turda */ }
    }, 500);
  };
  S.zaman = setInterval(() => S.nabizTur(), 10000);
  try { icerik.replaceChildren(await sayfa[2]()); } catch (e) { icerik.replaceChildren(mesajKutu('kotu', e.message)); }
}

function yetkisizSayfa(k) {
  const kopya = h('button', { onclick: async () => { try { await navigator.clipboard.writeText(k.hesap); toast('Hesap adı kopyalandı.'); } catch (e) { toast('Kopyalanamadı; hesap adını elle yazın.', 'uyari'); } } }, 'Hesap adını kopyala');
  goster(h('div', { class: 'tam' }, h('div', { class: 'kutu' },
    h('h1', { style: 'font-size:calc(20px * var(--yk,1));margin:0' }, 'Yetkisiz Erişim'),
    h('p', { style: 'margin:0;color:var(--soluk)' }, 'Windows hesabınız bu uygulamada tanımlı değil ya da hiçbir rolü yok. Veritabanına bağlanabilmek yetki anlamına gelmez.'),
    h('div', { class: 'kod' }, k.hesap), h('p', { style: 'margin:0;color:var(--soluk);font-size:calc(13px * var(--yk,1))' }, 'Erişim için bu hesap adını merkez yöneticisine iletin.'),
    kopya, h('button', { onclick: () => otoBaglan() }, 'Yeniden dene'),
    h('p', { style: 'margin:6px 0 0;font-size:calc(11px * var(--yk,1))' }, h('a', { href: '#', style: 'color:var(--soluk)', onclick: (ev) => { ev.preventDefault(); baglantiFormu(); } }, 'Yönetici: bağlantı ayarları')))));
}
