using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 95: haftalık özet e-postası için hafta seçimi (yalnız bu hafta / önümüzdeki hafta).</summary>
public class HaftalikOzetHaftaTests
{
    private static DateTime Pzt() { var b = DateTime.Today; return b.AddDays(-(((int)b.DayOfWeek + 6) % 7)); }

    [Fact]
    public void Bos_deger_bu_hafta_anlamina_gelir() => Assert.Null(HaftalikOzetService.HaftaDogrula(null));

    [Fact]
    public void Hafta_icindeki_herhangi_gun_pazartesiye_cekilir()
    {
        var sonraki = Pzt().AddDays(7);
        Assert.Equal(sonraki, HaftalikOzetService.HaftaDogrula(sonraki.AddDays(4).ToString("yyyy-MM-dd")));
        Assert.Equal(Pzt(), HaftalikOzetService.HaftaDogrula(Pzt().ToString("yyyy-MM-dd")));
    }

    [Theory]
    [InlineData(-7)]
    [InlineData(14)]
    public void Baska_hafta_reddedilir(int gun)
    {
        var e = Assert.Throws<GorevException>(() => HaftalikOzetService.HaftaDogrula(Pzt().AddDays(gun).ToString("yyyy-MM-dd")));
        Assert.Equal("dogrulama", e.Code);
    }

    [Fact]
    public void Gecersiz_tarih_reddedilir() =>
        Assert.Equal("dogrulama", Assert.Throws<GorevException>(() => HaftalikOzetService.HaftaDogrula("bozuk")).Code);
}
