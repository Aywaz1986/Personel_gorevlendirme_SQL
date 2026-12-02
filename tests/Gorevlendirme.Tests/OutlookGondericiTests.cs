using System.Runtime.InteropServices;
using Xunit;

namespace Gorevlendirme.Tests;

public class OutlookGondericiTests
{
    [Theory]
    [InlineData(unchecked((int)0x80080005))]
    [InlineData(unchecked((int)0x800401E3))]
    public void Yetki_uyusmazligi_kalici_hatadir_ve_yonlendirir(int hr)
    {
        var ex = new COMException("sunucu çalıştırılamadı", hr);
        Assert.True(OutlookGonderici.Kalici(ex));
        Assert.Contains("yetki", OutlookGonderici.Cevir(ex), StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void Outlook_kurulu_degil_kalicidir()
    {
        var ex = new COMException("sınıf kayıtlı değil", unchecked((int)0x80040154));
        Assert.True(OutlookGonderici.Kalici(ex));
        Assert.Contains("Outlook", OutlookGonderici.Cevir(ex));
    }

    [Fact]
    public void Diger_hatalar_gecicidir_mesaj_tek_satirdir()
    {
        var ex = new InvalidOperationException("satır1\r\nsatır2");
        Assert.False(OutlookGonderici.Kalici(ex));
        Assert.DoesNotContain('\n', OutlookGonderici.Cevir(ex));
    }

    [Fact]
    public void PostaSonucu_basari_ve_hata()
    {
        Assert.True(PostaSonucu.Tamam.Basarili);
        Assert.False(new PostaSonucu("x").Basarili);
    }
}
