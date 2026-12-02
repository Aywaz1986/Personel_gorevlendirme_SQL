using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 47 (030): vekâleten açılan talepte talep sahibi (Proje Sorumlusu) VE açan hesap aynı yönetim yetkisine sahiptir; üçüncü kişi yetkisizdir.</summary>
public class TalepYetkiTests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static int N(object? o) => Convert.ToInt32(o);
    private static int Id(object o) => N(o.GetType().GetProperty("id")!.GetValue(o));
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";

    private sealed record Ortam(TestDb T, SqlService Vekil, SqlService Sahip, SqlService Ucuncu, SqlService Yonetici);

    /// <summary>Vekil = 1001 (talebi açan), Sahip = 1007 (talepte tanımlı Proje Sorumlusu), Üçüncü = 1008 (ilgisiz Sorumlu).</summary>
    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Vekil Kişi', N'Proje'), (N'1002', N'Ahmet Sümbül', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez'),
            (N'1007', N'Talep Sahibi', N'Proje'), (N'1008', N'Üçüncü Sorumlu', N'Proje');");
        var (hv, vekil) = await t.KisiAsync(); var (hs, sahip) = await t.KisiAsync();
        var (hu, ucuncu) = await t.KisiAsync(); var (hy, yon) = await t.KisiAsync();
        var (h1, _) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hv}', N'1001', 1), (N'{hs}', N'1007', 1), (N'{hu}', N'1008', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);");
        return new Ortam(t, vekil, sahip, ucuncu, yon);
    }

    /// <summary>1001 (vekil), 1007 adına gönderilmiş vekâleten talep açar.</summary>
    private static async Task<int> VekaletenAsync(Ortam o, params string[] gunler) =>
        Id(await TalepService.KaydetAsync(o.Vekil, null, "1007", "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            gunler.Select(g => new TalepService.GunGirdisi(g, "TAM", 1)).ToArray(), Array.Empty<string>(), true));

    private static Task Ata(Ortam o, int talep, string tarih) =>
        AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi("1002", tarih, "TAM") }, "REDDET");

    private static async Task<string> Durum(Ortam o, int id) => Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {id}")) ?? "";

    [SqlFact]
    public async Task Vekil_ve_talep_sahibi_geri_cekebilir_ucuncu_kisi_cekemez()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await VekaletenAsync(o, D(40)); var b = await VekaletenAsync(o, D(41));
        Assert.Equal("yetki", await Kod(() => TalepService.GeriCekAsync(o.Ucuncu, a)));
        await TalepService.GeriCekAsync(o.Sahip, a);        // talepte tanımlı Proje Sorumlusu
        await TalepService.GeriCekAsync(o.Vekil, b);        // talebi açan
        Assert.NotEqual("ONAY_BEKLIYOR", await Durum(o, a));
        Assert.NotEqual("ONAY_BEKLIYOR", await Durum(o, b));
    }

    [SqlFact]
    public async Task Iptal_ve_erken_bitis_hem_sahip_hem_vekil_icin_calisir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await VekaletenAsync(o, D(40), D(41), D(42)); var b = await VekaletenAsync(o, D(50), D(51), D(52));
        foreach (var id in new[] { a, b }) { await Ata(o, id, id == a ? D(40) : D(50)); }
        Assert.Equal("yetki", await Kod(() => RevizeService.IptalAsync(o.Ucuncu, a, "yetkisiz iptal")));
        Assert.Equal("yetki", await Kod(() => RevizeService.ErkenBitirAsync(o.Ucuncu, a, D(41), "yetkisiz")));
        await RevizeService.ErkenBitirAsync(o.Sahip, a, D(41), "Sahip erken bitirdi");
        await RevizeService.ErkenBitirAsync(o.Vekil, b, D(51), "Vekil erken bitirdi");
        await RevizeService.IptalAsync(o.Vekil, a, "Vekil iptal etti");
        await RevizeService.IptalAsync(o.Sahip, b, "Sahip iptal etti");
        Assert.Equal("IPTAL", await Durum(o, a));
        Assert.Equal("IPTAL", await Durum(o, b));
    }

    [SqlFact]
    public async Task Revize_iste_listele_geri_cek_hem_sahip_hem_vekil_icin_calisir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await VekaletenAsync(o, D(40), D(41));
        await Ata(o, id, D(40));
        Assert.Equal("yetki", await Kod(() => RevizeService.ReviziteAsync(o.Ucuncu, id, "Yeni metin", null, null, null, null, "yetkisiz")));
        var r1 = await RevizeService.ReviziteAsync(o.Vekil, id, "Vekil metni", null, null, null, null, "içerik değişti");
        var rid1 = Id(r1);
        Assert.Single(Liste(await RevizeService.RevizeListeAsync(o.Sahip, id, "BEKLIYOR")));     // sahip vekilin revizesini görür
        Assert.Single(Liste(await RevizeService.RevizeListeAsync(o.Vekil, id, "BEKLIYOR")));
        Assert.Empty(Liste(await RevizeService.RevizeListeAsync(o.Ucuncu, id, "BEKLIYOR")));    // ilgisiz Sorumlu görmez
        await RevizeService.RevizeGeriCekAsync(o.Sahip, rid1);                                   // sahip, vekilin revizesini geri çekebilir
        var r2 = await RevizeService.ReviziteAsync(o.Sahip, id, "Sahip metni", null, null, null, null, "değişti");
        await RevizeService.RevizeGeriCekAsync(o.Vekil, Id(r2));                                 // vekil, sahibin revizesini geri çekebilir
        Assert.Empty(Liste(await RevizeService.RevizeListeAsync(o.Sahip, id, "BEKLIYOR")));
    }

    [SqlFact]
    public async Task Iletisim_ve_devir_listesi_vekile_de_acik()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await VekaletenAsync(o, D(40));
        await Ata(o, id, D(40));
        Assert.Equal("yetki", await Kod(() => SenaryoService.IletisimAsync(o.Ucuncu, id)));
        await SenaryoService.IletisimAsync(o.Sahip, id);
        await SenaryoService.IletisimAsync(o.Vekil, id);
        Assert.Equal("yetki", await Kod(() => RevizeService.DevirListeAsync(o.Ucuncu, id)));
        await RevizeService.DevirListeAsync(o.Sahip, id);
        await RevizeService.DevirListeAsync(o.Vekil, id);
    }
}
