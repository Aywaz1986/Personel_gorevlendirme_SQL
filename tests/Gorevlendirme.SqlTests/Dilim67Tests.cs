using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 66 (044): çoklu Atanamadı, açıkta günler özeti, atanamayan günler raporu, GUN_ATANAMADI e-postası.</summary>
public class Dilim67Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static int N(object? o) => Convert.ToInt32(o);

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Seda Aksu', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);");
        return new Ortam(t, sorumlu, yon, saha1);
    }

    private static async Task<int> TalepAsync(Ortam o, params (string t, int k)[] gunler)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            gunler.Select(g => new TalepService.GunGirdisi(g.t, "TAM", g.k)).ToArray(), Array.Empty<string>(), true);
        return N(a.GetType().GetProperty("id")!.GetValue(a));
    }

    [SqlFact]
    public async Task Gorev_tasinir_gunler_ve_atamalar_birlikte_kayar_hatalar_reddedilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1), (D(41), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM"), new AtamaService.AtamaGirdisi("1002", D(41), "TAM") }, "REDDET");
        Assert.Equal("yetki", await Kod(() => RevizeService.TasiAsync(o.Sorumlu, a, D(42), "x neden")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.TasiAsync(o.Yonetici, a, D(42), " ")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.TasiAsync(o.Yonetici, a, D(40), "aynı tarih")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.TasiAsync(o.Yonetici, a, D(-5), "geçmiş")));
        var r = await RevizeService.TasiAsync(o.Yonetici, a, D(41), "Saha hazır değil");   // 1 gün ileri: örtüşen kaydırma
        Assert.Equal(1, N(r.GetType().GetProperty("fark")!.GetValue(r)));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a} AND tarih IN ('{D(41)}','{D(42)}')")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a} AND tarih = '{D(40)}'")));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {a} AND durum = 'AKTIF' AND tarih IN ('{D(41)}','{D(42)}')")));
        Assert.Equal(D(42), Convert.ToDateTime(await o.T.SkalerAsync($"SELECT son_tarih FROM gorev.talepler WHERE id = {a}")).ToString("yyyy-MM-dd"));
        Assert.Equal("TAMAMEN_ATANDI", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {a}")));
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = N'1001' AND tur = 'GOREV_ERTELENDI'")));
    }

    [SqlFact]
    public async Task Yeni_tarihte_baska_gorevi_olan_kisinin_atamasi_cikarilir_gun_acikta_kalir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM") }, "REDDET");
        var b = await TalepAsync(o, (D(45), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, b, new[] { new AtamaService.AtamaGirdisi("1002", D(45), "TAM") }, "REDDET");
        var r = await RevizeService.TasiAsync(o.Yonetici, a, D(45), "Ertelendi");
        Assert.Equal(1, N(r.GetType().GetProperty("cakisan")!.GetValue(r)));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {a} AND durum = 'AKTIF'")));
        Assert.Equal("ONAY_BEKLIYOR", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {a}")));
    }

    [SqlFact]
    public async Task Sorumlu_erteleme_revizesi_ister_yonetici_onaylayinca_atamalar_kayar_fazlalik_cikmaz()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1), (D(41), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM"), new AtamaService.AtamaGirdisi("1002", D(41), "TAM") }, "REDDET");
        var kayik = new[] { new RevizeService.GunGirdisi(D(42), "TAM", 1), new RevizeService.GunGirdisi(D(43), "TAM", 1) };
        var r = await RevizeService.ReviziteAsync(o.Sorumlu, a, null, null, null, null, kayik, "Saha hazır değil");
        var id = N(r.GetType().GetProperty("id")!.GetValue(r));
        Assert.Equal("BEKLIYOR", P(r, "durum"));
        Assert.Empty(Liste(await RevizeService.FazlalikAsync(o.Yonetici, id)));   // saf kaydırma: kişi çıkarma sorusu yok
        await RevizeService.RevizeOnaylaAsync(o.Yonetici, id);
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {a} AND durum = 'AKTIF' AND tarih IN ('{D(42)}','{D(43)}')")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a} AND tarih IN ('{D(40)}','{D(41)}')")));
        Assert.Equal("ONAYLANDI", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.revize_talepleri WHERE id = {id}")));
        Assert.Empty(Liste(await RevizeService.RevizeListeAsync(o.Yonetici, null, "BEKLIYOR")));   // bekleyen listede kalmaz
    }

    [SqlFact]
    public async Task Gun_sayisi_degisen_liste_kaydirma_sayilmaz_ve_yonetici_dogrudan_ertelerse_uygulanir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1), (D(41), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM") }, "REDDET");
        // Yönetici doğrudan 3 gün ileri alır (revize yöneticide anında uygulanır)
        await RevizeService.ReviziteAsync(o.Yonetici, a, null, null, null, null, new[] { new RevizeService.GunGirdisi(D(43), "TAM", 1), new RevizeService.GunGirdisi(D(44), "TAM", 1) }, "Erteleme");
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {a} AND durum = 'AKTIF' AND tarih = '{D(43)}'")));
        Assert.Equal(D(44), Convert.ToDateTime(await o.T.SkalerAsync($"SELECT son_tarih FROM gorev.talepler WHERE id = {a}")).ToString("yyyy-MM-dd"));
        // Gün sayısı değişen liste kaydırma değildir: atanmış gün kaldırılıyorsa eski kural (reddedilir)
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ReviziteAsync(o.Yonetici, a, null, null, null, null, new[] { new RevizeService.GunGirdisi(D(44), "TAM", 1) }, "x")));
    }

    private static string Json(object o) => System.Text.Json.JsonSerializer.Serialize(o);

    [SqlFact]
    public async Task Haftalik_ozette_gorevi_yonet_yetkisi_guncel_sorumluya_gecer()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(1), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(1), "TAM") }, "REDDET");
        var hafta = D(1);
        Assert.Contains("\"yonetilebilir\":true", Json(await MatrisService.HaftaAsync(o.Sorumlu, hafta, null, null, null, true)));
        Assert.Contains("\"yonetilebilir\":true", Json(await MatrisService.HaftaAsync(o.Yonetici, hafta, null, null, null, true)));
        Assert.Contains("\"yonetilebilir\":false", Json(await MatrisService.HaftaAsync(o.Saha1, hafta, null, null, null, true)));
        await RevizeService.DevretAsync(o.Yonetici, a, "1002", "Devir");   // yeni sorumlu 1002
        Assert.Contains("\"yonetilebilir\":true", Json(await MatrisService.HaftaAsync(o.Saha1, hafta, null, null, null, true)));
        Assert.Contains("\"yonetilebilir\":true", Json(await MatrisService.HaftaAsync(o.Sorumlu, hafta, null, null, null, true)));   // talebi açan kişi (mevcut kural, fn_talep_yetkili) yönetmeye devam eder
    }

    [SqlFact]
    public async Task Gorev_ertelendi_bildirimi_merkezi_sablondan_eposta_uretir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE olay_no = 20 AND acik = 1")));
        Assert.Equal(20, N(await o.T.SkalerAsync("SELECT olay_no FROM gorev.eposta_tur_ayar WHERE tur = 'GOREV_ERTELENDI'")));
        var a = await TalepAsync(o, (D(40), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM") }, "REDDET");
        await RevizeService.TasiAsync(o.Yonetici, a, D(45), "Saha hazır değil");
        var govde = Convert.ToString(await o.T.SkalerAsync($"SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE talep_id = {a} AND olay_no = 20 ORDER BY id DESC")) ?? "";
        Assert.Contains("GÖREV ERTELENDİ", govde);
        Assert.Contains("Talep No", govde);
        Assert.True(govde.IndexOf("Talep No", StringComparison.Ordinal) < govde.IndexOf("Konum", StringComparison.Ordinal));
    }
}
