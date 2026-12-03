using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 51 (035): kişi yalnız kendi gönderdiği postaları görür ve yalnız kendi hatalılarını tekrar sıraya alır.</summary>
public class EpostaTakipTests
{
    [SqlFact]
    public async Task Benim_yalniz_kendi_postalarimi_gosterir_tekrar_yalniz_kendi_hatalilarimi_alir()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (h1, k1) = await t.KisiAsync();
        var (h2, k2) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, eposta) VALUES (N'1', N'Alıcı', N'A', N'a@ornek.kurum');
            INSERT INTO gorev.eposta_kuyrugu (alici_sicil, alici_adres, konu, govde, durum, hata, gonderen) VALUES
              (N'1', N'a@ornek.kurum', N'k1', N'g', 'GONDERILDI', NULL, N'{h1}'),
              (N'1', N'a@ornek.kurum', N'k2', N'g', 'HATA', N'x', N'{h1}'),
              (N'1', N'a@ornek.kurum', N'k3', N'g', 'GONDERILIYOR', NULL, N'{h1}'),
              (N'1', N'a@ornek.kurum', N'k4', N'g', 'HATA', N'y', N'{h2}'),
              (N'1', N'a@ornek.kurum', N'k5', N'g', 'ATLANDI', N'adres yok', N'{h1}');");
        var benim = ((System.Collections.IList)await EpostaService.BenimAsync(k1)).Count;
        Assert.Equal(3, benim);                                   // ATLANDI listelenmez, başkasının satırı görünmez
        Assert.Equal(1, ((System.Collections.IList)await EpostaService.BenimAsync(k2)).Count);
        await EpostaService.TekrarAsync(k1, null);
        Assert.Equal("BEKLIYOR", Convert.ToString(await t.SkalerAsync("SELECT durum FROM gorev.eposta_kuyrugu WHERE konu = N'k2'")));
        Assert.Equal("HATA", Convert.ToString(await t.SkalerAsync("SELECT durum FROM gorev.eposta_kuyrugu WHERE konu = N'k4'")));   // başkasınınki değişmedi
        Assert.Equal(1, Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'EPOSTA_TEKRAR'")));
        await EpostaService.TekrarAsync(k1, Convert.ToInt32(await t.SkalerAsync("SELECT id FROM gorev.eposta_kuyrugu WHERE konu = N'k4'")));   // başkasının id'si: etkisiz
        Assert.Equal("HATA", Convert.ToString(await t.SkalerAsync("SELECT durum FROM gorev.eposta_kuyrugu WHERE konu = N'k4'")));
    }
}
