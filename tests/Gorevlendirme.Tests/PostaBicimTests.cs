using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

public class PostaBicimTests
{
    [Fact]
    public void Baglanti_islem_adi_olarak_yazilir_adres_gorunmez()
    {
        var h = PostaBicim.Html("Merhaba\n🔗 [Talebi İncele ve Onayla](https://sunucu/uygulama)");
        Assert.Contains("<a href=\"https://sunucu/uygulama\">Talebi İncele ve Onayla</a>", h);
        Assert.DoesNotContain(">https://", h);
        Assert.Contains("Merhaba<br>", h);
    }

    [Fact]
    public void Adres_bos_veya_http_degilse_yalniz_islem_adi_yazilir()
    {
        Assert.DoesNotContain("<a ", PostaBicim.Html("[Talebi İncele]()"));
        Assert.DoesNotContain("<a ", PostaBicim.Html("[Talebi İncele](javascript:alert(1))"));
        Assert.Contains("Talebi İncele", PostaBicim.Html("[Talebi İncele]()"));
    }

    [Fact]
    public void Diger_metin_html_kacislidir_ve_duz_metin_adresi_atar()
    {
        Assert.Contains("&lt;b&gt;", PostaBicim.Html("<b>x</b> [A](https://a/b)"));
        Assert.Equal("x A y", PostaBicim.DuzMetin("x [A](https://a/b) y"));
        Assert.False(PostaBicim.BaglantiVarMi("bağlantı yok"));
        Assert.True(PostaBicim.BaglantiVarMi("[A](https://a)"));
    }
}
