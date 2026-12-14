using System.Text.Json;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 43 (Denetim Merkezi): SQL gerektirmeyen mantık — alan eşleme, olay sınıfı, arayüz yığını doğrulaması, oturum olayları.</summary>
public class DenetimTests
{
    private static JsonElement J(string json) { using var d = JsonDocument.Parse(json); return d.RootElement.Clone(); }

    [Theory]
    [InlineData("talepKaydet", "TALEP")]
    [InlineData("bildirimOkundu", "TALEP")]
    [InlineData("revizeIste", "TALEP")]
    [InlineData("atamaOnayla", "ATAMA")]
    [InlineData("atamaIkame", "ATAMA")]
    [InlineData("revizeOnayla", "ATAMA")]
    [InlineData("izinKaydet", "IZIN_RAPOR")]
    [InlineData("raporEvrakKaydet", "IZIN_RAPOR")]
    [InlineData("matrisExcel", "HAFTALIK")]
    [InlineData("matrisEposta", "HAFTALIK")]
    [InlineData("analizPersonel", "ANALIZ")]
    [InlineData("eskiAktar", "ANALIZ")]
    [InlineData("havuzBirlestir", "HAVUZ_TAKVIM")]
    [InlineData("takvimKaydet", "HAVUZ_TAKVIM")]
    [InlineData("kadroEsitle", "YETKI_KADRO")]
    [InlineData("istisnaKaydet", "YETKI_KADRO")]
    [InlineData("baglan", "SISTEM_OTURUM")]
    [InlineData("canliyaGec", "SISTEM_OTURUM")]
    public void Komut_dogru_uygulama_alanina_eslenir(string komut, string alan) => Assert.Equal(alan, DenetimService.AlanBul(komut));

    [Fact]
    public void Her_komut_gecerli_bir_alana_eslenir_ve_kancalar_kayitli_komutlardir()
    {
        var r = new CommandRegistry();
        SystemCommands.Register(r); BaglantiCommands.Register(r); SemaCommands.Register(r); KimlikCommands.Register(r); HavuzTakvimCommands.Register(r); EskiVeriCommands.Register(r);
        TalepCommands.Register(r); AtamaCommands.Register(r); MatrisCommands.Register(r); DosyaCommands.Register(r); IzinRaporCommands.Register(r); RevizeCommands.Register(r);
        AnalizCommands.Register(r); CanliCommands.Register(r); SenaryoCommands.Register(r); DenetimCommands.Register(r); EpostaCommands.Register(r);
        foreach (var k in r.Names) Assert.Contains(DenetimService.AlanBul(k), DenetimService.Alanlar);
        foreach (var k in DenetimService.Kancalar.Keys) Assert.NotNull(r.Find(k));
        foreach (var kn in DenetimService.Kancalar.Values) { Assert.Contains(kn.Alan, DenetimService.Alanlar); Assert.Contains(kn.Tip, DenetimService.Tipler); }
        Assert.False(r.Find("oturumBildir")!.KapiGerekli);   // sürüm reddi de izlenebilsin
        Assert.True(r.Find("olayToplu")!.KapiGerekli);
    }

    [Theory]
    [InlineData("talep", "TALEP")]
    [InlineData("gorevim", "IZIN_RAPOR")]
    [InlineData("matris", "HAFTALIK")]
    [InlineData("analiz", "ANALIZ")]
    [InlineData("ayarlar:eskiveri", "ANALIZ")]
    [InlineData("takvim", "HAVUZ_TAKVIM")]
    [InlineData("havuz", "HAVUZ_TAKVIM")]
    [InlineData("yetki", "YETKI_KADRO")]
    [InlineData("ayarlar:kadro", "YETKI_KADRO")]
    [InlineData("ayarlar:log", "SISTEM_OTURUM")]
    [InlineData("", "SISTEM_OTURUM")]
    public void Sayfa_kodu_alana_eslenir(string sayfa, string alan) => Assert.Equal(alan, DenetimService.SayfaAlani(sayfa));

    [Fact]
    public void Hata_numarasi_olay_tipine_cevrilir()
    {
        Assert.Equal(("YETKI_HATASI", "YETKISIZ_ISLEM_DENEMESI"), DenetimService.HataSinifi(new GorevException("yetki", "x", 50023)));
        Assert.Equal(("DOGRULAMA", "CAKISMA_ENGELI"), DenetimService.HataSinifi(new GorevException("cakisma", "x", 50030)));
        Assert.Equal(("DOGRULAMA", "IZIN_RAPOR_ENGELI"), DenetimService.HataSinifi(new GorevException("izin_rapor", "x", 50031)));
        Assert.Equal(("DOGRULAMA", "DOGRULAMA_HATASI"), DenetimService.HataSinifi(new GorevException("dogrulama", "x", 50024)));
        Assert.True(DenetimService.HataLoglanir(new GorevException("yetki", "x")));
        Assert.False(DenetimService.HataLoglanir(new GorevException("surum", "x")));
        Assert.False(DenetimService.HataLoglanir(new GorevException("baglanti", "x")));
        Assert.False(DenetimService.HataLoglanir(new GorevException("hata", "x")));
    }

