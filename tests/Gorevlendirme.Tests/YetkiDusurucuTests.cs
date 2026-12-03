using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 50: yönetici olarak açılan uygulamanın normal yetkiyle yeniden başlatma kararı (süreç başlatmadan).</summary>
public class YetkiDusurucuTests
{
    private static readonly DateTime Simdi = new(2026, 12, 3, 9, 0, 0, DateTimeKind.Utc);

    [Fact] public void Normal_yetkide_yeniden_baslatilmaz() => Assert.False(YetkiDusurucu.Yeniden(false, 0, null, Simdi));
    [Fact] public void Yonetici_ve_argumansiz_ilk_kez_yeniden_baslatilir() => Assert.True(YetkiDusurucu.Yeniden(true, 0, null, Simdi));
    [Fact] public void Argumanli_calistirma_dokunulmaz() => Assert.False(YetkiDusurucu.Yeniden(true, 2, null, Simdi));
    [Fact] public void Yakin_zamanda_denendiyse_dongu_olmaz() => Assert.False(YetkiDusurucu.Yeniden(true, 0, Simdi.AddSeconds(-5), Simdi));
    [Fact] public void Eski_isaret_yeniden_denemeye_izin_verir() => Assert.True(YetkiDusurucu.Yeniden(true, 0, Simdi.AddMinutes(-5), Simdi));
    [Fact] public void Gelecekteki_bozuk_isaret_engellemez() => Assert.True(YetkiDusurucu.Yeniden(true, 0, Simdi.AddHours(2), Simdi));
}
