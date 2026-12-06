// Denetim Merkezi (Dilim 43): Ayarlar > İşlem Günlüğü. Çift katmanlı denetim: gorev.islem_log (veri değişiklikleri, süresiz) + gorev.olay_log
// (okuma, dışa aktarım, oturum, 50023/50024 engelleri, arayüz hareketleri). Yalnız Yönetici görür; kullanıcıyı sunucu yazar. Süzgeçler yüklenen kayıtlar üzerinde anında çalışır.
const DN_ALANLAR = [
  { id: 'TALEP', ikon: '📋', ad: 'Görev Talepleri (TLP)', acik: 'Talep oluşturma, gönderme, revize isteği, red/iptal ve bildirim okundu işaretleri.', kanal: { yazma: 1, okuma: 0, disa: 0, hata: 1, arayuz: 1 },
    yordam: 'sp_talep_kaydet · sp_talep_reddet · sp_talep_iptal · sp_revize_iste · sp_bildirim_okundu' },
  { id: 'ATAMA', ikon: '👥', ad: 'Atama & İkame İşlemleri', acik: 'Personel görevlendirme onayları, kadrodan çıkarma, ikame devri ve revize uygulama.', kanal: { yazma: 1, okuma: 0, disa: 0, hata: 1, arayuz: 1 },
    yordam: 'sp_atama_onayla · sp_atama_cikar · sp_atama_ikame · sp_revize_uygula · 50030 Çakışma' },
  { id: 'IZIN_RAPOR', ikon: '🏥', ad: 'İzin & Rapor Yönetimi (Hassas Evrak)', acik: 'İzin/sağlık raporu kayıtları ve sağlık raporu evraklarının açılması/indirilmesi.', kanal: { yazma: 1, okuma: 1, disa: 1, hata: 1, arayuz: 1 },
    yordam: 'sp_izin_kaydet · sp_rapor_kaydet · sp_rapor_evrak (Hassas Okuma) · izinListe · raporListe' },
  { id: 'HAFTALIK', ikon: '📅', ad: 'Haftalık Özet Matrisi', acik: '7 günlük personel durum matrisi ve Excel dışa aktarımı.', kanal: { yazma: 0, okuma: 0, disa: 1, hata: 0, arayuz: 1 },
    yordam: 'sp_matris_hafta · matrisExcel (Dışa Aktarım) · olayToplu (Düğme/Sekme tıklamaları)' },
  { id: 'ANALIZ', ikon: '📊', ad: 'Analiz & Arşiv Raporları', acik: 'Ana proje adam-gün analizleri, personel kapasite detayları, eski veri aktarımı ve Excel çıktıları.', kanal: { yazma: 1, okuma: 1, disa: 1, hata: 1, arayuz: 1 },
    yordam: 'sp_analiz_personel (Hassas Okuma) · analizExcel · sp_eski_aktar' },
  { id: 'HAVUZ_TAKVIM', ikon: '🗂️', ad: 'Proje Havuzu & Akademik Takvim', acik: 'Ana/alt proje havuz ekleme-birleştirme, resmi tatil tanımları ve doğrulama engelleri.', kanal: { yazma: 1, okuma: 0, disa: 1, hata: 1, arayuz: 1 },
    yordam: 'sp_havuz_ekle · sp_havuz_birlestir · sp_takvim_kaydet · 50024 Doğrulama' },
  { id: 'YETKI_KADRO', ikon: '🛡️', ad: 'Kullanıcı Yetki & Özlük Kadro', acik: 'Rol/proje yetki eşleştirme, istisna tanımları, Özlük kadro eşitleme ve yetkisiz erişim (50023).', kanal: { yazma: 1, okuma: 0, disa: 0, hata: 1, arayuz: 1 },
    yordam: 'sp_eslestirme_kaydet · sp_istisna_kaydet · sp_ozluk_esitle · 50023 Yetkisiz Deneme' },
  { id: 'SISTEM_OTURUM', ikon: '🖥️', ad: 'Sistem, Bağlantı & Oturum (20 dk Zaman Aşımı)', acik: 'Uygulama girişi, sürüm kontrolü, 20 dk hareketsizlik kapanışı, log görüntüleme ve CSV ihracı.', kanal: { yazma: 1, okuma: 1, disa: 1, hata: 1, arayuz: 1 },
    yordam: 'sp_surum_bilgi · OTURUM_AC / OTURUM_KAPAT · ZAMAN_ASIMI (20 dk) · sp_denetim_liste · LOG_CSV_AKTAR' },
];
const DN_TIPLER = [['YAZMA', '✍️ YAZMA', 'yazma'], ['OKUMA', '👁️ OKUMA', 'okuma'], ['DISA_AKTARIM', '📤 DIŞA AKTARIM', 'disa'], ['OTURUM', '🔑 OTURUM', 'oturum'],
  ['YETKI_HATASI', '🚫 YETKİ HATASI (50023)', 'yetki'], ['DOGRULAMA', '⚠️ DOĞRULAMA (50024)', 'dogrula'], ['ARAYUZ', '🖱️ ARAYÜZ', 'arayuz']];
