using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 93 (070): revize e-postasına istenen değişiklikler ({revize_ozeti}) eklenir.</summary>
public class Dilim93Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");

    [SqlFact]
    public async Task Revize_talebi_epostasi_istenen_degisiklikleri_icerir()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, eposta) VALUES
            (N'1001', N'Erdem Efe', N'Proje', N'erdem@ornek.kurum'), (N'1002', N'Seda Aksu', N'Teknik', NULL), (N'1005', N'Yönetici Kişi', N'Merkez', N'yonetici@ornek.kurum');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);");
        var a = await TalepService.KaydetAsync(sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            new[] { new TalepService.GunGirdisi(D(5), "TAM", 1) }, Array.Empty<string>(), true);
        var id = Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
        await AtamaService.OnaylaAsync(yon, id, new[] { new AtamaService.AtamaGirdisi("1002", D(5), "TAM") }, "REDDET");
        await RevizeService.ReviziteAsync(sorumlu, id, null, null, "09:00", "17:00", new[] { new RevizeService.GunGirdisi(D(6), "OO", 2) }, "Saha saati değişti");
        var govde = Convert.ToString(await t.SkalerAsync("SELECT TOP (1) govde FROM gorev.eposta_kuyrugu WHERE tur = 'REVIZE_TALEP' AND alici_sicil = N'1005' ORDER BY id DESC")) ?? "";
        Assert.Contains("İstenen değişiklikler", govde);
        Assert.Contains("Saha saati değişti", govde);
        Assert.Contains("09:00 - 17:00", govde);
        Assert.Contains("ÖÖ (2 kişi)", govde);
        Assert.DoesNotContain("{revize_ozeti}", govde);
    }

    [SqlFact]
    public async Task Iptal_nedeni_talepte_saklanir()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Seda Aksu', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);");
        var a = await TalepService.KaydetAsync(sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            new[] { new TalepService.GunGirdisi(D(5), "TAM", 1) }, Array.Empty<string>(), true);
        var id = Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
        await AtamaService.OnaylaAsync(yon, id, new[] { new AtamaService.AtamaGirdisi("1002", D(5), "TAM") }, "REDDET");
        await RevizeService.IptalAsync(yon, id, "Kurum etkinliği ertelendi");
        Assert.Equal("Kurum etkinliği ertelendi", Convert.ToString(await t.SkalerAsync($"SELECT ret_nedeni FROM gorev.talepler WHERE id = {id}")));
    }
}
