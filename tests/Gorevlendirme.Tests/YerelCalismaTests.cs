using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 46: ağdan çalışan exe'nin yerel kopyadan başlatılması, zaman aşımı ayarı ve bağlantı tanısı (SQL gerektirmez).</summary>
public class YerelCalismaTests
{
    private static string Gecici() { var d = Path.Combine(Path.GetTempPath(), "gv46-" + Guid.NewGuid().ToString("N")); Directory.CreateDirectory(d); return d; }

    [Theory]
    [InlineData(@"\\sunucu\paylasim\Gorevlendirme.exe", true)]
    [InlineData(@"\\sstds\gruplar\KYD\x.exe", true)]
    [InlineData(@"C:\Program Files\x\x.exe", false)]
    [InlineData("", false)]
    public void Ag_yolu_unc_ve_yerel_ayrimi(string yol, bool beklenen) => Assert.Equal(beklenen, YerelCalistirici.AgYolu(yol));

    [Fact]
    public void Arguman_degeri_ve_yeni_argumanlar()
    {
        var a = new[] { "--kaynak", @"\\s\p", "--x" };
        Assert.Equal(@"\\s\p", YerelCalistirici.ArgDeger(a, "--kaynak"));
        Assert.Null(YerelCalistirici.ArgDeger(a, "--yok"));
        var y = YerelCalistirici.YeniArgumanlar(new[] { "--x", "--yerel" }, @"\\s\p");
        Assert.Equal(new[] { "--x", "--yerel", "--kaynak", @"\\s\p" }, y);   // --yerel tekrarlanmaz, döngü olmaz
    }

    [Fact]
    public void Kopya_gerekli_karari_ve_atomik_kopya()
    {
        var d = Gecici();
        try
        {
            var kaynak = Path.Combine(d, "k.exe"); var hedef = Path.Combine(d, "alt", "h.exe");
            File.WriteAllText(kaynak, "surum-1");
            Assert.True(YerelCalistirici.KopyaGerekli(kaynak, hedef));          // hedef yok
            YerelCalistirici.AtomikKopyala(kaynak, hedef);
            Assert.Equal("surum-1", File.ReadAllText(hedef));
            Assert.False(YerelCalistirici.KopyaGerekli(kaynak, hedef));         // aynı boyut + zaman
            Assert.Empty(Directory.GetFiles(Path.GetDirectoryName(hedef)!, "*.tmp-*"));
            File.WriteAllText(kaynak, "surum-22");                               // boyut değişti
            Assert.True(YerelCalistirici.KopyaGerekli(kaynak, hedef));
            YerelCalistirici.AtomikKopyala(kaynak, hedef);
            Assert.Equal("surum-22", File.ReadAllText(hedef));
            File.SetLastWriteTimeUtc(kaynak, File.GetLastWriteTimeUtc(kaynak).AddMinutes(5));   // yalnız zaman değişti
            Assert.True(YerelCalistirici.KopyaGerekli(kaynak, hedef));
        }
        finally { Directory.Delete(d, true); }
    }

    [Fact]
    public void Yerel_calistir_ayari_varsayilan_acik_false_ile_kapanir()
    {
        var d = Gecici();
        try
        {
            Assert.True(YerelCalistirici.Etkin(d));                              // dosya yok
            var p = Path.Combine(d, SharedConnection.FileName);
            File.WriteAllText(p, "{\"server\":\"s\",\"database\":\"d\"}");
            Assert.True(YerelCalistirici.Etkin(d));                              // anahtar yok
            File.WriteAllText(p, "{\"server\":\"s\",\"database\":\"d\",\"yerelCalistir\":false}");
            Assert.False(YerelCalistirici.Etkin(d));
            File.WriteAllText(p, "{\"yerelCalistir\":true}");
            Assert.True(YerelCalistirici.Etkin(d));
        }
        finally { Directory.Delete(d, true); }
    }

    [Theory]
    [InlineData(0, 30)]
    [InlineData(-5, 30)]
    [InlineData(2, 5)]
    [InlineData(60, 60)]
    [InlineData(9999, 300)]
    public void Zaman_asimi_sinirlari(int girdi, int beklenen) => Assert.Equal(beklenen, ConnInfo.ZamanAsimiAyarla(girdi));

    [Fact]
    public void Baglanti_dosyasindan_zaman_asimi_okunur_yoksa_varsayilan()
    {
        var d = Gecici();
        try
        {
            var p = Path.Combine(d, "b.json");
            File.WriteAllText(p, "{\"server\":\"s,1\",\"database\":\"d\"}");
            Assert.Equal(30, SharedConnection.Read(p)!.ZamanAsimi);
            File.WriteAllText(p, "{\"server\":\"s,1\",\"database\":\"d\",\"zamanAsimi\":75}");
            Assert.Equal(75, SharedConnection.Read(p)!.ZamanAsimi);
            // Yönetici bağlantıyı yeniden yazsa da ayar kaybolmaz
            SharedConnection.Write(p, "s,2", "d", true, false);
            Assert.Equal(75, SharedConnection.Read(p)!.ZamanAsimi);
        }
        finally { Directory.Delete(d, true); }
    }

    [Fact]
    public void Tani_metni_hata_zincirini_ve_on_yorumu_icerir_parola_icermez()
    {
        var ic = new TimeoutException("The wait operation timed out.");
        var ex = new InvalidOperationException("A connection was successfully established with the server but then an error occurred during the pre-login handshake. (provider: SSL Provider, error: 0 - The wait operation timed out.)", ic);
        var c = new ConnInfo("toka03,50959", "SST_Ozluk", true, "", "gizli-parola", true, false, 45);
        var t = BaglantiTani.Olustur(ex, c, "ortak", TimeSpan.FromSeconds(20.4));
        Assert.Contains("toka03,50959", t);
        Assert.Contains("45 sn", t);
        Assert.Contains("System.TimeoutException", t);
        Assert.Contains("yetki hatası değildir", t);
        Assert.Contains("20,4", t.Replace('.', ','));
        Assert.DoesNotContain("gizli-parola", t);
    }

    [Fact]
    public void Ipucu_bilinen_kaliplar()
    {
        Assert.Contains("izni", BaglantiTani.Ipucu(new Exception("Login failed for user 'X'"), null)!);
        Assert.Contains("ulaşılamıyor", BaglantiTani.Ipucu(new Exception("A network-related or instance-specific error"), null)!);
        Assert.Null(BaglantiTani.Ipucu(new Exception("başka bir şey"), null));
    }
}