const DN_OLAY_ALTTIPLER = ['OKUMA', 'DISA_AKTARIM', 'OTURUM', 'YETKI_HATASI', 'DOGRULAMA', 'ARAYUZ'];
const dnAlan = (id) => DN_ALANLAR.find((a) => a.id === id) || DN_ALANLAR[DN_ALANLAR.length - 1];
const dnTip = (id) => DN_TIPLER.find((t) => t[0] === id) || DN_TIPLER[DN_TIPLER.length - 1];
const dnTipRozet = (id) => h('span', { class: 'rozet ' + dnTip(id)[2] }, dnTip(id)[1]);
const dnZaman = (z) => { const s = String(z || ''); return s.length >= 19 ? takvimTarihYaz(s.slice(0, 10)) + ' ' + s.slice(11, 19) : s; };
const dnBugunIso = () => { const d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };
const dnGunOnce = (n) => { const d = new Date(); d.setDate(d.getDate() - n); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };

// Süzgeç kuralı (istemci tarafı): alan, tip, arama. Tarih aralığı sunucuya gider.
function dnSuz(kayitlar, f, katman) {
  const ara = (f.q || '').trim().toLocaleLowerCase('tr');
  return kayitlar.filter((k) => {
    if (katman && k.katman !== katman) return false;
    if (f.alan && k.alan !== f.alan) return false;
    if (f.tip && k.tip !== f.tip) return false;
    if (ara && !([k.kayitNo, k.kullanici, k.adSoyad, k.islem, k.yordam, k.nesne, k.nesneNo, k.ayrinti, dnAlan(k.alan).ad].join(' ').toLocaleLowerCase('tr').includes(ara))) return false;
    return true;
  });
}

// KPI sayıları: sunucunun özet satırlarından (tüm süre). Satır: {katman, alan, tip, adet, bugun}.
function dnKpi(ozet) {
  const topla = (fn, alan) => ozet.filter(fn).reduce((t, x) => t + Number(x[alan] || 0), 0);
  return {
    bugun: topla(() => true, 'bugun'), toplam: topla(() => true, 'adet'),
    yazma: topla((x) => x.katman === 'islem_log', 'adet'),
    okumaDisa: topla((x) => x.tip === 'OKUMA' || x.tip === 'DISA_AKTARIM', 'adet'),
    oturum: topla((x) => x.tip === 'OTURUM', 'adet'),
    engel: topla((x) => x.tip === 'YETKI_HATASI' || x.tip === 'DOGRULAMA', 'adet'),
  };
}

