using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 56 (039): rapor postaları, rapor göstergesi, her personel değişikliğinin ikameye düşmesi, arayüz ayarları veritabanında.</summary>
public class Dilim56Tests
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

    private static async Task<int> Kuyruk(Ortam o, int olay) => N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = {olay}"));
    private static byte[] Pdf => System.Text.Encoding.ASCII.GetBytes("%PDF-1.4 ornek rapor");

    [SqlFact]
    public async Task Rapor_yukleme_onay_ve_ret_postalari_kuyruga_duser_ve_gosterge_sayar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(71), "grip", Pdf, "rapor.pdf");
        var ida = N(a.GetType().GetProperty("id")!.GetValue(a));
        Assert.True(await Kuyruk(o, 17) >= 1);                                                  // Yöneticiye "onay bekliyor"
        Assert.Equal(1, N(((System.Collections.IDictionary)await SenaryoService.SayaclarAsync(o.Yonetici))["raporOnay"]));
        await IzinRaporService.RaporOnaylaAsync(o.Yonetici, ida, null, null);
        Assert.True(await Kuyruk(o, 18) >= 1);                                                  // rapor sahibine "onaylandı"
        var b = await IzinRaporService.RaporKaydetAsync(o.Saha2, null, D(75), D(76), "grip", Pdf, "rapor.pdf");
        var idb = N(b.GetType().GetProperty("id")!.GetValue(b));
        var onceki = await Kuyruk(o, 18);
        await IzinRaporService.RaporReddetAsync(o.Yonetici, idb, "Tarih ve belge uyuşmuyor");
        Assert.True(await Kuyruk(o, 18) > onceki);
    }

    [SqlFact]
    public async Task Gorevden_cikarilan_kisi_her_durumda_ikameye_duser_tek_kisilik_talep_dahil()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var tek = await TalepAsync(o, G(D(40)));
        await Ata(o, tek, "1002", D(40));
        await RevizeService.CikarAsync(o.Yonetici, tek, "1002", D(40), "TAM", "Görevden alındı");
        Assert.Equal("ONAY_BEKLIYOR", await Durum(o, tek));
        var liste = Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici));
        Assert.Contains(liste, x => P(x, "neden") == "GOREVDEN_CIKARILDI" && N(x.GetType().GetProperty("talepId")!.GetValue(x)) == tek);
        await RevizeService.IkameAsync(o.Yonetici, tek, "1002", "1006", null, "REDDET", null);
        Assert.Equal(1, await Aktif(o, tek, "1006"));
        Assert.DoesNotContain(Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici)), x => P(x, "neden") == "GOREVDEN_CIKARILDI");
    }

    [SqlFact]
    public async Task Arayuz_ayari_veritabaninda_saklanir_herkes_okur_yalniz_yonetici_yazar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var konum = ArayuzAyarService.KonumJson(10, 20, 300, 200);
        await ArayuzAyarService.YazAsync(o.Yonetici, "pencere", konum);
        Assert.Equal("yetki", await Kod(() => ArayuzAyarService.YazAsync(o.Saha1, "pencere", konum)));
        Assert.Equal("dogrulama", await Kod(() => ArayuzAyarService.YazAsync(o.Yonetici, "pencere", "{bozuk")));
        Assert.Equal("dogrulama", await Kod(() => ArayuzAyarService.YazAsync(o.Yonetici, "baska", "{}")));
        var oku = (System.Collections.IDictionary)(await ArayuzAyarService.OkuAsync(o.Saha1));
        Assert.NotNull(oku["pencere"]);
        Assert.Null(oku["logo"]);
        await ArayuzAyarService.YazAsync(o.Yonetici, "pencere", null);
        Assert.Null(((System.Collections.IDictionary)(await ArayuzAyarService.OkuAsync(o.Saha1)))["pencere"]);
    }

    [Fact]
    public void Logo_ve_konum_dogrulayicilari_sinir_degerleri_denetler()
    {
        const string png = "data:image/png;base64,iVBORw0KGgo=";
        Assert.Contains("\"boyut\":80", ArayuzAyarService.LogoJson(png, true, true, 8, 80));
        Assert.Throws<GorevException>(() => ArayuzAyarService.LogoJson(png, true, true, 8, 9));
        Assert.Throws<GorevException>(() => ArayuzAyarService.LogoJson(png, true, true, 1, 50));
        Assert.Throws<GorevException>(() => ArayuzAyarService.LogoJson("http://x/y.png", true, true, 8, 50));
    }
}
