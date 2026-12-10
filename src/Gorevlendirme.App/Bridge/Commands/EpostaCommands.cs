namespace Gorevlendirme;

/// <summary>Otomatik e-posta komutları (Dilim 48). Ayar/liste yalnız Merkez Yönetici (sunucu denetler); gönderim herkesin kendi işlemleri içindir.</summary>
public static class EpostaCommands
{
    /// <summary>Kısayolun postada nasıl bir bağlantıya dönüşeceğini gösterir (Dilim 71): baglanti null ise postada tıklanır bağlantı ÇIKMAZ.</summary>
    private static object KisayolOnizle(string? deger, bool tamam = false) => new { deger = deger ?? "", baglanti = PostaBicim.Href(deger), tamam };

    public static void Register(CommandRegistry r)
    {
        r.Register("epostaOzet", async (st, a) => await EpostaService.OzetAsync(st.RequireSql, OutlookGonderici.YoneticiMi()), kapiGerekli: true);
        r.Register("epostaListe", async (st, a) => await EpostaService.ListeAsync(st.RequireSql, Args.S(a, "durum")), kapiGerekli: true);
        r.Register("epostaGenelKaydet", async (st, a) =>
        {
            await EpostaService.GenelKaydetAsync(st.RequireSql, Args.B(a, "acik"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaKisayol", async (st, a) => (object?)KisayolOnizle(await EpostaService.KisayolOkuAsync(st.RequireSql)), kapiGerekli: true);
        r.Register("epostaKisayolKaydet", async (st, a) =>
        {
            await EpostaService.KisayolKaydetAsync(st.RequireSql, Args.S(a, "deger"));
            return (object?)KisayolOnizle(await EpostaService.KisayolOkuAsync(st.RequireSql), true);
        }, kapiGerekli: true);
        r.Register("epostaOlayListe", async (st, a) => await EpostaService.OlayListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("epostaOlayKaydet", async (st, a) =>
        {
            await EpostaService.OlayKaydetAsync(st.RequireSql, Args.I(a, "olay"), Args.S(a, "konu"), Args.S(a, "govde"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaOlaySifirla", async (st, a) =>
        {
            await EpostaService.OlaySifirlaAsync(st.RequireSql, Args.I(a, "olay"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaOlayAc", async (st, a) =>
        {
            await EpostaService.OlayAcAsync(st.RequireSql, a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("olay", out var o) && o.TryGetInt32(out var n) ? n : null, Args.B(a, "acik"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaCcKaydet", async (st, a) =>
        {
            await EpostaService.CcKaydetAsync(st.RequireSql, Args.I(a, "olay"), a.TryGetProperty("liste", out var l) ? l.GetRawText() : "[]");
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaAliciKaydet", async (st, a) =>
        {
            await EpostaService.AliciKaydetAsync(st.RequireSql, Args.I(a, "olay"), a.TryGetProperty("liste", out var l) ? l.GetRawText() : "[]", !a.TryGetProperty("standart", out var sd) || sd.ValueKind != System.Text.Json.JsonValueKind.False);
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaUstlen", async (st, a) =>
            (object?)new { adet = await EpostaService.UstlenAsync(st.RequireSql) }, kapiGerekli: true);
        r.Register("epostaBenim", async (st, a) => await EpostaService.BenimAsync(st.RequireSql), kapiGerekli: true);
        r.Register("epostaTekrar", async (st, a) =>
        {
            await EpostaService.TekrarAsync(st.RequireSql, a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("id", out var i) && i.TryGetInt32(out var n) ? n : null);
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaOutlookOneGetir", (st, a) => Task.FromResult((object?)new { bulundu = OutlookPencere.OneGetir() }), kapiGerekli: true);
        r.Register("epostaDurum", (st, a) =>
        {
            var d = OutlookTani.Denetle();
            return Task.FromResult((object?)new { seviye = d.Seviye, metin = d.Metin, uygulamaYonetici = d.UygulamaYonetici, outlookCalisiyor = d.OutlookCalisiyor, outlookYonetici = d.OutlookYonetici });
        }, kapiGerekli: true);
        r.Register("epostaTani", async (st, a) =>
        {
            var s = await OutlookTani.CalistirAsync();
            return (object?)new
            {
                uygulamaYonetici = s.UygulamaYonetici, outlookCalisiyor = s.OutlookCalisiyor, outlookYonetici = s.OutlookYonetici, hesap = s.Hesap,
                gonderildi = s.Gonderildi, sureMs = s.SureMs, hata = s.Hata, zamanasimi = s.Zamanasimi, yorum = OutlookTani.Yorum(s), yetkiDusurme = YetkiDusurucu.SonDurum(),
            };
        }, kapiGerekli: true);
        r.Register("epostaGonder", async (st, a) =>
        {
            var o = await EpostaService.BekleyenleriGonderAsync(st.RequireSql, new OutlookGonderici());
            return (object?)new { gonderilen = o.Gonderilen, hatali = o.Hatali, durduruldu = o.Durduruldu, sonHata = o.SonHata };
        }, kapiGerekli: true);
    }
}
