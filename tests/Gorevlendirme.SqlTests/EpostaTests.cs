using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 48 (032/033): Özlük'ten e-posta adresi, bildirim → kuyruk tetiği, tür/genel ayarlar, kuyruğun işlemi yapana bağlı alınması.</summary>
public class EpostaTests
{
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private static async Task<int> N(TestDb t, string sql) => Convert.ToInt32(await t.SkalerAsync(sql));
    private static string S(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";

    private sealed class Taklit : IPostaGonderici
    {
        public List<(string Adres, string Konu, string? Cc, string Govde)> Gidenler { get; } = new();
        public Func<int, PostaSonucu> Sonuc { get; set; } = _ => PostaSonucu.Tamam;
        public Task<PostaSonucu> GonderAsync(string adres, string konu, string govde, string? cc = null)
        {
            Gidenler.Add((adres, konu, cc, govde));
            return Task.FromResult(Sonuc(Gidenler.Count));
        }
    }

    private static async Task<(TestDb T, string Hesap, SqlService Kisi)> HazirAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (h, k) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, eposta) VALUES
            (N'1', N'Adresli Kişi', N'A', N'adresli@ornek.kurum'), (N'2', N'Adressiz Kişi', N'A', NULL);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{h}', N'1', 1);");
        return (t, h, k);
    }

    private static Task Bildirim(TestDb t, string sicil, string tur) =>
        t.ExecAsync($"INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'{sicil}', '{tur}', N'Deneme iletisi');");

    [SqlFact]
    public async Task Kadro_esitleme_ozlukten_eposta_alir_once_kurum_ici_sonra_genel()
    {
        await using var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        await t.DboTaklitKurAsync(); await t.OzlukKadroTaklitKurAsync(); await t.OzlukBenTaklitAsync("yonetici");
        var (h, yon) = await t.KisiAsync(ozlukRolu: true);
        await t.ExecAsync($"INSERT INTO gorev.kullanici_yetki_istisna (hesap, yonetici_mi) VALUES (N'{h}', 1);");
        await t.ExecAsync(@"INSERT INTO dbo.personeller (sicil_no, adi_soyadi, bolum, kullanici_adi, e_mail_int, e_mail) VALUES
            (N'1', N'Bir', N'A', N'bir', N'bir@ic.kurum', N'bir@genel.kurum'), (N'2', N'İki', N'A', N'iki', N'  ', N'iki@genel.kurum'),
            (N'3', N'Üç', N'A', N'uc', NULL, NULL);");
        await KadroService.EsitleAsync(yon);
        Assert.Equal("bir@ic.kurum", Convert.ToString(await t.SkalerAsync("SELECT eposta FROM gorev.personel WHERE sicil_no = N'1'")));
        Assert.Equal("iki@genel.kurum", Convert.ToString(await t.SkalerAsync("SELECT eposta FROM gorev.personel WHERE sicil_no = N'2'")));
        Assert.Null(await t.SkalerAsync("SELECT eposta FROM gorev.personel WHERE sicil_no = N'3'"));
        await t.ExecAsync("UPDATE dbo.personeller SET e_mail_int = N'yeni@ic.kurum' WHERE sicil_no = N'3';");   // sonradan eklenen adres bir sonraki eşitlemede gelir
        var r = await KadroService.EsitleAsync(yon);
        Assert.Equal("yeni@ic.kurum", Convert.ToString(await t.SkalerAsync("SELECT eposta FROM gorev.personel WHERE sicil_no = N'3'")));
        Assert.Equal(1, Convert.ToInt32(r.GetType().GetProperty("guncellenen")!.GetValue(r)));
    }

    [SqlFact]
    public async Task Bildirim_kuyruga_duser_adressiz_atlanir_kapali_tur_ve_genel_anahtar_uretmez()
    {
        var (t, _, kisi) = await HazirAsync(); await using var _t = t;
        await Bildirim(t, "1", "ATANDI"); await Bildirim(t, "2", "ATANDI");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'1' AND durum = 'BEKLIYOR' AND alici_adres = N'adresli@ornek.kurum'"));
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'2' AND durum = 'ATLANDI' AND hata LIKE N'%adresi yok%'"));
        Assert.Contains("Görev Atamanız Onaylandı", Convert.ToString(await t.SkalerAsync("SELECT konu FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'1'")));

        await t.ExecAsync("UPDATE gorev.eposta_tur_ayar SET acik = 0 WHERE tur = 'IZIN_ONAY';");
        await Bildirim(t, "1", "IZIN_ONAY");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'1'"));           // kapalı tür: yeni satır yok
        await t.ExecAsync("UPDATE gorev.sistem_ayarlari SET deger = N'0' WHERE anahtar = N'EPOSTA_BILDIRIM';");
        await Bildirim(t, "1", "ATANDI");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'1'"));           // genel kapalı: yeni satır yok
        var o = await EpostaService.OzetAsync(kisi);
        Assert.False((bool)o.GetType().GetProperty("genelAcik")!.GetValue(o)!);
    }

    [SqlFact]
    public async Task Kuyruk_yalniz_islemi_yapanin_bilgisayarina_verilir_gonderim_sonucu_yazilir()
    {
        var (t, hesap, kisi) = await HazirAsync(); await using var _t = t;
        var (_, baska) = await t.KisiAsync();
        await Bildirim(t, "1", "ATANDI"); await Bildirim(t, "1", "REVIZE_ONAY");
        await t.ExecAsync($"UPDATE gorev.eposta_kuyrugu SET gonderen = N'{hesap}' WHERE id = (SELECT MIN(id) FROM gorev.eposta_kuyrugu);");   // biri bu kişinin, diğeri başkasının işlemi

        var diger = new Taklit();
        var o0 = await EpostaService.BekleyenleriGonderAsync(baska, diger);
        Assert.Equal(0, o0.Gonderilen); Assert.Empty(diger.Gidenler);                                              // başkasının satırı alınmaz

        var tk = new Taklit();
        var o = await EpostaService.BekleyenleriGonderAsync(kisi, tk);
        Assert.Equal(1, o.Gonderilen); Assert.Equal(0, o.Hatali);
        Assert.Equal("adresli@ornek.kurum", tk.Gidenler.Single().Adres);
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum = 'GONDERILDI' AND gonderim IS NOT NULL"));
        var o2 = await EpostaService.BekleyenleriGonderAsync(kisi, tk);                                            // tekrar gönderilmez
        Assert.Equal(0, o2.Gonderilen); Assert.Single(tk.Gidenler);
    }

    [SqlFact]
    public async Task Gecici_hata_bes_denemede_HATA_olur_kalici_hata_kalanlari_durdurur_ustlen_geri_alir()
    {
        var (t, hesap, kisi) = await HazirAsync(); await using var _t = t;
        var (hy, yon) = await t.KisiAsync();
        await t.ExecAsync($"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES (N'9', N'Yönetici', N'M'); INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);");
        await Bildirim(t, "1", "ATANDI");
        await t.ExecAsync($"UPDATE gorev.eposta_kuyrugu SET gonderen = N'{hesap}';");
        var hatali = new Taklit { Sonuc = _ => new PostaSonucu("Geçici hata") };
        for (var i = 0; i < 5; i++) await EpostaService.BekleyenleriGonderAsync(kisi, hatali);
        Assert.Equal("HATA", Convert.ToString(await t.SkalerAsync("SELECT durum FROM gorev.eposta_kuyrugu")));
        Assert.Equal(5, hatali.Gidenler.Count);
        await EpostaService.BekleyenleriGonderAsync(kisi, hatali);
        Assert.Equal(5, hatali.Gidenler.Count);                                                                    // HATA durumu yeniden denenmez

        Assert.Equal("yetki", await Kod(() => EpostaService.UstlenAsync(kisi)));
        Assert.Equal(1, await EpostaService.UstlenAsync(yon));                                                     // Yönetici üstlenir
        Assert.Equal(0, await N(t, "SELECT deneme FROM gorev.eposta_kuyrugu"));
        var kalici = new Taklit { Sonuc = _ => new PostaSonucu("Outlook yok", true) };
        await Bildirim(t, "1", "ATANDI"); await Bildirim(t, "1", "REVIZE_ONAY");
        await t.ExecAsync($"UPDATE gorev.eposta_kuyrugu SET gonderen = N'{hy}';");
        var o = await EpostaService.BekleyenleriGonderAsync(yon, kalici);
        Assert.True(o.Durduruldu); Assert.Single(kalici.Gidenler);                                                 // ilk kalıcı hatada kalanlar denenmedi
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum = 'GONDERILIYOR'"));
    }

    [SqlFact]
    public async Task Ayar_ve_liste_komutlari_yalniz_yonetici_tur_dogrulanir()
    {
        var (t, _, kisi) = await HazirAsync(); await using var _t = t;
        var (hy, yon) = await t.KisiAsync();
        await t.ExecAsync($"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES (N'9', N'Yönetici', N'M'); INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);");
        Assert.Equal("yetki", await Kod(() => EpostaService.ListeAsync(kisi, null)));
        Assert.Equal("yetki", await Kod(() => EpostaService.TurListeAsync(kisi)));
        Assert.Equal("yetki", await Kod(() => EpostaService.TurKaydetAsync(kisi, "ATANDI", false)));
        Assert.Equal("yetki", await Kod(() => EpostaService.GenelKaydetAsync(kisi, false)));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.TurKaydetAsync(yon, "YOK_BOYLE_TUR", false)));

        await EpostaService.TurKaydetAsync(yon, "ATANDI", false);
        await Bildirim(t, "1", "ATANDI");
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu"));
        await EpostaService.TurKaydetAsync(yon, "ATANDI", true);
        await Bildirim(t, "1", "ATANDI");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu"));
        await EpostaService.GenelKaydetAsync(yon, false);
        await Bildirim(t, "1", "ATANDI");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu"));
        Assert.True(await N(t, "SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'EPOSTA_AYAR'") >= 3);
        var l = ((System.Collections.IEnumerable)await EpostaService.ListeAsync(yon, null)).Cast<object>().ToList();
        Assert.Single(l); Assert.Equal("BEKLIYOR", S(l[0], "durum"));
        var tur = ((System.Collections.IEnumerable)await EpostaService.TurListeAsync(yon)).Cast<object>().ToList();
        Assert.Contains(tur, x => S(x, "tur") == "ATANDI");
    }
}
