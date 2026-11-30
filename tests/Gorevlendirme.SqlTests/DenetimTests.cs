using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 43 (028): Denetim Merkezi — olay_log değiştirilemezliği, olay yazma yetkisi, birleşik liste/özet, kapsam denetimi, saklama temizliği, bildirim ve hassas evrak izi.</summary>
public class DenetimTests
{
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Yonetici, SqlService Saha, SqlService Kayitsiz);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o), System.Globalization.CultureInfo.InvariantCulture) ?? "";

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1002', N'Ahmet Sümbül', N'Teknik');");
        var (hy, yon) = await t.KisiAsync(); var (hs, saha) = await t.KisiAsync(); var (_, kayitsiz) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{hs}', N'1002', 1);");
        return new Ortam(t, yon, saha, kayitsiz);
    }

    [SqlFact]
    public async Task Olay_logu_degistirilemez_silme_yalniz_temizlik_yordamiyla_olur()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("INSERT INTO gorev.olay_log (alan, tip, islem) VALUES ('ANALIZ', 'OKUMA', N'DENEME')");
        Assert.Equal(50010, await o.T.HataNoAsync("UPDATE gorev.olay_log SET islem = N'X'"));
        Assert.Equal(50010, await o.T.HataNoAsync("DELETE FROM gorev.olay_log"));
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE islem = N'DENEME'")));
        Assert.Equal(547, await o.T.HataNoAsync("INSERT INTO gorev.olay_log (alan, tip, islem) VALUES ('YOK', 'OKUMA', N'X')"));   // CHECK kısıtı
    }

    [SqlFact]
    public async Task Olay_yazma_kayitli_kullaniciya_acik_kayitsiz_yalniz_oturum_yazar_kullaniciyi_sunucu_belirler()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await DenetimService.OlayYazAsync(o.Saha, "HAFTALIK", "ARAYUZ", "UI_TOPLU_OLAY", "olayToplu", "Arayüz", "YIGIN-2", "Sekme[Haftalık Özet] → Düğme[Excel]");
        await DenetimService.OlayYazAsync(o.Kayitsiz, "SISTEM_OTURUM", "OTURUM", "YETKISIZ_GIRIS", "oturumBildir", "Oturum", null, "tanımsız hesap");
        Assert.Equal("yetki", await Kod(() => DenetimService.OlayYazAsync(o.Kayitsiz, "ANALIZ", "OKUMA", "X", null, null, null, null)));
        Assert.Equal("dogrulama", await Kod(() => DenetimService.OlayYazAsync(o.Saha, "YOK", "OKUMA", "X", null, null, null, null)));
        Assert.Equal("dogrulama", await Kod(() => DenetimService.OlayYazAsync(o.Saha, "ANALIZ", "YAZMA", "X", null, null, null, null)));   // YAZMA yalnız islem_log katmanıdır
        Assert.Equal("dogrulama", await Kod(() => DenetimService.OlayYazAsync(o.Saha, "ANALIZ", "OKUMA", "  ", null, null, null, null)));
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE kullanici = N'sahte'")));
        Assert.Equal(2, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE kullanici <> N'' AND islem IN (N'UI_TOPLU_OLAY', N'YETKISIZ_GIRIS')")));
    }

    [SqlFact]
    public async Task Denetim_listesi_iki_katmani_birlestirir_yalniz_yoneticiye_acilir_ve_suzulur()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ATAMA_IKAME', N'atamalar', N'7', N'ikame'), (N'BILDIRIM_OKUNDU', N'bildirimler', N'3', N'okundu')");
        await DenetimService.OlayYazAsync(o.Saha, "IZIN_RAPOR", "OKUMA", "IZIN_LISTE_OKU", "izinListe", "IzinKayitlari", null, "liste");
        await DenetimService.OlayYazAsync(o.Saha, "YETKI_KADRO", "YETKI_HATASI", "YETKISIZ_ISLEM_DENEMESI", "istisnaKaydet", "Komut", "HATA-50023", "SQL 50023");
        var hepsi = Liste(await DenetimService.ListeAsync(o.Yonetici, null, null, null, null, null, null, 1000, false));
        Assert.Contains(hepsi, x => P(x, "katman") == "islem_log" && P(x, "islem") == "ATAMA_IKAME" && P(x, "alan") == "ATAMA" && P(x, "tip") == "YAZMA" && P(x, "kayitNo").StartsWith("IL-"));
        Assert.Contains(hepsi, x => P(x, "katman") == "islem_log" && P(x, "islem") == "BILDIRIM_OKUNDU" && P(x, "alan") == "TALEP");
        Assert.Contains(hepsi, x => P(x, "katman") == "olay_log" && P(x, "tip") == "OKUMA" && P(x, "kayitNo").StartsWith("OL-"));
        Assert.All(Liste(await DenetimService.ListeAsync(o.Yonetici, null, null, "OLAY", null, null, null, 1000, false)), x => Assert.Equal("olay_log", P(x, "katman")));
        Assert.All(Liste(await DenetimService.ListeAsync(o.Yonetici, null, null, null, "YETKI_KADRO", "YETKI_HATASI", null, 1000, false)), x => Assert.Equal("YETKI_HATASI", P(x, "tip")));
        Assert.Single(Liste(await DenetimService.ListeAsync(o.Yonetici, null, null, null, null, null, "HATA-50023", 1000, false)));
        Assert.Equal("yetki", await Kod(() => DenetimService.ListeAsync(o.Saha, null, null, null, null, null, null, 1000, false)));
        Assert.Equal("yetki", await Kod(() => DenetimService.OzetAsync(o.Saha)));
        Assert.Equal("yetki", await Kod(() => DenetimService.KapsamAsync(o.Saha)));
        Assert.Equal("dogrulama", await Kod(() => DenetimService.ListeAsync(o.Yonetici, null, null, "BASKA", null, null, null, 10, false)));
        // Denetim Merkezi'nin açılışı kendi izine yazılır
        await DenetimService.ListeAsync(o.Yonetici, null, null, null, null, null, null, 10, true);
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE islem = N'LOG_GORUNTULE'")));
    }

    [SqlFact]
    public async Task Ozet_katman_alan_tip_adetlerini_verir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'IZIN_ONAY', N'izinler', N'1', N'x')");
        await DenetimService.OlayYazAsync(o.Saha, "ANALIZ", "DISA_AKTARIM", "EXCEL_AKTAR", "analizExcel", "AnalizRapor", "a.xlsx", "a.xlsx kaydedildi");
        var ozet = Liste(await DenetimService.OzetAsync(o.Yonetici));
        Assert.Contains(ozet, x => P(x, "katman") == "islem_log" && P(x, "alan") == "IZIN_RAPOR" && P(x, "tip") == "YAZMA" && P(x, "adet") != "0");
        Assert.Contains(ozet, x => P(x, "katman") == "olay_log" && P(x, "alan") == "ANALIZ" && P(x, "tip") == "DISA_AKTARIM" && P(x, "adet") == "1" && P(x, "bugun") == "1");
    }

    [SqlFact]
    public async Task Kapsam_denetimi_veri_yazan_her_yordamin_islem_log_yazdigini_dogrular()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var k = Liste(await DenetimService.KapsamAsync(o.Yonetici));
        Assert.NotEmpty(k);
        var yazar = k.Where(x => P(x, "yazar") == "True").ToList();
        Assert.True(yazar.Count >= 20, "Veri yazan yordam sayısı beklenenden az: " + yazar.Count);
        var eksik = yazar.Where(x => P(x, "islemLog") != "True").Select(x => P(x, "yordam")).ToList();
        Assert.True(eksik.Count == 0, "islem_log yazmayan, veri yazan yordamlar: " + string.Join(", ", eksik));
        Assert.Contains(k, x => P(x, "yordam") == "sp_bildirim_okundu" && P(x, "islemLog") == "True");
        Assert.Contains(k, x => P(x, "yordam") == "sp_rapor_evrak" && P(x, "olayLog") == "True");
    }

    [SqlFact]
    public async Task Bildirim_okundu_isareti_islem_log_a_yazilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'1002', N'TEST', N'deneme')");
        await o.Saha.ProcAsync("gorev.sp_bildirim_okundu", ("@id", null));
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'BILDIRIM_OKUNDU'")));
        await o.Saha.ProcAsync("gorev.sp_bildirim_okundu", ("@id", null));   // okunacak bildirim kalmadı: yeni iz yazılmaz
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'BILDIRIM_OKUNDU'")));
    }

    [SqlFact]
    public async Task Saklama_temizligi_yalniz_yonetici_onayla_eski_olay_kayitlarini_siler_islem_logu_korur()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("EXEC sys.sp_set_session_context N'olay_temizle', 1; "
            + "INSERT INTO gorev.olay_log (zaman, alan, tip, islem) VALUES (DATEADD(MONTH, -13, SYSDATETIME()), 'ANALIZ', 'OKUMA', N'ESKI'), (SYSDATETIME(), 'ANALIZ', 'OKUMA', N'YENI'); "
            + "INSERT INTO gorev.islem_log (zaman, islem) VALUES (DATEADD(MONTH, -30, SYSDATETIME()), N'COK_ESKI_YAZMA'); EXEC sys.sp_set_session_context N'olay_temizle', 0;");
        Assert.Equal("yetki", await Kod(() => DenetimService.TemizleAsync(o.Saha, "TEMIZLE")));
        Assert.Equal("dogrulama", await Kod(() => DenetimService.TemizleAsync(o.Yonetici, "evet")));
        var r = await DenetimService.TemizleAsync(o.Yonetici, "TEMIZLE");
        Assert.Equal("1", P(r, "silinen")); Assert.Equal("12", P(r, "saklamaAy"));
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE islem = N'ESKI'")));
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.olay_log WHERE islem = N'YENI'")));
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'COK_ESKI_YAZMA'")));
        Assert.Equal(1, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'OLAY_TEMIZLE'")));
        Assert.Equal(50010, await o.T.HataNoAsync("DELETE FROM gorev.olay_log"));   // bayrak kapandı: yeniden kilitli
    }

    [SqlFact]
    public async Task Alan_haritasi_bilinen_islem_kodlarini_dogru_alana_yazar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        string Alan(string islem) => Convert.ToString(o.T.SkalerAsync($"SELECT gorev.fn_denetim_alan(N'{islem}')").GetAwaiter().GetResult()) ?? "";
        Assert.Equal("TALEP", Alan("TALEP_KAYDET")); Assert.Equal("TALEP", Alan("REVIZE_ISTE")); Assert.Equal("TALEP", Alan("SORUMLU_DEVIR"));
        Assert.Equal("ATAMA", Alan("TALEP_ATAMA")); Assert.Equal("ATAMA", Alan("ATAMA_CIKAR")); Assert.Equal("ATAMA", Alan("REVIZE_UYGULA"));
        Assert.Equal("IZIN_RAPOR", Alan("IZIN_ONAY")); Assert.Equal("IZIN_RAPOR", Alan("RAPOR_KAYDET"));
        Assert.Equal("HAVUZ_TAKVIM", Alan("HAVUZ_EKLE")); Assert.Equal("HAVUZ_TAKVIM", Alan("TAKVIM_TOPLU"));
        Assert.Equal("YETKI_KADRO", Alan("ISTISNA_SIL")); Assert.Equal("YETKI_KADRO", Alan("KADRO_ESITLE")); Assert.Equal("YETKI_KADRO", Alan("ESLESTIRME"));
        Assert.Equal("ANALIZ", Alan("ESKI_AKTAR")); Assert.Equal("SISTEM_OTURUM", Alan("SEMA")); Assert.Equal("SISTEM_OTURUM", Alan("ORTAM_CANLI"));
    }
}
