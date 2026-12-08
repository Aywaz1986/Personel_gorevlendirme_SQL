using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 59 (041): HASC e-posta şablonları, yeni yer tutucular, uygulama kısayolu.</summary>
public class Dilim59Tests
{
    private static byte[] Pdf => System.Text.Encoding.ASCII.GetBytes("%PDF-1.4 ornek rapor");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private static async Task<string> S(Ortam o, string sql) => Convert.ToString(await o.T.SkalerAsync(sql)) ?? "";
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1, SqlService Saha2);
    private static RevizeService.GunGirdisi G(string t, int kisi = 1, string z = "TAM") => new(t, z, kisi);

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Ahmet Sümbül', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1006', N'Ali Örnek', N'Teknik'), (N'1007', N'Yeni Sorumlu', N'Proje');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        var (h2, saha2) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h2}', N'1006', 1);");
        return new Ortam(t, sorumlu, yon, saha1, saha2);
    }

    private static async Task<int> TalepAsync(Ortam o, params RevizeService.GunGirdisi[] gunler)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            gunler.Select(g => new TalepService.GunGirdisi(g.Tarih, g.Zaman, g.Kisi)).ToArray(), Array.Empty<string>(), true);
        return Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
    }


    [SqlFact]
    public async Task Talep_postasi_HASC_bicimiyle_gelir_ve_uygulama_kisayolu_tek_merkezden_alinir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)), G(D(42)));
        var konu = await S(o, $"SELECT TOP 1 konu FROM gorev.eposta_kuyrugu WHERE talep_id = {id} AND olay_no = 1");
        var govde = await S(o, $"SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE talep_id = {id} AND olay_no = 1");
        Assert.StartsWith("HASC Görevlendirme - Yeni Görev Talebi Onay Bekliyor (", konu);
        Assert.Contains("DURUM: YÖNETİCİ ONAYI BEKLİYOR", govde);
        Assert.Contains("📍 Konum: Ankara İvedik", govde);
        Assert.Contains("🕣 Saat: 07:30 - 16:35", govde);
        Assert.Contains("(3 gün)", govde);
        Assert.Contains("📡 Faaliyet:", govde);
        Assert.Contains("👷 Proje Sorumlusu: Erdem Efe", govde);
        Assert.Contains("🔗 [Talebi İncele ve Onayla](-)", govde);
        Assert.Contains("📇 Talep No: TLP-", govde);
        Assert.DoesNotContain("{", konu + govde);
        Assert.Equal("yetki", await Kod(() => EpostaService.KisayolKaydetAsync(o.Sorumlu, "https://x")));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.KisayolKaydetAsync(o.Yonetici, "https://x\nbaska")));
        await EpostaService.KisayolKaydetAsync(o.Yonetici, "https://ornek.kurum/gorevlendirme");
        Assert.Equal("https://ornek.kurum/gorevlendirme", await EpostaService.KisayolOkuAsync(o.Yonetici));
        var id2 = await TalepAsync(o, G(D(50)));
        Assert.Contains("🔗 [Talebi İncele ve Onayla](https://ornek.kurum/gorevlendirme)", await S(o, $"SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE talep_id = {id2} AND olay_no = 1"));
    }

    [SqlFact]
    public async Task Izin_postasi_alanlari_dolar_karar_postasi_sonucu_yazar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var r = await IzinRaporService.IzinKaydetAsync(o.Saha1, null, "Mazeret", "aile", new[] { new IzinRaporService.GunGirdisi(D(40), "TAM"), new IzinRaporService.GunGirdisi(D(41), "OO") }, "REDDET");
        var id = Convert.ToInt32(r.GetType().GetProperty("id")!.GetValue(r));
        var g = await S(o, "SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE olay_no = 12 ORDER BY id DESC");
        Assert.Contains("İzin Talep Eden Personel: Ahmet Sümbül", g); Assert.Contains("İzin Türü: Mazeret", g);
        Assert.Contains("(2 gün)", g); Assert.Contains("Tam gün / yarım gün karışık", g); Assert.Contains("Açıklama / Not: aile", g);
        Assert.Contains("🗓️ İşbaşı Tarihi: ", g); Assert.DoesNotContain("{", g);
        await IzinRaporService.IzinOnaylaAsync(o.Yonetici, id, "REDDET");
        var k = await S(o, "SELECT TOP 1 konu FROM gorev.eposta_kuyrugu WHERE olay_no = 13 ORDER BY id DESC");
        Assert.StartsWith("HASC Görevlendirme - İzin Talebi Sonuçlandı: Onaylandı (Ahmet Sümbül)", k);
    }

    [SqlFact]
    public async Task Rapor_postalari_belge_adi_tarih_ve_karari_icerir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(71), "grip", Pdf, "saglik_raporu.pdf");
        var ida = Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
        var g = await S(o, "SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE olay_no = 17 ORDER BY id DESC");
        Assert.Contains("Rapor Sahibi Personel: Ahmet Sümbül", g); Assert.Contains("Yüklenen Belge: saglik_raporu.pdf", g);
        Assert.Contains("(2 gün)", g); Assert.Contains("Personel Açıklaması: grip", g); Assert.DoesNotContain("{", g);
        await IzinRaporService.RaporOnaylaAsync(o.Yonetici, ida, null, null);
        var k = await S(o, "SELECT TOP 1 konu FROM gorev.eposta_kuyrugu WHERE olay_no = 18 ORDER BY id DESC");
        Assert.StartsWith("HASC Görevlendirme - Sağlık Raporu Değerlendirme Sonucu: Onaylandı (Ahmet Sümbül)", k);
        Assert.Contains("DURUM: SAĞLIK RAPORU ONAYLANDI", await S(o, "SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE olay_no = 18 ORDER BY id DESC"));
    }

    [SqlFact]
    public async Task On_sekiz_olayin_hepsi_HASC_onekiyle_baslar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        Assert.Equal(20, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE konu_sablon LIKE N'HASC Görevlendirme - %' AND govde_sablon LIKE N'%{uygulama_linki}%'")));
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE konu_sablon <> konu_varsayilan OR govde_sablon <> govde_varsayilan")));
    }

    /// <summary>Dilim 64 (042): izin/rapor dışındaki 14 olayda "📇 Talep No" satırı "📍 Konum" satırının hemen üstündedir; işlem adı bağlantısı vardır.</summary>
    [SqlFact]
    public async Task Talep_no_satiri_konumun_ustunde_izin_rapor_haric()
    {
        var o = await KurAsync(); await using var _t = o.T;
        Assert.Equal(16, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE olay_no NOT IN (12, 13, 17, 18) AND govde_sablon LIKE N'%📇 Talep No: {talep_no}' + NCHAR(10) + N'📍 Konum:%'")));
        Assert.Equal(0, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE olay_no IN (12, 13, 17, 18) AND govde_sablon LIKE N'%Talep No%'")));
        Assert.Equal(20, Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_taslak WHERE CHARINDEX(N'🔗 [', govde_sablon) > 0 AND CHARINDEX(N']({uygulama_linki})', govde_sablon) > 0 AND CHARINDEX(N'Uygulama Bağlantısı', govde_sablon) = 0")));
    }
}
