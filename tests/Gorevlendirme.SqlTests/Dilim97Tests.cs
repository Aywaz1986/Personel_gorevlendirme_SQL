using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 97 (072): sp_personel_eposta_ara — yalnız Yönetici; aktif ve e-postası olan kişiler; ad ya da adrese göre.</summary>
public class Dilim97Tests
{
    [SqlFact]
    public async Task Personel_eposta_ara_yalniz_yonetici_aktif_ve_epostali_kisileri_bulur()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, eposta, aktif) VALUES
            (N'1002', N'Ahmet Sümbül', N'Teknik', N'ahmet.sumbul@ornek.kurum', 1),
            (N'1003', N'Ahmet Pasif', N'Teknik', N'pasif@ornek.kurum', 0),
            (N'1004', N'Ahmet Adressiz', N'Teknik', NULL, 1),
            (N'1005', N'Yönetici Kişi', N'Merkez', N'yonetici@ornek.kurum', 1);");
        var (hy, yon) = await t.KisiAsync();
        var (hs, saha) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{hs}', N'1002', 1);");
        var l = (System.Collections.IList)await TalepService.PersonelEpostaAraAsync(yon, "Ahmet");
        Assert.Single(l);   // pasif ve adressiz elenir
        Assert.Contains("ahmet.sumbul@ornek.kurum", l[0]!.ToString());
        Assert.Empty((System.Collections.IList)await TalepService.PersonelEpostaAraAsync(yon, "pasif@"));
        Assert.Empty((System.Collections.IList)await TalepService.PersonelEpostaAraAsync(yon, "A"));   // en az 2 harf
        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => TalepService.PersonelEpostaAraAsync(saha, "Ahmet"))).Code);
    }
}
