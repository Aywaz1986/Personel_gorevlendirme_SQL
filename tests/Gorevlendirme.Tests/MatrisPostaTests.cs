using Xunit;

namespace Gorevlendirme.Tests;

public class MatrisPostaTests
{
    private static readonly DateTime Pzt = new(2026, 12, 14);

    private static List<List<string>> Tablo() => new()
    {
        new() { "Sicil", "Personel", "Bölüm", "Pzt 14.12.2026", "Sal 15.12.2026" },
        new() { "1001", "Ornek <Kisi>", "Bölüm A", "Tam gün: Proje › Faaliyet (TLP-1)\nOO: Ikinci (TLP-2)", "" },
        new() { "1002", "Başka", "Bölüm B", "Tam gün: İzin (IZN-1)", "Tam gün: Rapor (RPR-1)" },
    };

    [Fact]
    public void Html_baslik_hafta_araligi_ve_satirlari_icerir()
    {
        var h = MatrisPosta.Html(Pzt, Tablo());
        Assert.Contains("14.12.2026 – 20.12.2026", h);
        Assert.Contains("Pzt 14.12.2026", h);
        Assert.Contains("Ornek &lt;Kisi&gt;", h);   // kod enjeksiyonu yok
        Assert.DoesNotContain("<Kisi>", h);
        Assert.Contains("(TLP-1)<br>OO: Ikinci", h);   // hücre içi satır sonu
    }

    [Fact]
    public void Html_hucre_renkleri_gorev_izin_rapor_bos()
    {
        var h = MatrisPosta.Html(Pzt, Tablo());
        Assert.Contains("#dbeafe", h);
        Assert.Contains("#fef3c7", h);
        Assert.Contains("#fee2e2", h);
        Assert.Contains("#f3f4f6", h);
    }

    [Fact]
    public void Html_not_kodlanir_ve_bos_tablo_mesaj_verir()
    {
        Assert.Contains("&lt;b&gt;x", MatrisPosta.Html(Pzt, Tablo(), "<b>x"));
        Assert.Contains("gösterilecek personel yok", MatrisPosta.Html(Pzt, new() { new() { "Sicil" } }));
    }

    [Theory]
    [InlineData("a@b.com; c@d.org", 2)]
    [InlineData("a@b.com,a@b.com\nc@d.org", 2)]
    [InlineData("  ", 0)]
    public void Adresler_ayristirilir(string ham, int beklenen)
    {
        var l = MatrisPosta.Adresler(ham, false);
        Assert.Equal(beklenen, l.Count);
    }

    [Theory]
    [InlineData("kotu")]
    [InlineData("a@b")]
    [InlineData("a@b.com; <x>@y.com")]
    public void Adresler_gecersizi_reddeder(string ham) => Assert.Throws<GorevException>(() => MatrisPosta.Adresler(ham, true));

    [Fact]
    public void Adresler_zorunluysa_bos_reddedilir_ve_sinir_vardir()
    {
        Assert.Throws<GorevException>(() => MatrisPosta.Adresler("", true));
        var cok = string.Join(";", Enumerable.Range(0, MatrisPosta.EnFazlaAdres + 1).Select(i => "k" + i + "@x.com"));
        Assert.Throws<GorevException>(() => MatrisPosta.Adresler(cok, true));
    }
}