    [Fact]
    public void Sql_hatasi_numarayi_gorev_istisnasina_tasir()
    {
        Assert.Equal(50030, SqlHata.Cevir(50030, "m").Numara);
        Assert.Equal(50031, SqlHata.Cevir(50031, "m").Numara);
        Assert.Equal(50023, SqlHata.Cevir(50023, "m").Numara);
        Assert.Equal(50023, SqlHata.Cevir(229, "m").Numara);   // SQL Server yetki reddi de yetki hatası sayılır
        Assert.Equal(50024, SqlHata.Cevir(50024, "m").Numara);
        Assert.Equal(0, SqlHata.Cevir(1205, "m").Numara);
    }

    [Fact]
    public void Arayuz_yigini_beyaz_listeyle_dogrulanir()
    {
        var a = J("""{"olaylar":[{"a":"HAFTALIK","t":"Sekme","ad":"Haftalık Özet"},{"a":"YOK","t":"Sekme","ad":"x"},{"a":"ANALIZ","t":"Tehlikeli","ad":"x"},{"a":"ANALIZ","t":"Düğme","ad":""},{"a":"ANALIZ","t":"Düğme","ad":"Tümünü aç\r\nsatır"}]}""");
        var l = DenetimService.YiginOku(a);
        Assert.Equal(2, l.Count);
        Assert.Equal("Haftalık Özet", l[0].Ad);
        Assert.Equal("Tümünü aç  satır", l[1].Ad);   // denetim karakterleri boşluğa çevrilir
    }

    [Fact]
    public void Arayuz_yigini_en_cok_300_olay_alir_ve_etiketi_kisaltir()
    {
        var sb = new System.Text.StringBuilder("{\"olaylar\":[");
        for (var i = 0; i < 350; i++) sb.Append(i > 0 ? "," : "").Append("{\"a\":\"ANALIZ\",\"t\":\"Düğme\",\"ad\":\"").Append(new string('x', 100)).Append("\"}");
        sb.Append("]}");
        var l = DenetimService.YiginOku(J(sb.ToString()));
        Assert.Equal(DenetimService.ToplamEnFazlaOlay, l.Count);
        Assert.All(l, x => Assert.True(x.Ad.Length <= DenetimService.EtiketEnFazla));
    }

    [Fact]
    public void Arayuz_olaylari_alana_gore_tek_satirda_toplanir()
    {
        var g = DenetimService.YiginGrupla(new List<DenetimService.ArayuzOlay> { new("HAFTALIK", "Sekme", "Haftalık Özet"), new("HAFTALIK", "Düğme", "Excel"), new("ANALIZ", "Sekme", "Analiz") });
        Assert.Equal(2, g.Count);
        Assert.Equal(("HAFTALIK", 2), (g[0].Alan, g[0].Adet));
        Assert.Contains("Sekme[Haftalık Özet] → Düğme[Excel]", g[0].Ayrinti);
        Assert.StartsWith("10 sn toplu arayüz yığını (2 olay)", g[0].Ayrinti);
    }

    [Fact]
    public void Arguman_ozeti_yalniz_izinli_anahtarlari_icerir()
    {
        var o = DenetimService.ArgOzet(J("""{"bas":"2026-11-01","bit":"2026-11-28","metin":"GIZLI,ICERIK","sicil":"1003","durum":"BEKLIYOR"}"""));
        Assert.Contains("bas=2026-11-01", o); Assert.Contains("sicil=1003", o); Assert.Contains("durum=BEKLIYOR", o);
        Assert.DoesNotContain("GIZLI", o);
        Assert.Equal("", DenetimService.ArgOzet(default));
    }

    [Theory]
    [InlineData("ac", "OTURUM_AC")]
    [InlineData("yetkisiz", "YETKISIZ_GIRIS")]
    [InlineData("surum_red", "BAGLANTI_HATA")]
    [InlineData("zaman_asimi", "ZAMAN_ASIMI")]
    [InlineData("kapat", "OTURUM_KAPAT")]
    [InlineData("baska", "")]
    public void Oturum_durumu_olay_koduna_cevrilir(string durum, string islem) => Assert.Equal(islem, DenetimService.OturumTanim(durum).Islem);

    [Fact]
    public void Oturum_olayi_baglanti_yokken_sessizce_yazilmaz()
    {
        var st = new AppState(new WebViewLocator.Result("", "", ""));
        Assert.False(DenetimService.OturumYazAsync(st, "ac", null).GetAwaiter().GetResult());
        Assert.False(DenetimService.OturumYazAsync(st, "bilinmeyen", null).GetAwaiter().GetResult());
    }
}
