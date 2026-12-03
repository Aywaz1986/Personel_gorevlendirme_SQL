using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 50: yönetici olarak açılan uygulamanın normal yetkiyle yeniden başlatma kararı (süreç başlatmadan).</summary>
public class YetkiDusurucuTests
{
    private static readonly DateTime Simdi = new(2026, 12, 3, 9, 0, 0, DateTimeKind.Utc);

    [Fact] public void Normal_yetkide_yeniden_baslatilmaz() => Assert.Equal(-1, YetkiDusurucu.Yontem(false, null, null, Simdi));
    [Fact] public void Yonetici_ilk_kez_ilk_yontemi_dener() => Assert.Equal(0, YetkiDusurucu.Yontem(true, null, null, Simdi));
    [Fact] public void Yakin_zamanda_denendiyse_sonraki_yonteme_gecer() => Assert.Equal(1, YetkiDusurucu.Yontem(true, 0, Simdi.AddSeconds(-5), Simdi));
    [Fact] public void Ikinci_yontem_de_yonetici_dondururse_ucuncuye_gecer() => Assert.Equal(2, YetkiDusurucu.Yontem(true, 1, Simdi.AddSeconds(-5), Simdi));
    [Fact] public void Tum_yontemler_bitince_durur_dongu_olmaz() => Assert.Equal(-1, YetkiDusurucu.Yontem(true, 2, Simdi.AddSeconds(-5), Simdi));
    [Fact] public void Eski_isaret_basa_doner() => Assert.Equal(0, YetkiDusurucu.Yontem(true, 2, Simdi.AddMinutes(-5), Simdi));
    [Fact] public void Gelecekteki_bozuk_isaret_engellemez() => Assert.Equal(0, YetkiDusurucu.Yontem(true, 2, Simdi.AddHours(2), Simdi));

    [Theory]
    [InlineData("a", "a")]
    [InlineData("a b", "\"a b\"")]
    [InlineData(@"\\s\p q\x.exe", @"""\\s\p q\x.exe""")]
    [InlineData("", "\"\"")]
    public void Komut_satiri_tirnaklama(string girdi, string beklenen) => Assert.Equal(beklenen, YetkiDusurucu.Tirnakla(girdi));
}
