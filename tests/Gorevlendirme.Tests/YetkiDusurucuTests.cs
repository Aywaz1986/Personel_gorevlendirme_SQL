using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 50: yönetici olarak açılan uygulamanın normal yetkiyle yeniden başlatma kararı (süreç başlatmadan).</summary>
public class YetkiDusurucuTests
{
    private static readonly DateTime Simdi = new(2026, 12, 3, 9, 0, 0, DateTimeKind.Utc);

    [Fact] public void Normal_yetkide_yeniden_baslatilmaz() => Assert.False(YetkiDusurucu.Yeniden(false, null, Simdi));
    [Fact] public void Yonetici_ilk_kez_yeniden_baslatilir() => Assert.True(YetkiDusurucu.Yeniden(true, null, Simdi));
    [Fact] public void Yakin_zamanda_denendiyse_dongu_olmaz() => Assert.False(YetkiDusurucu.Yeniden(true, Simdi.AddSeconds(-5), Simdi));
    [Fact] public void Eski_isaret_yeniden_denemeye_izin_verir() => Assert.True(YetkiDusurucu.Yeniden(true, Simdi.AddMinutes(-5), Simdi));
    [Fact] public void Gelecekteki_bozuk_isaret_engellemez() => Assert.True(YetkiDusurucu.Yeniden(true, Simdi.AddHours(2), Simdi));

    [Theory]
    [InlineData("a", "a")]
    [InlineData("a b", "\"a b\"")]
    [InlineData(@"\\s\p q\x.exe", @"""\\s\p q\x.exe""")]
    [InlineData("", "\"\"")]
    public void Komut_satiri_tirnaklama(string girdi, string beklenen) => Assert.Equal(beklenen, YetkiDusurucu.Tirnakla(girdi));
}
