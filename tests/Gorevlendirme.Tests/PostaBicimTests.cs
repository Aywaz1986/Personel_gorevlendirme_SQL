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

    [Fact]
    public void Ag_yolu_ve_surucu_yolu_tiklanir_file_baglantisina_donusur_bosluklu_yol_calisir()
    {
        Assert.Contains("<a href=\"file:///\\\\sunucu\\paylasim\\Gorevlendirme.exe\">Uygulamayı Başlat</a>", PostaBicim.Html("[Uygulamayı Başlat](\\\\sunucu\\paylasim\\Gorevlendirme.exe)"));
        Assert.Contains("href=\"file:///C:\\Program%20Files\\App\\g.exe\"", PostaBicim.Html("[A](C:\\Program Files\\App\\g.exe)"));
        Assert.Contains("href=\"file://sunucu/x\"", PostaBicim.Html("[A](file://sunucu/x)"));
        Assert.DoesNotContain("<a ", PostaBicim.Html("[A](-)"));
        Assert.True(PostaBicim.BaglantiVarMi("[A](\\\\sunucu\\p\\x.exe)"));
    }
}
