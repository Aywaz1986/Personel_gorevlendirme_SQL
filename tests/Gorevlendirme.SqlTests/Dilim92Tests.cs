using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 92 (069): sp_nabiz — hafif yoklama. Veri yazılınca islem işaretçisi artar, bildirim sayıları kişiye özeldir, kayıtsız kişi erişemez.</summary>
public class Dilim92Tests
{
    private static async Task<IDictionary<string, object?>> Nabiz(SqlService s) =>
        (IDictionary<string, object?>)(await SenaryoService.NabizAsync(s));

    [SqlFact]
    public async Task Nabiz_islem_isaretcisi_yazimla_artar_degismeyince_ayni_kalir_kayitsiz_erisemez()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1002', N'Seda Aksu', N'Teknik');");
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        var (_, kayitsiz) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);");

        var a = await Nabiz(yon); var b = await Nabiz(yon);
        Assert.Equal(Convert.ToInt64(a["islem"]), Convert.ToInt64(b["islem"]));   // değişiklik yok → aynı

        await t.ExecAsync("INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'TEST', N'x', N'1', N'nabız')");
        var c = await Nabiz(yon);
        Assert.True(Convert.ToInt64(c["islem"]) > Convert.ToInt64(b["islem"]));

        await t.ExecAsync("INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'1002', 'TEST', N'merhaba')");
        var s1 = await Nabiz(saha1); var y2 = await Nabiz(yon);
        Assert.Equal(1L, Convert.ToInt64(s1["okunmamis"]));   // yalnız kendi bildirimi
        Assert.Equal(0L, Convert.ToInt64(y2["okunmamis"]));
        Assert.True(Convert.ToInt64(s1["bildirim"]) > 0);

        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => SenaryoService.NabizAsync(kayitsiz))).Code);
    }
}
