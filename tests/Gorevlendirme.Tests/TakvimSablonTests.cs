using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 45: Akademik Takvim .xlsx şablonu ile içe aktarma ayrıştırıcısı birbirine tam uyumlu olmalı; Excel sayısal tarihleri ve GG.AA.YYYY okunmalı.</summary>
public class TakvimSablonTests
{
    private static List<TakvimSatir> Oku(byte[] xlsx, int? yil = 2026) => TakvimCozumleyici.Oku(XlsxOkuyucu.Oku(xlsx), yil).Satirlar;
    private static List<TakvimSatir> Metin(string m) => TakvimCozumleyici.Oku(TakvimCozumleyici.MetinSatirlari(m), 2026).Satirlar;

    /// <summary>Dilim 46 hatası: köprü yanıtında alanlar PascalCase gidiyor, arayüz x.baslangic okuyup boş tarih gönderiyordu.</summary>
    [Fact]
    public void Kopru_yaniti_alan_adlari_arayuzun_bekledigi_kucuk_harfle_gider()
    {
        var o = TakvimCozumleyici.Oku(TakvimCozumleyici.MetinSatirlari("23.04.2026;Resmi Tatil;Tam Gün;Bayram"), 2026);
        var json = System.Text.Json.JsonSerializer.Serialize(new { satirlar = o.Satirlar, yil = o.Yil, mod = o.Mod });
        using var d = System.Text.Json.JsonDocument.Parse(json);
        var s0 = d.RootElement.GetProperty("satirlar")[0];
        foreach (var k in new[] { "sira", "baslangic", "bitis", "zaman", "tur", "ad", "yillik" }) Assert.True(s0.TryGetProperty(k, out _), k);
        Assert.Equal("2026-04-23", s0.GetProperty("baslangic").GetString());
    }

    [Theory]
    [InlineData("excel_kayitli_takvim.xlsx", 24)]
    [InlineData("uygulama_sablonu.xlsx", 3)]
    public void Kullanici_dosyalari_okunur(string ad, int adet)
    {
        var l = Oku(File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Fixtures", ad)));
        Assert.Equal(adet, l.Count);
        Assert.Equal("2026-01-01", l[0].Baslangic);
        Assert.All(l, x => Assert.False(string.IsNullOrEmpty(x.Baslangic)));
        Assert.Equal("TAM", l[0].Zaman);
        Assert.Equal("RESMI", l[0].Tur);
    }

    [Fact]
    public void Sablon_xlsx_yuklemede_gidis_donus_ayni_satirlari_verir()
    {
        var giris = new List<(DateTime, string, string, string)>
        {
            (new DateTime(2026, 4, 23), "Resmi Tatil", "Tam Gün", "Ulusal Egemenlik ve Çocuk Bayramı"),
            (new DateTime(2026, 10, 28), "İdari & Kurumsal Tatil", "Öğleden Sonra (ÖS)", "Cumhuriyet Bayramı Arifesi"),
            (new DateTime(2026, 12, 1), "Akademik Tatil", "Öğleden Önce (ÖÖ)", "Ara tatil \"özel\" & test"),
        };
        var l = Oku(TakvimSablonXlsx.Xlsx(2026, giris));
        Assert.Equal(3, l.Count);
        Assert.Equal(new[] { "2026-04-23", "2026-10-28", "2026-12-01" }, l.Select(x => x.Baslangic));
        Assert.Equal(new[] { "TAM", "OS", "OO" }, l.Select(x => x.Zaman));
        Assert.Equal(new[] { "RESMI", "IDARI", "AKADEMIK" }, l.Select(x => x.Tur));
        Assert.Equal("Ara tatil \"özel\" & test", l[2].Ad);
    }

    [Fact]
    public void Bos_sablon_yila_gore_ornek_satirlar_icerir_ve_okunur()
    {
        var l = Oku(TakvimSablonXlsx.Xlsx(2027, Array.Empty<(DateTime, string, string, string)>()));
        Assert.Equal(3, l.Count);
        Assert.Equal("2027-01-01", l[0].Baslangic);
        Assert.Equal("IDARI", l[2].Tur);
        Assert.Equal("OS", l[2].Zaman);
    }

    [Fact]
    public void Sablonda_tarih_gercek_excel_tarihi_ve_ilk_sayfa_veridir()
    {
        var l = XlsxOkuyucu.Oku(TakvimSablonXlsx.Xlsx(2026, new[] { (new DateTime(2026, 5, 19), "Resmi Tatil", "Tam Gün", "Gençlik Bayramı") }));
        Assert.Equal(new[] { "Tarih", "Tatil_Turu", "Zaman_Dilimi", "Aciklama" }, l[0]);
        Assert.Equal("2026-05-19", l[1][0]);       // sayısal seri + tarih biçimi → okuyucu ISO verir
        Assert.Equal(2, l.Count);                  // yönerge sayfası (2. sayfa) okunmaz
    }

    [Fact]
    public void Genel_bicimli_sayisal_tarih_de_okunur()
    {
        // Hücre biçimi "Genel" (tarih stili yok): Excel serisi 46324 = 29.10.2026
        var tablo = new List<List<string>> { new() { "Tarih", "Tatil_Turu", "Zaman_Dilimi", "Aciklama" }, new() { "46324", "Resmi Tatil", "Tam Gün", "Cumhuriyet" } };
        var l = Oku(MatrisExcel.Xlsx(tablo, "Takvim", 0, new HashSet<int> { 0 }));
        Assert.Single(l);
        Assert.Equal("2026-10-29", l[0].Baslangic);
    }

    [Theory]
    [InlineData("29.10.2026")]
    [InlineData("29.10.26")]
    [InlineData("9.10.2026", "2026-10-09")]
    [InlineData("29-10-2026")]
    [InlineData("29/10/2026")]
    [InlineData("2026-10-29")]
    [InlineData("2026-10-29T00:00:00")]
    [InlineData("2026-10-29T00:00:00.000Z")]
    [InlineData("29 Ekim 2026")]
    [InlineData("29 EKİM 2026 Perşembe")]
    [InlineData("29 ekim 2026")]
    [InlineData("46324")]
    [InlineData("46324,0")]
    [InlineData("46324.5")]
    [InlineData("'29.10.2026")]
    [InlineData("29.10.2026 ")]
    [InlineData(" 29.10.2026 ")]
    [InlineData("29.10.2026 14:30")]
    public void Tarih_yazimlari_ayni_gune_cevrilir(string girdi, string beklenen = "2026-10-29")
    {
        var l = Metin($"Tarih;Tatil_Turu;Zaman_Dilimi;Aciklama\r\n{girdi};Resmi Tatil;Tam Gün;X\r\n");
        Assert.Single(l);
        Assert.Equal(beklenen, l[0].Baslangic);
    }

    [Theory]
    [InlineData("31.02.2026")]
    [InlineData("30 Subat 2026")]
    [InlineData("Salı")]
    [InlineData("123")]
    public void Gecersiz_tarih_ham_metin_kalir_sunucu_reddeder(string girdi)
    {
        var l = Metin($"Tarih;Tatil_Turu;Zaman_Dilimi;Aciklama\r\n{girdi};Resmi Tatil;Tam Gün;X\r\n");
        Assert.Single(l);
        Assert.DoesNotMatch(@"^\d{4}-\d{2}-\d{2}$", l[0].Baslangic);
    }
}
