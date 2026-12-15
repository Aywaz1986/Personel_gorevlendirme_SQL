namespace Gorevlendirme;

/// <summary>Kimlik, kadro, eşleştirme ve istisna komutları. Hepsi sürüm kapısına tabidir; yetkiyi sunucu denetler.</summary>
public static class KimlikCommands
{
    public static void Register(CommandRegistry r)
    {
        r.Register("ben", async (st, a) =>
        {
            var k = await KimlikService.BenAsync(st.RequireSql);
            var gorunumler = Gorunum.Liste(k.Yonetici, k.Sorumlu, k.Saha);
            return (object?)new
            {
                hesap = k.Hesap, kayitli = k.Kayitli, adiSoyadi = k.AdiSoyadi, sicilNo = k.SicilNo, bolum = k.Bolum,
                yonetici = k.Yonetici, sorumlu = k.Sorumlu, saha = k.Saha, kaynak = k.Kaynak,
                gorunumler, varsayilan = Gorunum.Varsayilan(gorunumler, Args.S(a, "tercih")),
            };
        }, kapiGerekli: true);

        r.Register("kadroOzet", async (st, a) => await KadroService.OzetAsync(st.RequireSql), kapiGerekli: true);
        r.Register("kadroListe", async (st, a) => await KadroService.ListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("kadroEsitle", async (st, a) => await KadroService.EsitleAsync(st.RequireSql), kapiGerekli: true);

        r.Register("eslestirmeListe", async (st, a) => await KadroService.EslestirmeListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("eslestirmeKaydet", async (st, a) =>
        {
            await KadroService.EslestirmeKaydetAsync(st.RequireSql, Args.S(a, "bolum"), Args.S(a, "rol"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);

        // Dilim 47: bölümden gelen rolü sicil bazında kaldır/geri ver (Bölüm 2 personel işaretleme)
        r.Register("eslestirmeHaricKaydet", async (st, a) =>
        {
            var liste = a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("sicilNolar", out var d) && d.ValueKind == System.Text.Json.JsonValueKind.Array
                ? d.EnumerateArray().Select(x => x.ValueKind == System.Text.Json.JsonValueKind.String ? x.GetString() ?? "" : x.ToString()).ToList() : new List<string>();
            await KadroService.HaricKaydetAsync(st.RequireSql, liste, Args.B(a, "haric"), Args.S(a, "aciklama"));
            return (object?)new { tamam = true, adet = liste.Count };
        }, kapiGerekli: true);

        r.Register("istisnaListe", async (st, a) => await KadroService.IstisnaListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("istisnaKaydet", async (st, a) =>
        {
            await KadroService.IstisnaKaydetAsync(st.RequireSql, Args.S(a, "hesap"), Args.S(a, "sicilNo"),
                Args.B(a, "yonetici"), Args.B(a, "sorumlu"), Args.B(a, "saha"), Args.B(a, "aktif", true), Args.S(a, "aciklama"), Args.B(a, "sahaListede", true));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("epostaEksikListe", async (st, a) => await YonetimService.EpostaEksikListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("epostaMuafListe", async (st, a) => await YonetimService.EpostaMuafListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("epostaMuafKaydet", async (st, a) => await YonetimService.EpostaMuafKaydetAsync(st.RequireSql, a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("liste", out var l) && l.ValueKind == System.Text.Json.JsonValueKind.Array ? l.EnumerateArray().Select(x => x.GetString() ?? "").ToList() : new List<string>()), kapiGerekli: true);
        r.Register("istisnaSil", async (st, a) =>
        {
            await KadroService.IstisnaSilAsync(st.RequireSql, Args.S(a, "hesap"));
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
    }
}
