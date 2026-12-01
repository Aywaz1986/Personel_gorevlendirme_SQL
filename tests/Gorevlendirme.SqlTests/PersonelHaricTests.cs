using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 47 (031): bölümden gelen rolü sicil bazında hariç tutma; istisna önceliği; KAPSAM DIŞI bölüm kapıdan geçmez.</summary>
public class PersonelHaricTests
{
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;

    [SqlFact]
    public async Task Haric_tutulan_kisi_bolum_rolunu_kaybeder_geri_alinca_doner()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (hy, yon) = await t.KisiAsync(); var (h1, k1) = await t.KisiAsync(); var (h2, k2) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, kullanici_adi) VALUES
            (N'1', N'Saha Kişi', N'Bölüm A', N'{h1}'), (N'2', N'Ofis Kişi', N'Bölüm A', N'{h2}'), (N'9', N'Yönetici', N'Merkez', N'{hy}');
            INSERT INTO gorev.rol_bolum_eslestirme (bolum, rol) VALUES (N'Bölüm A', N'SAHA');
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);");

        Assert.True((await KimlikService.BenAsync(k1)).Saha);
        Assert.True((await KimlikService.BenAsync(k2)).Saha);
        Assert.Equal("yetki", await Kod(() => KadroService.HaricKaydetAsync(k1, new[] { "2" }, true)));   // yalnız Merkez Yönetici
        Assert.Equal("dogrulama", await Kod(() => KadroService.HaricKaydetAsync(yon, new[] { "yok" }, true)));
        Assert.Equal("dogrulama", await Kod(() => KadroService.HaricKaydetAsync(yon, Array.Empty<string>(), true)));

        await KadroService.HaricKaydetAsync(yon, new[] { "2" }, true, "Ofis personeli, saha değil");
        var b2 = await KimlikService.BenAsync(k2);
        Assert.False(b2.Saha); Assert.False(b2.Kayitli);                                                  // başka istisnası yok: yetkisiz
        Assert.True((await KimlikService.BenAsync(k1)).Saha);                                             // diğer kişi etkilenmez
        Assert.Equal(1, Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.fn_rol_kisileri(N'SAHA') WHERE sicil_no = N'1'")));
        Assert.Equal(0, Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.fn_rol_kisileri(N'SAHA') WHERE sicil_no = N'2'")));   // saha listesinde yok
        Assert.Equal(0, Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.personel p WHERE p.sicil_no = N'2' AND EXISTS (SELECT 1 FROM gorev.fn_rol_kisileri(N'SORUMLU') r WHERE r.sicil_no = p.sicil_no)")));

        var liste = ((System.Collections.IEnumerable)await KadroService.ListeAsync(yon)).Cast<object>().ToList();
        bool Haric(string sicil) => liste.Any(r => Convert.ToString(r.GetType().GetProperty("sicilNo")!.GetValue(r)) == sicil && (bool)r.GetType().GetProperty("haric")!.GetValue(r)!);
        Assert.True(Haric("2")); Assert.False(Haric("1"));

        await KadroService.HaricKaydetAsync(yon, new[] { "2" }, false);                                    // geri dahil
        Assert.True((await KimlikService.BenAsync(k2)).Saha);
        Assert.Equal(1, Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.fn_rol_kisileri(N'SAHA') WHERE sicil_no = N'2'")));
        Assert.True(Convert.ToInt32(await t.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'HARIC'")) >= 2);
    }

    [SqlFact]
    public async Task Kisi_bazli_istisna_haric_tutmanin_onundedir_ve_kapsam_disi_bolum_kapidan_gecmez()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (hy, yon) = await t.KisiAsync(); var (h1, k1) = await t.KisiAsync(); var (h2, k2) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, kullanici_adi) VALUES
            (N'1', N'İstisnalı', N'Bölüm A', N'{h1}'), (N'2', N'Kapsam Dışı', N'Bölüm D', N'{h2}'), (N'9', N'Yönetici', N'Merkez', N'{hy}');
            INSERT INTO gorev.rol_bolum_eslestirme (bolum, rol) VALUES (N'Bölüm A', N'SAHA'), (N'Bölüm D', N'DISI');
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1', 1);");
        await KadroService.HaricKaydetAsync(yon, new[] { "1" }, true);
        Assert.True((await KimlikService.BenAsync(k1)).Saha);                                             // istisna önde
        Assert.False((await KimlikService.BenAsync(k2)).Kayitli);                                         // DISI bölüm: kayıtlı sayılmaz
    }
}
