// Özet Onay Kutusu (Dilim 68): e-posta gönderen ya da durum değiştiren tüm aksiyonlar (talep gönderme, atama, revize, devir, erteleme, izin/rapor...)
// Kopru.cagir'a takılır: komut önce özet kutusunda gösterilir, "Onayla"dan sonra çalışır; e-posta gönderimi (Outlook sınıflandırma uyarısı dahil) aynı kutuda izlenir ve bitince kutu kapanır.
// Çağıran kod değişmez: iptalde `iptal` işaretli hata fırlar (hata() sessiz geçer). Zincirli ikinci çağrı için args.__onaysiz = true; özet satırı eklemek için args.__ozet = [[etiket, değer], ...].
const Onay = (() => {
  const ham = Kopru.cagir.bind(Kopru);
  const sade = (a) => { const o = {}; for (const k of Object.keys(a || {})) if (!k.startsWith('__')) o[k] = a[k]; return o; };
  const aralik = (liste) => { const t = (liste || []).map((g) => g.tarih).filter(Boolean).sort(); return t.length ? takvimTarihYaz(t[0]) + (t[t.length - 1] !== t[0] ? ' – ' + takvimTarihYaz(t[t.length - 1]) : '') + ' (' + new Set(t).size + ' gün)' : null; };
  const kisa = (s, n) => { s = String(s || '').trim(); return s.length > (n || 160) ? s.slice(0, n || 160) + '…' : s; };
  const yon = () => S.gorunum === 'YONETICI';
  const nedenSatir = (a) => (a.neden && String(a.neden).trim() ? [['Neden', kisa(a.neden)]] : []);
  const gunSatir = (g) => (g && g.length ? [['Gün / dilim', g.slice(0, 6).map((x) => takvimTarihYaz(x.tarih) + (x.zaman ? ' ' + atamaTamAd(x.zaman) : '')).join(', ') + (g.length > 6 ? ' … (+' + (g.length - 6) + ')' : '')]] : []);

  // komut → { b: başlık, s: soru, ad: onay düğmesi, talep: (args) => talep numarası | null, satir: (args) => ek satırlar, kosul: (args) => bool }
  const TANIM = {
    talepKaydet: { kosul: (a) => !!a.gonder, b: 'Talebi gönder', s: 'Talep Yönetici onayına gönderilsin mi?', ad: 'Gönder', talep: (a) => a.id || null, ozet: (a) => [['Proje', [a.ana, a.alt || 'Genel', a.faaliyet].filter(Boolean).join(' › ')], ['Yerleşke', a.konum], ['Saat', (a.saatBaslangic || '') + ' – ' + (a.saatBitis || '')], ['Tarih', aralik(a.gunler)]] },
    atamaOnayla: { b: 'Personel atama', s: 'Personel atansın mı?', ad: 'Ata', talep: (a) => a.talepId, satir: (a) => [...gunSatir(a.atamalar), ['Kişi sayısı', String(new Set((a.atamalar || []).map((x) => x.sicil)).size)], a.karar === 'CIKAR' ? ['Çakışma kararı', 'Çakışan görevden çıkar, yeni göreve ata'] : null].filter(Boolean) },
    talepSil: { b: (a) => (a.hepsi ? 'Kapalı görevlerin tümünü sil' : 'Görevi kalıcı sil'), s: (a) => (a.hepsi ? 'Kapalı olan TÜM görevler kalıcı silinsin mi? Bu işlem geri alınamaz.' : 'Bu görev kalıcı silinsin mi? Bu işlem geri alınamaz.'), ad: 'Kalıcı sil', talep: (a) => a.id || null, satir: () => [['Etki', 'Görevin gün, atama, bildirim, e-posta ve revize kayıtları da silinir; analizlerden çıkar. Denetim kaydında silme izi kalır.']] },
    talepReddet: { b: 'Talebi reddet', s: 'Talep reddedilsin mi?', ad: 'Reddet', talep: (a) => a.id, satir: nedenSatir },
    atamaCikar: { b: 'Görevden çıkar', s: 'Kişi görevden çıkarılsın mı?', ad: 'Çıkar', talep: (a) => a.talepId, satir: (a) => [...gunSatir([{ tarih: a.tarih, zaman: a.zaman }].filter((x) => x.tarih)), ...nedenSatir(a)] },
    atamaIkame: { b: 'Personel ikamesi', s: 'İkame yapılsın mı?', ad: 'İkame yap', talep: (a) => a.talepId, satir: (a) => [a.gun ? ['Kapsam', 'Yalnız ' + takvimTarihYaz(a.gun)] : (a.bastan ? ['Başlangıç', takvimTarihYaz(a.bastan)] : null), a.karar === 'CIKAR' ? ['Çakışma kararı', 'Çakışan görevden çıkar, ikameyi uygula'] : null, ...nedenSatir(a)].filter(Boolean) },
    atamaGunAtanamadi: { b: 'Atanamadı bildirimi', s: 'Seçili gün(ler) atanamadı olarak bildirilsin mi?', ad: 'Bildir', talep: (a) => a.talepId, satir: (a) => [...gunSatir(a.gunler || (a.tarih ? [{ tarih: a.tarih, zaman: a.zaman }] : [])), ...nedenSatir(a)] },
    sorumluDevret: { b: 'Sorumlu devri', s: 'Proje sorumlusu devredilsin mi?', ad: 'Devret', talep: (a) => a.talepId, satir: nedenSatir },
    talepIptal: { b: 'Görevi iptal et', s: 'Görev iptal edilsin mi?', ad: 'İptal et', talep: (a) => a.id, satir: nedenSatir },
    talepErkenBitir: { b: 'Erken bitiş', s: 'Görev erken bitirilsin mi?', ad: 'Bitir', talep: (a) => a.id, satir: (a) => [['Yeni son gün', takvimTarihYaz(a.yeniSon)], ...nedenSatir(a)] },
    talepProjeDegistir: { b: 'Proje bağlamı', s: 'Proje bağlamı değiştirilsin mi?', ad: 'Değiştir', talep: (a) => a.talepId, satir: (a) => [['Yeni proje', [a.ana, a.alt || 'Genel', a.faaliyet].filter(Boolean).join(' › ')], ['Yeni yerleşke', a.konum], ...nedenSatir(a)] },
    talepTasi: { b: 'Görev erteleme', s: 'Görev ertelensin mi?', ad: 'Ertele', talep: (a) => a.id, satir: (a) => [['Yeni ilk gün', takvimTarihYaz(a.yeniIlk)], ...nedenSatir(a)] },
    talepGeriCek: { b: 'Talebi geri çek', s: 'Talep geri çekilsin mi?', ad: 'Geri çek', talep: (a) => a.id },
    revizeIste: {
      b: (a) => (a.gunler && a.__tasi ? 'Görev erteleme' : 'Revize'), s: (a) => (a.__tasi ? (yon() ? 'Görev ertelensin mi?' : 'Erteleme revize talebi iletilsin mi?') : (yon() ? 'Revize uygulansın mı?' : 'Revize talebi iletilsin mi?')), ad: (a) => (yon() ? 'Uygula' : 'İlet'), talep: (a) => a.talepId,
      satir: (a) => [a.gorevMetni != null ? ['Görev metni', kisa(a.gorevMetni, 120)] : null, a.nitelik != null ? ['Saha notu', kisa(a.nitelik, 120)] : null, a.saatBaslangic ? ['Yeni saat', a.saatBaslangic + ' – ' + a.saatBitis] : null, a.gunler ? ['Yeni tarih / gün planı', aralik(a.gunler)] : null, a.yeniSorumlu ? ['Sorumlu devri', 'Evet'] : null, ...nedenSatir(a)].filter(Boolean) },
    revizeOnayla: { b: 'Revize onayı', s: 'Revize onaylansın mı?', ad: 'Onayla', talep: (a) => a.__talepId || null },
    revizeReddet: { b: 'Revizeyi reddet', s: 'Revize reddedilsin mi?', ad: 'Reddet', talep: (a) => a.__talepId || null, satir: nedenSatir },
    revizeGeriCek: { b: 'Revizeyi geri çek', s: 'Revize talebi geri çekilsin mi?', ad: 'Geri çek', talep: (a) => a.__talepId || null },
    izinKaydet: { b: 'İzin', s: 'İzin kaydedilsin mi?', ad: 'Kaydet', satir: (a) => [['Tür', a.tur], ['Tarih', aralik(a.gunler)], ...(a.aciklama ? [['Açıklama', kisa(a.aciklama)]] : [])].filter((x) => x[1]) },
    izinOnayla: { b: 'İzin onayı', s: 'İzin onaylansın mı?', ad: 'Onayla' }, izinReddet: { b: 'İzni reddet', s: 'İzin reddedilsin mi?', ad: 'Reddet', satir: nedenSatir },
    izinGeriCek: { b: 'İzni geri çek', s: 'İzin geri çekilsin mi?', ad: 'Geri çek' }, izinKisalt: { b: 'İzni kısalt', s: 'İzin kısaltılsın mı?', ad: 'Kısalt', satir: (a) => [['Yeni son gün', takvimTarihYaz(a.yeniSon)]] },
    raporKaydet: { b: 'Sağlık raporu', s: 'Rapor kaydedilsin mi?', ad: 'Kaydet', satir: (a) => [['Tarih', takvimTarihYaz(a.ilkTarih) + ' – ' + takvimTarihYaz(a.sonTarih)], ...(a.aciklama ? [['Açıklama', kisa(a.aciklama)]] : [])] },
    raporReddet: { b: 'Raporu reddet', s: 'Rapor reddedilsin mi?', ad: 'Reddet', satir: nedenSatir },
    raporIptal: { b: 'Raporu iptal et', s: 'Rapor iptal edilsin mi?', ad: 'İptal et', satir: nedenSatir },
    // Dilim 80: toplu işlem (sanal komut; yalnız Onay.toplu ile çağrılır). Seçilen görevlere tek onayla aynı kişiyi ata / hepsini iptal et; tek tek hata toplanır.
    topluIslem: {
      b: 'Toplu işlem', s: (a) => a.tur === 'ATA' ? a.talepler.length + ' göreve ' + a.ad + ' atansın mı?' : a.tur === 'CIKAR' ? a.talepler.length + ' görevden ' + a.ad + ' çıkarılsın mı? (bugün ve sonraki günler)' : a.talepler.length + ' görev iptal edilsin mi?', ad: (a) => a.tur === 'ATA' ? 'Ata' : a.tur === 'CIKAR' ? 'Çıkar' : 'İptal et',
      satir: (a) => a.__ozet || [],
      calis: async (a, sus) => {
        const ek = sus ? { epostaYok: true } : {}; const r = { ok: 0, hata: [] };
        for (const id of a.talepler) {
          const kod = (a.kodlar && a.kodlar[id]) || String(id);
          try {
            if (a.tur === 'IPTAL') await ham('talepIptal', Object.assign({ id, neden: a.neden }, ek));
            else if (a.tur === 'CIKAR') await ham('atamaCikar', Object.assign({ talepId: id, sicil: a.sicil, neden: a.neden }, ek));
            else {
              const t = await ham('talepGetir', { id });
              const atamalar = t.gunler.filter((g) => (g.atananlar || []).length < g.kisi && !(g.atananlar || []).some((x) => x.sicil === a.sicil)).map((g) => ({ sicil: a.sicil, tarih: g.tarih, zaman: g.zaman }));
              if (!atamalar.length) { r.hata.push({ kod, mesaj: 'Atanacak boş gün yok' }); continue; }
              await ham('atamaOnayla', Object.assign({ talepId: id, atamalar, karar: 'REDDET' }, ek));
            }
            r.ok++;
          } catch (e) { r.hata.push({ kod, mesaj: (e && e.message) || String(e) }); }
        }
        return r;
      }
    },
    ikameGeriAl: { eposta: false, b: 'İkameyi geri al', s: 'İkame geri alınsın mı? Yerine atanan kişi bugün ve sonraki günlerden çıkarılır, eski kişi geri gelir; bildirim/e-posta gönderilmez.', ad: 'Geri al', talep: (a) => a.talepId || null, satir: (a) => a.__ozet || [] },
    adresListeSil: { eposta: false, b: 'Listeyi sil', s: 'Kayıtlı adres listesi silinsin mi?', ad: 'Sil' },
    haftalikOzetAyarKaydet: { eposta: false, b: 'Haftalık özet ayarları', s: 'Haftalık özet e-postası ayarları kaydedilsin mi?', ad: 'Kaydet', satir: (a) => a.__ozet || [] },
    talepYenidenAc: { b: 'Görevi yeniden aç', s: 'Atanamadı olarak kapanan görev tekrar Onay bekliyor durumuna alınsın mı?', ad: 'Yeniden aç' },
    epostaMuafKaydet: { eposta: false, b: 'E-posta muafiyeti', s: 'Bu kişiler hiçbir bilgilendirme e-postası almayacak (yetkileri ve uygulama içi bildirimleri sürer). Kaydedilsin mi?', ad: 'Kaydet', satir: (a) => a.__ozet || [] },
    haftalikOzetEkKaydet: { eposta: false, b: 'Ek kişiler', s: 'Ek alıcı listesi kaydedilsin mi? Bu kişiler her hafta tüm haftalık tabloyu alır.', ad: 'Kaydet', satir: (a) => a.__ozet || [] },
    haftalikOzetGonder: { eposta: false, b: 'Haftalık özeti şimdi gönder', s: 'Seçilen haftanın özet e-postaları alıcılara şimdi gönderilsin mi? Outlook hesabınızla gider; daha önce gönderilenlere tekrar gitmez.', ad: 'Gönder', satir: (a) => a.__ozet || [] },
    matrisEposta: { eposta: false, b: 'Tabloyu e-postayla gönder', s: 'Haftalık tablo yazılan adreslere e-postayla gönderilsin mi? Personel adları ve görev bilgileri kurum dışına çıkabilir; adresleri kontrol edin.', ad: 'Gönder', satir: (a) => a.__ozet || [] },
    atamaCikarmaGeriAl: { eposta: false, b: 'Çıkarmayı geri al', s: 'Görevden çıkarma geri alınsın mı? Bugün ve sonraki günler yeniden atanmış olur; bildirim/e-posta gönderilmez.', ad: 'Geri al', talep: (a) => a.talepId || null, satir: (a) => a.__ozet || [] },
    eskiKayitTemizle: { kosul: (a) => a.sadeceSay === false, eposta: false, b: 'Eski kayıtları sil', s: 'Eski e-posta kuyruğu kayıtları KALICI olarak silinsin mi? İşlem günlüğü silinmez.', ad: 'Sil', satir: (a) => a.__ozet || [] },
    sistemAyarKaydet: { eposta: false, b: 'Sistem ayarı', s: 'Ayar değiştirilsin mi? Bu işlem tüm kullanıcıları etkiler.', ad: 'Değiştir' },
    kadroEsitle: { eposta: false, b: 'Kadro eşitleme', s: "Özlük kadrosu bu sisteme eşitlensin mi? Yeni kişiler eklenir, ayrılanlar pasife alınır; hiçbir kayıt silinmez.", ad: 'Eşitle' },
    epostaTekrar: { b: 'Postaları tekrar gönder', s: (a) => (a.id ? 'Bu posta yeniden gönderilsin mi?' : 'Hatalı postaların hepsi yeniden gönderilsin mi?'), ad: 'Tekrar gönder' },
    raporOnayla: { b: 'Rapor onayı', s: 'Rapor onaylansın mı?', ad: 'Onayla', satir: (a) => [['Tarih', takvimTarihYaz(a.ilkTarih) + ' – ' + takvimTarihYaz(a.sonTarih)]] },
    raporDuzelt: { b: 'Rapor düzeltme', s: 'Rapor tarihleri düzeltilsin mi?', ad: 'Düzelt', satir: (a) => [['Yeni tarih', takvimTarihYaz(a.ilkTarih) + ' – ' + takvimTarihYaz(a.sonTarih)], ...nedenSatir(a)] },
  };
  const f = (v, a) => (typeof v === 'function' ? v(a) : v);

  async function talepSatirlari(id) {
    if (!id) return [];
    try {
      const t = await ham('talepGetir', { id });
      const yaz = [['Talep No', t.kod], ['Proje', [t.ana, t.alt || 'Genel', t.faaliyet].filter(Boolean).join(' › ')], ['Yerleşke', t.konum], ['Tarih', aralik(t.gunler)],
        ['Saat', String(t.saatBaslangic || '').slice(0, 5) + ' – ' + String(t.saatBitis || '').slice(0, 5)], ['Proje sorumlusu', t.sorumluAdi]];
      const kisiler = new Map(); (t.gunler || []).forEach((g) => (g.atananlar || []).forEach((x) => kisiler.set(x.sicil || x.ad, x.ad)));
      if (kisiler.size) yaz.push(['Atanan personel', [...kisiler.values()].slice(0, 6).join(', ') + (kisiler.size > 6 ? ' … (+' + (kisiler.size - 6) + ')' : '')]);
      return yaz;
    } catch (e) { return []; }
  }

  function kutu(t, cmd, a, satirlar) {
    return new Promise((bitir) => {
      const durum = h('div', { id: 'onay-durum', class: 'mesaj bilgi', role: 'status', hidden: true });
      const uyari = h('div', { id: 'onay-outlook', class: 'mesaj uyari', hidden: true }, h('strong', null, '✉ Outlook onayı gerekebilir. '),
        "Outlook'ta bir SINIFLANDIRMA / GİZLİLİK DERECESİ (güvenlik sınıfı) penceresi açılırsa seçimi yapıp onaylayın; sistem Outlook'tan yanıt bekliyor. ",
        h('button', { type: 'button', id: 'onay-outlook-one', onclick: async () => { try { const r = await ham('epostaOutlookOneGetir'); toast(r && r.bulundu ? "Outlook öne getirildi" : "Outlook penceresi bulunamadı", r && r.bulundu ? 'iyi' : 'uyari'); } catch (e) { /* önemli değil */ } } }, "Outlook'u öne getir"));
      const vazgec = h('button', { type: 'button', id: 'onay-vazgec', onclick: () => kapat(null, true) }, 'Vazgeç');
      const onay = h('button', { type: 'button', class: 'ana', id: 'onay-tamam', onclick: () => calis() }, f(t.ad, a) || 'Onayla');
      const epostaKutu = h('input', { type: 'checkbox', id: 'onay-eposta-gonder', checked: true });
      const epostaSatir = yon() && t.eposta !== false ? h('label', { id: 'onay-eposta-satir', style: 'display:flex;gap:8px;align-items:center;margin:10px 0 0;cursor:pointer' }, epostaKutu, 'Bilgilendirme e-postası gönder') : null;
      const tablo = h('table', { class: 'detay-tablo', style: 'width:100%' }, h('tbody', null, satirlar.filter((x) => x && x[1]).map(([k, v]) => h('tr', null, h('td', { style: 'color:var(--soluk);white-space:nowrap;vertical-align:top;padding:3px 12px 3px 0' }, k + ':'), h('td', { style: 'padding:3px 0' }, h('strong', null, String(v)))))));
      const govde = h('div', { id: 'onay-kutusu' }, tablo, h('div', { style: 'margin:14px 0 8px;font-weight:700;font-size:calc(15px * var(--yk,1))' }, f(t.s, a)), durum, uyari, epostaSatir, h('div', { class: 'satir', style: 'justify-content:flex-end;margin-top:10px' }, vazgec, onay));
      const perde = h('div', { class: 'perde', id: 'onay-perde' }, h('div', { class: 'pencere', role: 'alertdialog', 'aria-modal': 'true', 'aria-label': f(t.b, a) }, h('div', { class: 'pbas' }, h('h2', { style: 'margin:0' }, f(t.b, a))), h('div', { class: 'pgovde' }, govde)));
      let kilit = false;
      const esc = (e) => { if (e.key === 'Escape' && !kilit) kapat(null, true); };
      function kapat(sonuc, iptal) { document.removeEventListener('keydown', esc); perde.remove(); S.onayAcik = false; if (iptal) { const e = new Error('İşlem iptal edildi.'); e.iptal = true; bitir({ __hata: e }); } else bitir(sonuc); }
      function goster(metin, tur) { durum.hidden = false; durum.className = 'mesaj ' + (tur || 'bilgi'); durum.replaceChildren(metin); }
      async function calis() {
        if (kilit) return; kilit = true; onay.disabled = true; vazgec.disabled = true;
        goster('⏳ İşlem yapılıyor…');
        const sus = !!epostaSatir && !epostaKutu.checked;   // Yönetici işareti kaldırdıysa e-posta üretilmez ve gönderim beklenmez
        if (epostaSatir) epostaKutu.disabled = true;
        let sonuc;
        try { sonuc = t.calis ? await t.calis(a, sus) : await ham(cmd, sus ? Object.assign({}, sade(a), { epostaYok: true }) : sade(a)); } catch (e) { document.removeEventListener('keydown', esc); perde.remove(); S.onayAcik = false; bitir({ __hata: e }); return; }   // hata çağırana iletilir (null döndürülürse arayüz gerçek hatayı göremez)
        if (sus) { kapat(sonuc); return; }
        goster('✉ E-posta gönderiliyor…'); uyari.hidden = false;
        let sorun = '';
        try {
          const g = await ham('epostaGonder');
          if (g && g.hatali) sorun = 'Bazı postalar gönderilemedi' + (g.sonHata ? ': ' + g.sonHata : '') + '. Gönderim durumu penceresinden tekrar denenebilir.';
          for (let i = 0; i < 60 && !sorun; i++) {   // başka bir tur (zamanlayıcı) göndermeye başladıysa bitmesini bekle (en çok ~90 sn)
            const l = await ham('epostaBenim');
            const bek = (Array.isArray(l) ? l : []).filter((x) => x.durum === 'BEKLIYOR' || x.durum === 'GONDERILIYOR');
            if (!bek.length) break;
            await new Promise((r) => setTimeout(r, 1500));
          }
        } catch (e) { sorun = 'E-posta gönderimi tamamlanamadı: ' + (e.message || e); }
        if (sorun) {
          goster('⚠ İşlem yapıldı. ' + sorun, 'uyari');
          const kapatBtn = h('button', { type: 'button', class: 'ana', id: 'onay-kapat', onclick: () => kapat(sonuc) }, 'Kapat');
          onay.replaceWith(kapatBtn); vazgec.remove(); kapatBtn.focus(); return;
        }
        kapat(sonuc);
      }
      S.onayAcik = true;
      document.addEventListener('keydown', esc);
      document.body.append(perde);
      onay.focus();
    });
  }

  async function calistir(cmd, a) {
    const t = TANIM[cmd];
    const satirlar = [...(await talepSatirlari(t.talep ? t.talep(a || {}) : null)), ...(t.ozet ? t.ozet(a || {}) : []), ...(t.satir ? t.satir(a || {}) : []), ...((a && a.__ozet) || [])];
    const sonuc = await kutu(t, cmd, a || {}, satirlar);
    if (sonuc && sonuc.__hata) throw sonuc.__hata;
    return sonuc;
  }

  Kopru.cagir = function (cmd, args) {
    const t = TANIM[cmd], a = args || {};
    if (!t || a.__onaysiz || (t.kosul && !t.kosul(a)) || S.onayAcik) return ham(cmd, sade(a));
    return calistir(cmd, a);
  };
  return { TANIM, toplu: (a) => calistir('topluIslem', a) };
})();
