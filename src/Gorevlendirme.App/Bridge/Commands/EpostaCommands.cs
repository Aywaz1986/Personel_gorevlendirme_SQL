namespace Gorevlendirme;

/// <summary>Otomatik e-posta komutları (Dilim 48). Ayar/liste yalnız Merkez Yönetici (sunucu denetler); gönderim herkesin kendi işlemleri içindir.</summary>
public static class EpostaCommands
{
    public static void Register(CommandRegistry r)
    {
        r.Register("epostaOzet", async (st, a) => await EpostaService.OzetAsync(st.RequireSql, OutlookGonderici.YoneticiMi()), kapiGerekli: true);
        r.Register("epostaListe", async (st, a) => await EpostaService.ListeAsync(st.RequireSql, Args.S(a, "durum")), kapiGerekli: true);
        r.Register("epostaTurListe", async (st, a) => await EpostaService.TurListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("epostaTurKaydet", async (st, a) =>
        {
            await EpostaService.TurKaydetAsync(st.RequireSql, Args.S(a, "tur"), Args.B(a, "acik"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaGenelKaydet", async (st, a) =>
        {
            await EpostaService.GenelKaydetAsync(st.RequireSql, Args.B(a, "acik"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaUstlen", async (st, a) =>
            (object?)new { adet = await EpostaService.UstlenAsync(st.RequireSql) }, kapiGerekli: true);
        r.Register("epostaGonder", async (st, a) =>
        {
            var o = await EpostaService.BekleyenleriGonderAsync(st.RequireSql, new OutlookGonderici());
            return (object?)new { gonderilen = o.Gonderilen, hatali = o.Hatali, durduruldu = o.Durduruldu, sonHata = o.SonHata };
        }, kapiGerekli: true);
    }
}
