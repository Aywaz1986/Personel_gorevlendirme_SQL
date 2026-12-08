using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 66 (044): çoklu Atanamadı, açıkta günler özeti, atanamayan günler raporu, GUN_ATANAMADI e-postası.</summary>
public class Dilim66Tests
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
    public async Task Coklu_atanamadi_tek_islemde_uygulanir_hatada_hicbiri_yazilmaz()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1), (D(41), 1), (D(42), 1), (D(43), 1));
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM") }, "REDDET");
        Assert.Equal("yetki", await Kod(() => RevizeService.GunAtanamadiCokluAsync(o.Sorumlu, a, new[] { (D(41), "TAM") }, "x")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.GunAtanamadiCokluAsync(o.Yonetici, a, new[] { (D(41), "TAM"), (D(40), "TAM") }, "x")));   // 40 dolu: hepsi geri
        Assert.Equal(4, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a}")));
        await RevizeService.GunAtanamadiCokluAsync(o.Yonetici, a, new[] { (D(41), "TAM"), (D(42), "TAM") }, "Personel yok");
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a}")));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {a}")));
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = N'1001' AND tur = 'GUN_ATANAMADI'")));   // tek bildirim
    }

    [SqlFact]
    public async Task Acikta_gunler_yalniz_yonetici_ve_atanamayan_raporu_kayitlari_listeler()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(2), 1), (D(3), 1));
        Assert.Equal("yetki", await Kod(() => SenaryoService.AciktaGunlerAsync(o.Sorumlu, 14)));
        Assert.Empty(Liste(await SenaryoService.AciktaGunlerAsync(o.Yonetici, 14)));   // henüz hiç atanmamış (onay bekliyor): "açıkta" sayılmaz
        await AtamaService.OnaylaAsync(o.Yonetici, a, new[] { new AtamaService.AtamaGirdisi("1002", D(2), "TAM") }, "REDDET");
        Assert.Single(Liste(await SenaryoService.AciktaGunlerAsync(o.Yonetici, 14)));
        await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(3), "TAM", "Personel yok");
        Assert.Empty(Liste(await SenaryoService.AciktaGunlerAsync(o.Yonetici, 14)));
        var r = Liste(await AnalizService.AtanamayanAsync(o.Yonetici, D(0), D(10), null));
        Assert.Single(r); Assert.Equal("Personel yok", P(r[0], "neden"));
    }

    [SqlFact]
    public async Task Atanamadi_bildirimi_e_posta_uretir_ve_talep_no_konumun_ustundedir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, (D(40), 1), (D(41), 1));
        await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(41), "TAM", "Personel yok");
        var govde = Convert.ToString(await o.T.SkalerAsync($"SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE talep_id = {a} AND olay_no = 19 ORDER BY id DESC")) ?? "";
        Assert.Contains("Talep No", govde);
        Assert.True(govde.IndexOf("Talep No", StringComparison.Ordinal) < govde.IndexOf("Konum", StringComparison.Ordinal));
    }
}
