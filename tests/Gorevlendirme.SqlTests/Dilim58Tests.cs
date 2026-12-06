using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 58 (040): yeni talep postasında/bildiriminde gerçek talep kodu (TLP-0-0000 hatası).</summary>
public class Dilim58Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1, SqlService Saha2);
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
        return Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
    }


    [SqlFact]
    public async Task Yeni_talep_postasinda_talep_kodu_gercek_numara_olur_TLP_0_0000_cikmaz()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)));
        var kod = Convert.ToString(await o.T.SkalerAsync($"SELECT kod FROM gorev.talepler WHERE id = {id}")) ?? "";
        Assert.DoesNotContain("-0-", kod);
        var sat = Convert.ToInt32(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE talep_id = {id}"));
        Assert.True(sat >= 1);
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE talep_id = {id} AND (konu LIKE N'%TLP-0-0000%' OR govde LIKE N'%TLP-0-0000%')")));
        Assert.Equal(sat, Convert.ToInt32(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE talep_id = {id} AND konu LIKE N'%{kod}%' AND govde LIKE N'%{kod}%'")));
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.bildirimler WHERE talep_id = {id} AND mesaj LIKE N'%TLP-0-0000%'")));
    }
}
