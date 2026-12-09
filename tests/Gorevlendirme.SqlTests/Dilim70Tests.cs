using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 70 (048): kapalı görevi kalıcı silme (yalnız Yönetici; açık görev silinmez; bağlı kayıtlar gider; denetim izi kalır).</summary>
public class Dilim70Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static int N(object? o) => Convert.ToInt32(o);
    private static RevizeService.GunGirdisi G(string t, int kisi = 1, string z = "TAM") => new(t, z, kisi);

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

    private static async Task<int> TalepAsync(Ortam o, params RevizeService.GunGirdisi[] gunler)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            gunler.Select(g => new TalepService.GunGirdisi(g.Tarih, g.Zaman, g.Kisi)).ToArray(), Array.Empty<string>(), true);
        return N(a.GetType().GetProperty("id")!.GetValue(a));
    }

    private static Task Ata(Ortam o, int talep, string sicil, string tarih, string zaman = "TAM") =>
        AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi(sicil, tarih, zaman) }, "REDDET");

    private static async Task<string> Durum(Ortam o, int id) => Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {id}")) ?? "";

    [SqlFact]
    public async Task Kapali_gorev_silinir_bagli_kayitlar_gider_acik_gorev_ve_denetim_izi_kalir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var acik = await TalepAsync(o, G(D(60)));                      // onay bekleyen: silinemez
        var red = await TalepAsync(o, G(D(61)));                       // reddedilecek
        var iptal = await TalepAsync(o, G(D(62)), G(D(63)));           // atanıp iptal edilecek
        var geri = await TalepAsync(o, G(D(64)));                      // geri çekilecek
        await AtamaService.ReddetAsync(o.Yonetici, red, "Uygun değil");
        await Ata(o, iptal, "1002", D(62)); await Ata(o, iptal, "1002", D(63));
        await RevizeService.IptalAsync(o.Yonetici, iptal, "Deneme verisi");
        await TalepService.GeriCekAsync(o.Sorumlu, geri);
        Assert.Equal("IPTAL", await Durum(o, iptal));

        Assert.Equal("yetki", await Kod(() => RevizeService.SilAsync(o.Sorumlu, red)));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.SilAsync(o.Yonetici, acik)));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.SilAsync(o.Yonetici, 999999)));

        var r = await RevizeService.SilAsync(o.Yonetici, iptal);
        Assert.Equal(1, N(r.GetType().GetProperty("silinen")!.GetValue(r)));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talepler WHERE id = {iptal}")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {iptal}")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {iptal}")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.bildirimler WHERE talep_id = {iptal}")));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'TALEP_SIL' AND nesne_id = N'{iptal}'")));
        Assert.Equal("ONAY_BEKLIYOR", await Durum(o, acik));

        var toplu = await RevizeService.SilAsync(o.Yonetici, null);     // kalan kapalılar: red + geri çekilen
        Assert.Equal(2, N(toplu.GetType().GetProperty("silinen")!.GetValue(toplu)));
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.talepler")));
        Assert.Equal("ONAY_BEKLIYOR", await Durum(o, acik));
    }
}
