namespace Gorevlendirme;

public static class SemaCommands
{
    private static bool Tekrar(System.Text.Json.JsonElement a) => a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("tekrar", out var t) && t.ValueKind == System.Text.Json.JsonValueKind.True;

    public static void Register(CommandRegistry r)
    {
        // Sürüm kapısı: uygulama / asgari sürüm / şema sürümü. Sonuç AppState.Engel'e işlenir.
        r.Register("surumDurum", async (st, a) =>
        {
            var sql = st.RequireSql;
            var hedef = Migrator.Scripts().Max(s => s.Surum);
            var b = await SurumBilgisi.OkuAsync(sql);
            var s = Surum.Denetle(AppInfo.Version, b?.MinUygulamaSurumu, b?.SemaSurumu, hedef, b?.GuncellemeYolu);
            st.Engel = s.Engelle ? s.Mesaj : null;
            return (object?)new
            {
                durum = s.Durum, mesaj = s.Mesaj, engelle = s.Engelle,
                uygulama = AppInfo.Version, hedefSema = hedef,
                sema = b?.SemaSurumu, asgari = b?.MinUygulamaSurumu, ortam = b?.Ortam, hesap = b?.Hesap,
                pollingSaniye = b?.PollingSaniye ?? 30,
            };
        });

        // Yönetici (db_owner) yetkisi gerektirir; yetki yoksa SQL Server hata mesajı arayüze döner.
        r.Register("semaDurum", async (st, a) => await new Migrator(st.RequireSql).DurumAsync());
        r.Register("semaUygula", async (st, a) => await new Migrator(st.RequireSql).UygulaAsync(Args.B(a, "zorla")));
        r.Register("sistemAyarListe", async (st, a) => await SistemAyarService.ListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("sistemAyarKaydet", async (st, a) => await SistemAyarService.KaydetAsync(st.RequireSql, Args.S(a, "anahtar"), Args.S(a, "deger")), kapiGerekli: true);
        r.Register("eksikKontenjan", async (st, a) => await YonetimService.EksikKontenjanAsync(st.RequireSql, Args.I(a, "gun", 3)), kapiGerekli: true);
        r.Register("personelTakvim", async (st, a) => await YonetimService.PersonelTakvimAsync(st.RequireSql, Args.S(a, "sicil"), Args.I(a, "yil"), Args.I(a, "ay")), kapiGerekli: true);
        r.Register("atamaCikarmaGeriAl", async (st, a) => await YonetimService.CikarmaGeriAlAsync(st.RequireSql, Args.I(a, "talepId"), Args.S(a, "sicil"), Args.S(a, "zaman")), kapiGerekli: true);
        r.Register("ikameGeriAl", async (st, a) => await YonetimService.IkameGeriAlAsync(st.RequireSql, Args.I(a, "talepId"), Args.S(a, "sicil"), Args.S(a, "zaman")), kapiGerekli: true);
        r.Register("adresListeleri", async (st, a) => await YonetimService.AdresListeleriAsync(st.RequireSql), kapiGerekli: true);
        r.Register("adresListeKaydet", async (st, a) => await YonetimService.AdresListeKaydetAsync(st.RequireSql, Args.S(a, "ad"), Args.S(a, "adresler")), kapiGerekli: true);
        r.Register("adresListeSil", async (st, a) => await YonetimService.AdresListeSilAsync(st.RequireSql, Args.I(a, "id")), kapiGerekli: true);
        // Dilim 83: Pazartesi sabahı otomatik haftalık özet (yalnız Yönetici; sunucu denetler)
        r.Register("haftalikOzetAyar", async (st, a) => await HaftalikOzetService.AyarAsync(st.RequireSql), kapiGerekli: true);
        r.Register("haftalikOzetAyarKaydet", async (st, a) => await HaftalikOzetService.AyarKaydetAsync(st.RequireSql, Args.B(a, "acik"), Args.S(a, "saat"), Args.B(a, "sorumlu"), Args.B(a, "saha"), Args.B(a, "ek"), Args.B(a, "telafi")), kapiGerekli: true);
        r.Register("haftalikOzetEkListe", async (st, a) => await HaftalikOzetService.EkListeAsync(st.RequireSql), kapiGerekli: true);
        r.Register("haftalikOzetEkKaydet", async (st, a) => await HaftalikOzetService.EkKaydetAsync(st.RequireSql, a.TryGetProperty("liste", out var l) && l.ValueKind == System.Text.Json.JsonValueKind.Array ? l.EnumerateArray().Select(x => x.GetString() ?? "").ToList() : new List<string>()), kapiGerekli: true);
        r.Register("haftalikOzetGecmis", async (st, a) => await HaftalikOzetService.GecmisAsync(st.RequireSql), kapiGerekli: true);
        r.Register("haftalikOzetOnizle", async (st, a) => await HaftalikOzetService.OnizleAsync(st.RequireSql, HaftalikOzetService.HaftaDogrula(a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("hafta", out var hf) && hf.ValueKind == System.Text.Json.JsonValueKind.String ? hf.GetString() : null), Tekrar(a)), kapiGerekli: true);
        r.Register("haftalikOzetGonder", async (st, a) => await HaftalikOzetService.CalistirAsync(st.RequireSql, true, new OutlookGonderici().GonderHtmlAsync, HaftalikOzetService.HaftaDogrula(a.ValueKind == System.Text.Json.JsonValueKind.Object && a.TryGetProperty("hafta", out var hf2) && hf2.ValueKind == System.Text.Json.JsonValueKind.String ? hf2.GetString() : null), Tekrar(a)), kapiGerekli: true);
        r.Register("eskiKayitTemizle", async (st, a) => await YonetimService.TemizlikAsync(st.RequireSql, Args.I(a, "ay", 18), Args.B(a, "sadeceSay", true)), kapiGerekli: true);
        r.Register("sunucuDenetimi", async (st, a) => await SunucuDenetimi.CalistirAsync(st.RequireSql));
    }
}
