using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Revizede sorumlu devri ve başka göreve atanan kişinin ikame listesine düşmesi (037).</summary>
public class Dilim54Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1, SqlService Saha2);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static int N(object? o) => Convert.ToInt32(o);
    private static RevizeService.GunGirdisi G(string t, int kisi = 1, string z = "TAM") => new(t, z, kisi);

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Ahmet Sümbül', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1006', N'Ali Örnek', N'Teknik'), (N'1007', N'Yeni Sorumlu', N'Proje');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        var (h2, saha2) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h2}', N'1006', 1);");
        return new Ortam(t, sorumlu, yon, saha1, saha2);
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
    private static async Task<int> Aktif(Ortam o, int id, string sicil) => N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'{sicil}' AND durum = 'AKTIF'"));
    private static async Task<int> Bildirim(SqlService s, string tur) => Liste(await AtamaService.BildirimListeAsync(s, true)).Count(x => P(x, "tur") == tur);

    [SqlFact]
    public async Task Revizede_sorumlu_devri_onayla_uygulanir_ve_gecersiz_istek_reddedilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)));
        await Ata(o, id, "1002", D(40));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ReviziteAsync(o.Sorumlu, id, null, null, null, null, null, null, "1001")));   // kendisi
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ReviziteAsync(o.Sorumlu, id, null, null, null, null, null, null, "9999")));   // kadroda yok
        var r = await RevizeService.ReviziteAsync(o.Sorumlu, id, null, null, null, null, null, "Sorumlu değişti", "1007");
        Assert.Equal("1001", Convert.ToString(await o.T.SkalerAsync($"SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = {id}")));      // henüz onaylanmadı
        await RevizeService.RevizeOnaylaAsync(o.Yonetici, N(r.GetType().GetProperty("id")!.GetValue(r)));
        Assert.Equal("1007", Convert.ToString(await o.T.SkalerAsync($"SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = {id}")));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.sorumlu_devir WHERE talep_id = {id} AND yeni_sicil = N'1007'")));
    }

    [SqlFact]
    public async Task Baska_goreve_atanan_kisinin_eski_gorevi_ikame_listesine_duser_ve_ikameyle_dolar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, G(D(40), 2));      // iki kişilik: biri çıkınca talep KISMEN_ATANDI kalır (tek kişilikte bekleyen talep havuzuna döner)
        await Ata(o, a, "1002", D(40)); await Ata(o, a, "1007", D(40));
        var b = await TalepAsync(o, G(D(40)));
        await AtamaService.OnaylaAsync(o.Yonetici, b, new[] { new AtamaService.AtamaGirdisi("1002", D(40), "TAM") }, "CIKAR");   // 1002 B'ye geçer, A'dan çıkar
        Assert.Equal(0, await Aktif(o, a, "1002"));
        var liste = Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici));
        Assert.Contains(liste, x => P(x, "neden") == "BASKA_GOREV" && Convert.ToInt32(x.GetType().GetProperty("talepId")!.GetValue(x)) == a);
        await RevizeService.IkameAsync(o.Yonetici, a, "1002", "1006", null, "REDDET", null);
        Assert.Equal(1, await Aktif(o, a, "1006"));
        Assert.DoesNotContain(Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici)), x => P(x, "neden") == "BASKA_GOREV");
    }
}