async function denetimSayfa() {
  const D = S.denetim = S.denetim || { sekme: 'HARITA', mod: 'GRUPLU', bas: dnGunOnce(6), bit: dnBugunIso(), alan: '', tip: '', q: '', acik: { TALEP: true, ATAMA: true, IZIN_RAPOR: true, YETKI_KADRO: true, SISTEM_OTURUM: true }, kayit: [], ozet: [], kapsam: [], ilk: true };
  const kap = h('div', { class: 'dn' });

  async function yukle(ac) {
    const [liste, ozet, kapsam] = await Promise.all([
      Kopru.cagir('denetimListe', { bas: D.bas, bit: D.bit, ust: 2000, ac: !!ac }),
      Kopru.cagir('denetimOzet', {}),
      Kopru.cagir('denetimKapsam', {}).catch(() => []),
    ]);
    D.kayit = liste; D.ozet = ozet; D.kapsam = kapsam; D.kesik = liste.length >= 2000;
  }
  const git = (sekme, tip, alan) => { D.sekme = sekme; D.tip = tip || ''; D.alan = alan || ''; ciz(); };
  const sifirla = () => { D.bas = dnGunOnce(6); D.bit = dnBugunIso(); D.alan = ''; D.tip = ''; D.q = ''; };

  // ---- Parçalar ----
  function kpiSeridi() {
    const k = dnKpi(D.ozet);
    const yazar = D.kapsam.filter((x) => x.yazar), kapli = yazar.filter((x) => x.islemLog);
    const kart = (ust, rz, deger, renk, alt, tikla) => h('article', { class: 'kpi-kart', onclick: tikla }, h('div', { class: 'kpi-ust' }, h('span', null, ust), rz), h('div', { class: 'kpi-deger', style: renk ? 'color:var(' + renk + ')' : null }, String(deger)), h('div', { class: 'kpi-alt' }, alt));
    return h('section', { class: 'kpi-serit', 'aria-label': 'Denetim özeti' },
      kart('Toplam Kayıt (Bugün)', h('span', { class: 'rozet notr' }, 'Çift Katman'), k.bugun, '', 'Toplam havuz: ' + k.toplam + ' değişmez kayıt', () => git('HARITA', '', '')),
      kart('Yazma İşlemleri (YAZMA)', h('span', { class: 'rozet yazma' }, 'islem_log'), k.yazma, '--iyi', 'Veri yazan ' + kapli.length + '/' + yazar.length + ' yordam islem_log kapsamında', () => git('ISLEM', 'YAZMA', '')),
      kart('Hassas Okuma & Dışa Aktarım', h('span', { class: 'rozet okuma' }, 'olay_log'), k.okumaDisa, '--okuma', 'sp_rapor_evrak, analiz & Excel/CSV çıktıları', () => git('OLAY', 'OKUMA', '')),
      kart('Oturum & Zaman Aşımı', h('span', { class: 'rozet oturum' }, '20 dk Timeout'), k.oturum, '--vurgu', 'Giriş, sürüm kontrolü ve 20 dk kapanış', () => git('OLAY', 'OTURUM', '')),
      kart('Yetki / Doğrulama Engeli', h('span', { class: 'rozet yetki' }, '50023 / 50024'), k.engel, '--kotu', 'Yetkisiz işlem ve çakışma reddi kayıtları', () => git('OLAY', 'YETKI_HATASI', '')));
  }

  function filtreBar(gorunumAnahtari) {
    const bas = h('input', { type: 'text', id: 'dnBas', class: 'tarih-inp', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(D.bas), 'aria-label': 'Başlangıç' });
    const bit = h('input', { type: 'text', id: 'dnBit', class: 'tarih-inp', placeholder: 'GG.AA.YYYY', value: takvimTarihYaz(D.bit), 'aria-label': 'Bitiş' });
    const alan = h('select', { id: 'dnAlan', 'aria-label': 'Alan / modül', onchange: (e) => { D.alan = e.target.value; ciz(); } },
      h('option', { value: '' }, 'Tüm Alanlar (8 Modül)'), DN_ALANLAR.map((a, i) => h('option', { value: a.id, selected: D.alan === a.id }, (i + 1) + '. ' + a.ad)));
    const tip = h('select', { id: 'dnTip', 'aria-label': 'İşlem tipi', onchange: (e) => { D.tip = e.target.value; ciz(); } },
      h('option', { value: '' }, 'Tümü (Yazma & Olaylar)'), DN_TIPLER.map((t) => h('option', { value: t[0], selected: D.tip === t[0] }, t[1])));
    const ara = h('input', { type: 'text', id: 'dnAra', value: D.q, placeholder: 'Örn: murat, sp_rapor_evrak, 50023…', 'aria-label': 'Kullanıcı, yordam veya nesne ara', style: 'min-width:215px',
      oninput: (e) => { D.q = e.target.value; clearTimeout(D.araZ); D.araZ = setTimeout(() => ciz(ara.id), 200); } });
    ara.id = 'dnAra';
    const uygula = async () => {
      const b = talepTarihOku(bas.value), e = talepTarihOku(bit.value);
      if (!b || !e) { toast('Tarih biçimi GG.AA.YYYY olmalıdır (ör. 29.11.2026).', 'uyari'); return; }
      D.bas = b; D.bit = e;
      try { await yukle(false); ciz(); toast('Tarih aralığı uygulandı: ' + bas.value + ' – ' + bit.value, 'iyi'); } catch (x) { hata(x); }
    };
    const kutu = (et, el) => h('div', { class: 'alan-kutu' }, h('label', null, et), el);
    return h('section', { class: 'kart' }, h('div', { class: 'filtre-bar' },
      h('div', { class: 'filtre-grup' }, kutu('Başlangıç', bas), kutu('Bitiş', bit), h('button', { type: 'button', class: 'btn ana', onclick: uygula }, 'Uygula'),
        kutu('Alan / Modül', alan), kutu('İşlem Tipi', tip), kutu('Kullanıcı / Yordam / Nesne Ara', ara)),
      h('div', { class: 'satir' },
        gorunumAnahtari ? h('div', { class: 'anahtar-grup', role: 'group', 'aria-label': 'Liste gruplama modu' },
          h('button', { type: 'button', class: 'btn kucuk' + (D.mod === 'GRUPLU' ? ' ana' : ''), onclick: () => { D.mod = 'GRUPLU'; ciz(); } }, '📂 Alana Göre Grupla'),
          h('button', { type: 'button', class: 'btn kucuk' + (D.mod === 'DUZ' ? ' ana' : ''), onclick: () => { D.mod = 'DUZ'; ciz(); } }, '📋 Kronolojik Düz Liste')) : null,
        h('button', { type: 'button', class: 'btn kucuk', onclick: async () => { sifirla(); try { await yukle(false); ciz(); toast('Tüm süzgeçler varsayılana döndü.', 'iyi'); } catch (x) { hata(x); } } }, '✕ Sıfırla'),
        h('button', { type: 'button', class: 'btn iyi', onclick: csvIndir }, '📥 CSV Olarak İndir'))));
  }

  function satir(k) {
    const a = dnAlan(k.alan);
    return h('tr', { class: 'tiklanabilir', onclick: () => ayrintiAc(k), title: 'Tam denetim kaydını ve KVKK bilgisini incelemek için tıklayın' },
      h('td', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1));white-space:nowrap' }, dnZaman(k.zaman)),
      h('td', { style: 'white-space:nowrap;font-weight:700' }, a.ikon + ' ' + a.ad),
      h('td', null, dnTipRozet(k.tip)),
      h('td', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1));color:var(--vurgu);white-space:nowrap' }, k.yordam || k.islem),
      h('td', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1));white-space:nowrap', title: k.adSoyad || '' }, k.kullanici + (k.adSoyad ? ' · ' + k.adSoyad : '')),
      h('td', { style: 'white-space:nowrap' }, h('span', { style: 'color:var(--soluk);font-size:calc(11.5px * var(--yk,1))' }, (k.nesne || '-') + ': '), h('strong', { class: 'mono', style: 'font-size:calc(11.5px * var(--yk,1))' }, k.nesneNo || '-')),
      h('td', { style: 'font-size:calc(12px * var(--yk,1));min-width:300px;max-width:480px' }, k.ayrinti || ''));
  }
  function tablo(kayitlar, gruplu) {
    if (!kayitlar.length) return h('div', { style: 'padding:20px;text-align:center;color:var(--soluk);background:var(--kart-alt);border:1px solid var(--cizgi);border-radius:8px' }, 'Seçili süzgeç ölçütlerine uygun denetim kaydı bulunamadı.');
    const govde = h('tbody');
    if (!gruplu) kayitlar.forEach((k) => govde.append(satir(k)));
    else DN_ALANLAR.forEach((a, i) => {
      const g = kayitlar.filter((k) => k.alan === a.id); if (!g.length) return;
      govde.append(h('tr', { class: 'grup-satir' }, h('td', { colspan: 7 }, h('div', { class: 'satir-aralik' }, h('span', null, a.ikon + ' ', h('strong', null, (i + 1) + '. ' + a.ad)), h('span', { class: 'rozet notr' }, g.length + ' kayıt')))));
      g.forEach((k) => govde.append(satir(k)));
    });
    return h('div', { class: 'tablo-sar' }, h('table', { class: 'log-tablo' },
      h('thead', null, h('tr', null, ['Zaman Damgası', 'Alan / Modül', 'İşlem Tipi', 'SQL Yordam / Komut', 'Kullanıcı (Sunucu)', 'Nesne & No', 'Ayrıntı'].map((x) => h('th', null, x)))), govde));
  }

  function haritaSekmesi() {
    const suz = dnSuz(D.kayit, D);
    const kartlar = DN_ALANLAR.map((a, i) => {
      const ozetAlan = D.ozet.filter((x) => x.alan === a.id);
      const say = (t) => ozetAlan.filter((x) => t.includes(x.tip)).reduce((n, x) => n + Number(x.adet), 0);
      const parca = [[say(['YAZMA']), 'Yazma'], [say(['OKUMA']), 'Okuma'], [say(['DISA_AKTARIM']), 'Dışa Aktarım'], [say(['OTURUM']), 'Oturum'], [say(['YETKI_HATASI', 'DOGRULAMA']), 'Engel'], [say(['ARAYUZ']), 'Arayüz']]
        .filter((x) => x[0]).map((x) => x[0] + ' ' + x[1]);
      const hap = (ad, v) => h('span', { class: 'kanal-hap ' + (v ? 'aktif' : 'pasif') }, (v ? '✓' : '—') + ' ' + ad);
      return h('article', { class: 'alan-kart' },
        h('div', { style: 'display:flex;flex-direction:column;gap:8px' },
          h('div', { class: 'satir-aralik' }, h('strong', { style: 'font-size:calc(13.5px * var(--yk,1))' }, a.ikon + ' ' + (i + 1) + '. ' + a.ad), h('span', { class: 'rozet notr' }, ozetAlan.reduce((n, x) => n + Number(x.adet), 0) + ' Kayıt')),
          h('p', { style: 'font-size:calc(12px * var(--yk,1));color:var(--soluk)' }, a.acik),
          h('div', { class: 'kanal-matris' }, hap('YAZMA', a.kanal.yazma), hap('OKUMA', a.kanal.okuma), hap('DIŞA AKTARIM', a.kanal.disa), hap('HATA (50023/24)', a.kanal.hata), hap('ARAYÜZ', a.kanal.arayuz)),
          h('div', { class: 'yordam-liste' }, a.yordam)),
        h('div', { class: 'sayac-ozet-satir' }, h('span', { style: 'color:var(--soluk);font-size:calc(11px * var(--yk,1))' }, parca.join(' · ') || 'Kayıt yok'),
          h('button', { type: 'button', class: 'btn kucuk', onclick: () => { D.alan = a.id; D.tip = ''; D.sekme = ozetAlan.some((x) => x.katman === 'olay_log') ? 'OLAY' : 'ISLEM'; ciz(); toast('"' + a.ad + '" modülü için kayıtlar süzüldü.'); } }, 'Bu Alanın Kayıtlarını Aç →')));
    });
    const akordeon = DN_ALANLAR.map((a, i) => {
      const g = suz.filter((k) => k.alan === a.id), acik = !!D.acik[a.id];
      const v = (t) => g.some((k) => t.includes(k.tip));
      return h('div', { class: 'akordeon-kutu' },
        h('div', { class: 'akordeon-baslik', role: 'button', tabindex: 0, 'aria-expanded': acik ? 'true' : 'false', onclick: () => { D.acik[a.id] = !acik; ciz(); },
          onkeydown: (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); D.acik[a.id] = !acik; ciz(); } } },
          h('div', { class: 'satir' }, h('span', { style: 'font-weight:800;font-size:calc(13px * var(--yk,1))' }, (acik ? '▾' : '▸') + ' ' + a.ikon + ' ' + (i + 1) + '. ' + a.ad), h('span', { class: 'rozet notr' }, g.length + ' kayıt')),
          h('div', { class: 'satir' }, v(['YAZMA']) ? h('span', { class: 'rozet yazma' }, 'YAZMA') : null, v(['OKUMA']) ? h('span', { class: 'rozet okuma' }, 'OKUMA') : null, v(['DISA_AKTARIM']) ? h('span', { class: 'rozet disa' }, 'DIŞA AKTARIM') : null,
            v(['OTURUM']) ? h('span', { class: 'rozet oturum' }, 'OTURUM') : null, v(['YETKI_HATASI', 'DOGRULAMA']) ? h('span', { class: 'rozet yetki' }, 'ENGEL / HATA') : null, v(['ARAYUZ']) ? h('span', { class: 'rozet arayuz' }, 'ARAYÜZ') : null)),
        acik ? h('div', { style: 'padding:10px 12px' }, tablo(g, false)) : null);
    });
    const yazar = D.kapsam.filter((x) => x.yazar), eksik = yazar.filter((x) => !x.islemLog);
    return h('div', { class: 'dn' },
      h('section', { class: 'kart', style: 'display:flex;flex-direction:column;gap:12px' },
        h('div', { class: 'satir-aralik' },
          h('div', null, h('h2', { style: 'font-size:calc(15.5px * var(--yk,1));font-weight:800' }, 'Hangi Alanda Ne İşlem Loglanıyor? (8 Uygulama Modülü Kapsam Matrisi)'),
            h('div', { style: 'font-size:calc(12px * var(--yk,1));color:var(--soluk)' }, 'Veri değişiklikleri ', h('code', null, 'gorev.islem_log'), ' tablosuna; hassas okumalar, oturum/zaman aşımı, 50023/50024 hataları, Excel/CSV aktarımları ve 10 sn toplu arayüz olayları ', h('code', null, 'gorev.olay_log'), ' tablosuna yazılır.')),
          h('span', { class: 'rozet ' + (eksik.length ? 'dogrula' : 'yazma'), title: eksik.length ? 'islem_log yazmayan: ' + eksik.map((x) => x.yordam).join(', ') : '' },
            (eksik.length ? '⚠ ' : '✓ ') + (yazar.length - eksik.length) + '/' + yazar.length + ' Yazan Yordam' + (eksik.length ? ' (eksik: ' + eksik.length + ')' : ' + Tüm Hassas Okumalar Kapsamda'))),
        h('div', { class: 'alan-izgara' }, kartlar)),
      filtreBar(false),
      h('section', { style: 'display:flex;flex-direction:column;gap:10px' },
        h('div', { class: 'satir-aralik' }, h('h2', { style: 'font-size:calc(15.5px * var(--yk,1));font-weight:800' }, 'Alana Göre Gruplanmış Son Hareketler (' + suz.length + ' Kayıt)'),
          h('div', { class: 'satir' }, h('button', { type: 'button', class: 'btn kucuk', onclick: () => { DN_ALANLAR.forEach((a) => { D.acik[a.id] = true; }); ciz(); } }, 'Tüm Grupları Aç'),
            h('button', { type: 'button', class: 'btn kucuk', onclick: () => { DN_ALANLAR.forEach((a) => { D.acik[a.id] = false; }); ciz(); } }, 'Tümünü Daralt'))),
        h('div', { class: 'akordeon-yigin' }, akordeon)));
  }

  function katmanSekmesi(katman) {
    const islem = katman === 'islem_log', liste = dnSuz(D.kayit, D, katman);
    return h('div', { class: 'dn' }, filtreBar(true),
      h('section', { class: 'kart', style: 'display:flex;flex-direction:column;gap:12px' },
        h('div', { class: 'satir-aralik' },
          h('div', null, h('h2', { style: 'font-size:calc(15.5px * var(--yk,1));font-weight:800' }, islem ? ['Veri Değişiklikleri — ', h('code', null, 'gorev.islem_log'), ' (' + liste.length + ' Kayıt)'] : ['Kullanıcı Hareketleri & Güvenlik Olayları — ', h('code', null, 'gorev.olay_log'), ' (' + liste.length + ' Kayıt)']),
            h('div', { style: 'font-size:calc(12px * var(--yk,1));color:var(--soluk)' }, islem ? 'Yalnızca veritabanında kalıcı değişiklik yapan yordamlar sunucu ORIGINAL_LOGIN() kimliğiyle kaydedilir.' : 'Hassas okumalar, Excel/CSV dışa aktarımları, giriş/20 dk zaman aşımı, 50023/50024 engelleri ve 10 sn toplu arayüz olayları burada izlenir.')),
          islem ? h('span', { class: 'rozet yazma' }, '🔒 Trigger Korumalı • Süresiz Denetim İzi')
            : h('div', { class: 'satir' }, [''].concat(DN_OLAY_ALTTIPLER).map((t) => h('button', { type: 'button', class: 'btn kucuk' + (D.tip === t ? ' ana' : ''), onclick: () => { D.tip = t; ciz(); } }, t ? dnTip(t)[1].replace(/^\S+\s/, '') : 'Tümü')))),
        D.kesik ? mesajKutu('uyari', 'En yeni 2000 kayıt yüklendi; daha eski kayıtlar için tarih aralığını daraltın.') : null,
        tablo(liste, D.mod === 'GRUPLU')));
  }

  function ayrintiAc(k) {
    const a = dnAlan(k.alan), islem = k.katman === 'islem_log';
    const zarf = JSON.stringify({ kayit_id: k.kayitNo, tablo: 'gorev.' + k.katman, sunucu_zamani: k.zaman, original_login: k.kullanici, istemci_surumu: k.surum || null, modul: a.ad, islem_tipi: k.tip,
      islem_kodu: k.islem, kaynak_yordam: k.yordam || null, nesne: k.nesne, nesne_no: k.nesneNo, degistirilemezlik: islem ? 'TRIGGER_KORUMALI (UPDATE/DELETE ENGELLİ)' : 'TRIGGER_KORUMALI (UPDATE ENGELLİ; DELETE yalnız saklama süresi temizliği)' }, null, 2);
    const sat = (a1, b1) => h('tr', null, h('td', null, a1), h('td', null, b1));
    pencereAc('Denetim kaydı — ' + k.kayitNo, h('div', { class: 'dn', style: 'min-width:min(560px,86vw)' },
      h('div', { class: 'satir-aralik' }, dnTipRozet(k.tip), h('span', { class: 'rozet notr mono' }, 'gorev.' + k.katman)),
      h('table', { class: 'detay-tablo' },
        sat('Sunucu Zamanı:', h('span', { class: 'mono' }, dnZaman(k.zaman))),
        sat('Kullanıcı (ORIGINAL_LOGIN):', h('span', { class: 'mono' }, k.kullanici + (k.surum ? ' (İstemci: v' + k.surum + ')' : '') + (k.adSoyad ? ' — ' + k.adSoyad : ''))),
        sat('Alan / Modül:', [a.ikon + ' ', h('strong', null, a.ad)]),
        sat('SQL Yordam / Komut:', h('span', { class: 'mono', style: 'color:var(--vurgu)' }, k.yordam || k.islem)),
        sat('Hedef Nesne:', [(k.nesne || '-') + ' — ', h('strong', { class: 'mono' }, k.nesneNo || '-')]),
        sat('KVKK Saklama Politikası:', h('strong', null, islem ? 'Süresiz Kurumsal Denetim İzi (Veri Değişikliği Kaydı)' : 'Saklama süresi (varsayılan 12 ay) sonunda yönetici temizler (Olay / Hareket Kaydı)')),
        sat('İşlem Ayrıntısı:', k.ayrinti || '-')),
      h('div', null, h('div', { style: 'font-size:calc(11px * var(--yk,1));font-weight:800;color:var(--soluk);margin-bottom:5px' }, 'Sunucu Denetim Zarfı (SQL Trigger Korumalı)'), h('pre', { class: 'json-kutu' }, zarf))));
  }

  async function csvIndir() {
    const liste = D.sekme === 'ISLEM' ? dnSuz(D.kayit, D, 'islem_log') : D.sekme === 'OLAY' ? dnSuz(D.kayit, D, 'olay_log') : dnSuz(D.kayit, D);
    const baslik = ['Kayıt No', 'Tablo Katmanı', 'Zaman Damgası', 'Alan / Modül', 'İşlem Tipi', 'İşlem Kodu', 'SQL Yordam / Komut', 'Kullanıcı', 'Ad Soyad', 'İstemci Sürümü', 'Nesne', 'Nesne No', 'Ayrıntı'];
    const satirlar = liste.map((k) => [k.kayitNo, 'gorev.' + k.katman, dnZaman(k.zaman), dnAlan(k.alan).ad, dnTip(k.tip)[1].replace(/^\S+\s/, ''), k.islem, k.yordam || '', k.kullanici, k.adSoyad || '', k.surum || '', k.nesne || '', k.nesneNo || '', k.ayrinti || '']);
    const csv = [baslik].concat(satirlar).map((r) => r.map((x) => '"' + String(x == null ? '' : x).replace(/"/g, '""') + '"').join(';')).join('\r\n');
    if (await dosyaKaydet('Islem_Gunlugu_Denetim_' + takvimTarihYaz(D.bit) + '.csv', csv)) toast('CSV kaydedildi (' + liste.length + ' kayıt); dışa aktarım olay_log\'a işlendi.', 'iyi');
  }

  async function temizle() {
    if (!confirm('Saklama süresi (OLAY_SAKLAMA_AY, varsayılan 12 ay) dolan olay_log kayıtları KALICI olarak silinecek. islem_log\'a dokunulmaz. Devam edilsin mi?')) return;
    try { const r = await Kopru.cagir('olayTemizle', { onay: 'TEMIZLE' }); await yukle(false); ciz(); toast(r.silinen + ' olay kaydı silindi (saklama ' + r.saklamaAy + ' ay).', 'iyi'); } catch (x) { hata(x); }
  }

  function ciz(odak) {
    const islemSay = D.ozet.filter((x) => x.katman === 'islem_log').reduce((n, x) => n + Number(x.adet), 0);
    const olaySay = D.ozet.filter((x) => x.katman === 'olay_log').reduce((n, x) => n + Number(x.adet), 0);
    const sek = (id, ad, say, rozetMetin) => h('button', { type: 'button', role: 'tab', 'aria-selected': D.sekme === id ? 'true' : 'false', class: 'ana-sekme-btn' + (D.sekme === id ? ' sec' : ''),
      onclick: () => { D.sekme = id; if (id !== 'HARITA') D.tip = ''; ciz(); } }, h('span', null, ad), h('span', { class: 'sekme-sayac' }, rozetMetin || say));
    kap.replaceChildren(
      h('section', { class: 'kart sayfa-baslik-kart' },
        h('div', { class: 'satir-aralik' },
          h('div', null, h('h1', { style: 'font-size:calc(19px * var(--yk,1));font-weight:800;letter-spacing:-.015em' }, 'İşlem Günlüğü & Denetim Merkezi'),
            h('div', { style: 'font-size:calc(12.5px * var(--yk,1));color:var(--soluk);margin-top:2px' }, 'Değiştirilemez Çift Katmanlı Denetim Mimarisi: ', h('code', null, 'gorev.islem_log'), ' (Veri Değişiklikleri) + ', h('code', null, 'gorev.olay_log'), ' (Okuma, Oturum, Dışa Aktarım, Hata & Arayüz Hareketleri)')),
          h('span', { class: 'rozet kvkk' }, '🛡️ KVKK Saklama: olay_log 12 Ay (varsayılan) • islem_log Süresiz')),
        h('div', { class: 'satir', style: 'padding-top:11px;border-top:1px solid var(--cizgi)' },
          h('button', { type: 'button', class: 'btn kucuk', onclick: async () => { try { await yukle(false); ciz(); toast('Denetim kayıtları yenilendi.', 'iyi'); } catch (x) { hata(x); } } }, '↻ Yenile'),
          h('button', { type: 'button', class: 'btn kucuk', title: 'OLAY_SAKLAMA_AY süresini aşan olay kayıtlarını siler; islem_log\'a dokunmaz', onclick: temizle }, '🧹 Saklama süresi dolan olay kayıtlarını temizle'))),
      kpiSeridi(),
      h('nav', { class: 'ana-sekmeler', role: 'tablist', 'aria-label': 'İşlem günlüğü sekmeleri' },
        sek('HARITA', '📊 Alan & Kapsam Haritası (Gruplanmış Görünüm)', 0, '8 Alan'),
        sek('ISLEM', '✍️ Veri Değişiklikleri (gorev.islem_log — Yazma)', islemSay),
        sek('OLAY', '👁️ Kullanıcı Hareketleri (gorev.olay_log — Okuma / Oturum / İhlal / UI)', olaySay)),
      D.sekme === 'HARITA' ? haritaSekmesi() : katmanSekmesi(D.sekme === 'ISLEM' ? 'islem_log' : 'olay_log'));
    if (odak) { const el = document.getElementById(odak); if (el) { el.focus(); try { el.setSelectionRange(el.value.length, el.value.length); } catch (e) { /* alan türü desteklemiyor */ } } }
  }

  try { await yukle(D.ilk); D.ilk = false; } catch (e) { return mesajKutu('kotu', e.message); }
  ciz();
  return kap;
}
