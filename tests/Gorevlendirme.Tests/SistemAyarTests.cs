using Xunit;
namespace Gorevlendirme.Tests;

public class SistemAyarTests
{
    [Theory]
    [InlineData("MIN_UYGULAMA_SURUMU", "0.1.99", "0.1.80", true)]    // çalışan exe'den büyük → kendini kilitler
    [InlineData("MIN_UYGULAMA_SURUMU", "0.1.80", "0.1.80", false)]
    [InlineData("MIN_UYGULAMA_SURUMU", "0.1.70", "0.1.80", false)]
    [InlineData("MIN_UYGULAMA_SURUMU", "0.1.99", "0.1.80-beta+abc", true)]
    [InlineData("ATAMA_UFKU_GUN", "99.0.0", "0.1.80", false)]       // başka anahtarda sürüm denetimi yok
    public void Asgari_surum_kendi_surumunden_buyuk_olamaz(string anahtar, string deger, string uyg, bool beklenen) =>
        Assert.Equal(beklenen, SistemAyarService.KendiniKilitler(anahtar, deger, uyg));
}
