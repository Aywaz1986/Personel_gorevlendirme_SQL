// Köprü: C# tarafındaki adlandırılmış komutları çağırır. Ham SQL gönderilmez.
const Kopru = (() => {
  let sayac = 0;
  const bekleyen = new Map();
  const wv = window.chrome && window.chrome.webview;
  if (wv) {
    wv.addEventListener('message', (e) => {
      const r = e.data;
      const b = bekleyen.get(r.id);
      if (!b) return;
      bekleyen.delete(r.id);
      if (r.ok) b.cozum(r.data);
      else { const h = new Error(r.error || 'Hata'); h.kod = r.code; b.red(h); }
    });
  }
  // Dilim 92: salt-okuma komutları rozet yenilemesi tetiklemez; geri kalan (yazma) komut başarılı olunca üst rozetler anında yenilenir.
  const OKUMA = /^(ben|ping|nabiz|sayaclar|baglanti\w*|oturum\w*|arayuz\w*|talepIletisim|matris\w*|olay\w*|analiz\w*|denetim\w*)$|(Liste|Getir|Adlar|Ara|Durum|Ozet|Kontrol|Onizle|Adaylar|Bekleyenler|Kontenjan|Benim|Gunler|Surum|Indir|Excel|Html)$/;
  const kanca = { yazildi: null };   // kabuk (005) bağlar
  const yazmaMi = (cmd) => !OKUMA.test(cmd);
  function cagir(cmd, args) {
    return new Promise((cozum, red) => {
      if (!wv) { red(new Error('Bu sayfa yalnızca uygulama içinde çalışır.')); return; }
      const id = ++sayac;
      bekleyen.set(id, {
        cozum: (v) => { cozum(v); if (yazmaMi(cmd) && kanca.yazildi) { try { kanca.yazildi(cmd); } catch (e) { /* rozet yenilemesi işlemi bozmaz */ } } },
        red,
      });
      wv.postMessage({ id, cmd, args: args || {} });
    });
  }
  return { cagir, kanca };
})();
