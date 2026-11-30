namespace Gorevlendirme;

/// <summary>Dilim 43: Denetim Merkezi komutları. Listeler yalnız Yönetici içindir (sunucu denetler); olay yazma komutları her kayıtlı kullanıcıya açıktır.</summary>
public static class DenetimCommands
{
    private static string? Opt(System.Text.Json.JsonElement a, string k) =>
        a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty(k, out var v) && v.ValueKind == System.Text.Json.JsonValueKind.String ? v.GetString() : null;

    public static void Register(CommandRegistry r)
    {
        r.Register("denetimListe", async (st, a) => await DenetimService.ListeAsync(st.RequireSql, Opt(a, "bas"), Opt(a, "bit"), Opt(a, "katman"), Opt(a, "alan"), Opt(a, "tip"), Opt(a, "q"),
            Args.I(a, "ust", 1000), Args.B(a, "ac")), kapiGerekli: true);
        r.Register("denetimOzet", async (st, a) => await DenetimService.OzetAsync(st.RequireSql), kapiGerekli: true);
        r.Register("denetimKapsam", async (st, a) => await DenetimService.KapsamAsync(st.RequireSql), kapiGerekli: true);
        r.Register("olayTemizle", async (st, a) => await DenetimService.TemizleAsync(st.RequireSql, Args.S(a, "onay")), kapiGerekli: true);
        // Arayüzün 10 sn'lik tıklama/sekme yığını; kullanıcıyı sunucu yazar, içerik beyaz listeyle doğrulanır, alan değerleri (girilen veri) hiç gönderilmez.
        r.Register("olayToplu", async (st, a) => (object?)new { yazilan = await DenetimService.YiginYazAsync(st, a) }, kapiGerekli: true);
        // Oturum olayı: ac | yetkisiz | surum_red | kapat. Sürüm kapısı engelliyken de çalışır (reddedilen girişin izi kalsın).
        r.Register("oturumBildir", async (st, a) => (object?)new { kaydedildi = await DenetimService.OturumYazAsync(st, Args.S(a, "durum"), Opt(a, "ayrinti")) }, kapiGerekli: false);
    }
}
