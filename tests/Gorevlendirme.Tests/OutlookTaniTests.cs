using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 50: Outlook sınaması yorum metinleri (gerçek Outlook gerektirmez).</summary>
public class OutlookTaniTests
{
    private static TaniSonucu S(bool uyg, bool calisiyor, bool? oy, bool ok, bool zaman = false, string? hata = null) =>
        new(uyg, calisiyor, oy, "ben@ornek.kurum", ok, 1200, hata, zaman);

    [Fact] public void Basarili_gonderim_adresi_ve_sureyi_soyler() { var y = OutlookTani.Yorum(S(false, true, false, true)); Assert.Contains("ben@ornek.kurum", y); Assert.Contains("çalışıyor", y); }
    [Fact] public void Zaman_asimi_siniflandirma_penceresini_hatirlatir() { var y = OutlookTani.Yorum(S(false, true, false, false, zaman: true)); Assert.Contains("SINIFLANDIRMA", y); Assert.Contains("onaylayın", y); }
    [Fact] public void Uygulama_yonetici_outlook_normal_uyusmazligi() => Assert.Contains("YÖNETİCİ yetkisiyle çalışıyor", OutlookTani.Yorum(S(true, true, false, false)));
    [Fact] public void Uygulama_yonetici_outlook_okunamadiysa_da_uyari_verir() => Assert.Contains("normal (çift tıkla)", OutlookTani.Yorum(S(true, true, null, false)));
    [Fact] public void Outlook_yonetici_uygulama_normal() => Assert.Contains("Outlook YÖNETİCİ", OutlookTani.Yorum(S(false, true, true, false)));
    [Fact] public void Diger_hatada_ayrinti_eklenir() => Assert.Contains("Ayrıntı: boom", OutlookTani.Yorum(S(false, true, false, false, hata: "boom")));
}
