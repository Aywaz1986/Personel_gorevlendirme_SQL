using System.Text;
using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Rapor yönetici onayı (038): yükleme onay bekler, onay/ret/geri çekme, onayda tarih düzeltme.</summary>
public class Dilim55Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static byte[] Pdf => Encoding.ASCII.GetBytes("%PDF-1.4 ornek rapor");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1, SqlService Saha2, SqlService Kayitsiz);
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static int N(object? o) => Convert.ToInt32(o);
    private static IzinRaporService.GunGirdisi G(string t, string z = "TAM") => new(t, z);

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Ahmet Sümbül', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1006', N'Ali Örnek', N'Teknik');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        var (h2, saha2) = await t.KisiAsync();
        var (_, kayitsiz) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h2}', N'1006', 1);");
        return new Ortam(t, sorumlu, yon, saha1, saha2, kayitsiz);
    }

    private static async Task<int> AtamaYapAsync(Ortam o, string sicil, string tarih, string zaman)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            new[] { new TalepService.GunGirdisi(tarih, zaman, 1) }, Array.Empty<string>(), true);
        var id = N(a.GetType().GetProperty("id")!.GetValue(a));
        await AtamaService.OnaylaAsync(o.Yonetici, id, new[] { new AtamaService.AtamaGirdisi(sicil, tarih, zaman) }, "REDDET");
        return id;
    }

    private static async Task<int> BildirimSayisi(SqlService s, string tur) =>
        Liste(await AtamaService.BildirimListeAsync(s, true)).Count(x => P(x, "tur") == tur);

    [SqlFact]
    public async Task Dilim91_gecmis_gune_dusen_rapor_atamayi_atanamadi_olarak_isler()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await AtamaYapAsync(o, "1002", D(3), "TAM");
        var gelecek = await AtamaYapAsync(o, "1002", D(60), "TAM");
        // görevi geçmişe al (tamamlanmış görev gibi)
        await o.T.ExecAsync($"UPDATE gorev.atamalar SET tarih = DATEADD(DAY, -8, tarih) WHERE talep_id = {id}; UPDATE gorev.talep_gunleri SET tarih = DATEADD(DAY, -8, tarih) WHERE talep_id = {id};");
        var gecmis = Convert.ToDateTime(await o.T.SkalerAsync($"SELECT TOP 1 tarih FROM gorev.atamalar WHERE talep_id = {id}")).ToString("yyyy-MM-dd");
        var bek = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, gecmis, D(60), "grip", Pdf, "rapor.pdf");
        var rid = N(bek.GetType().GetProperty("id")!.GetValue(bek));
        await IzinRaporService.RaporOnaylaAsync(o.Yonetici, rid, null, null);
        Assert.Equal("CIKARILDI", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.atamalar WHERE talep_id = {id}")));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {id} AND neden LIKE N'Personel sağlık raporu iletildi%'")));
        // gelecekteki atama eskisi gibi ikame bekler (atanamadı olmaz)
        Assert.Equal("AKTIF", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.atamalar WHERE talep_id = {gelecek}")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {gelecek}")));
    }

    [SqlFact]
    public async Task Dilim90_rapor_listesinde_tarih_duz_metin_ve_hesap_bazli_yonetici_bildirim_alir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var bek = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(72), "grip", Pdf, "rapor.pdf");
        var r = Liste(await IzinRaporService.RaporListeAsync(o.Yonetici, null, false)).First();
        Assert.Equal(D(70), P(r, "ilkTarih"));   // "2026-12-09T00:00:00" değil (ekranda NaN gün çıkıyordu)
        Assert.Equal(D(72), P(r, "sonTarih"));
        // yalnız hesapla (sicil_no boş) verilmiş yönetici de yönetici sicilleri listesinde (bildirim/e-posta alıcısı) olmalı
        await o.T.ExecAsync(@"UPDATE gorev.personel SET kullanici_adi = N'ALAN\hesapyon1006' WHERE sicil_no = N'1006';
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'ALAN\hesapyon1006', NULL, 1);");
        var sayi = Convert.ToInt32(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.fn_yonetici_sicilleri() WHERE sicil_no = N'1006'"));
        Assert.Equal(1, sayi);
    }

    [SqlFact]
    public async Task Saha_raporu_onay_bekler_onayda_tarih_duzeltilir_ve_etki_o_zaman_baslar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await IzinRaporService.IzinKaydetAsync(o.Yonetici, "1002", "İdari", null, new[] { G(D(71)) }, "REDDET");
        var bek = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(72), "grip", Pdf, "rapor.pdf");
        var id = N(bek.GetType().GetProperty("id")!.GetValue(bek));
        Assert.Equal("ONAY_BEKLIYOR", P(bek, "durum"));
        Assert.Equal("ONAY_BEKLIYOR", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.raporlar WHERE id = {id}")));
        Assert.Equal("ONAYLANDI", Convert.ToString(await o.T.SkalerAsync("SELECT TOP 1 durum FROM gorev.izin_talepleri")));       // izin dokunulmadı
        Assert.True(Liste(await AtamaServiceBildirim(o.Yonetici)).Any(x => P(x, "tur") == "RAPOR_ONAY_BEKLIYOR"));
        // aynı günlere ikinci rapor, yetkisiz onay
        Assert.Equal("dogrulama", await Kod(() => IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(71), D(73), "x", Pdf, "r.pdf")));
        Assert.Equal("yetki", await Kod(() => IzinRaporService.RaporOnaylaAsync(o.Saha1, id, null, null)));
        Assert.Equal("yetki", await Kod(() => IzinRaporService.RaporReddetAsync(o.Saha1, id, "deneme")));
        // hatalı tarih: Yönetici onayda düzeltir (izin günü D71 dışında kalır)
        var r = await IzinRaporService.RaporOnaylaAsync(o.Yonetici, id, D(80), D(82));
        Assert.Equal("0", P(r, "izinIptal"));
        Assert.Equal("AKTIF", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.raporlar WHERE id = {id}")));
        Assert.Equal(D(80), Convert.ToDateTime(await o.T.SkalerAsync($"SELECT ilk_tarih FROM gorev.raporlar WHERE id = {id}")).ToString("yyyy-MM-dd"));
        Assert.Equal("dogrulama", await Kod(() => IzinRaporService.RaporOnaylaAsync(o.Yonetici, id, null, null)));                     // artık beklemiyor
    }

    [SqlFact]
    public async Task Rapor_reddedilir_ya_da_sahibi_geri_ceker_ve_yonetici_girisi_dogrudan_aktiftir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(71), "grip", Pdf, "rapor.pdf");
        var ida = N(a.GetType().GetProperty("id")!.GetValue(a));
        Assert.Equal("dogrulama", await Kod(() => IzinRaporService.RaporReddetAsync(o.Yonetici, ida, "x")));                          // neden kısa
        await IzinRaporService.RaporReddetAsync(o.Yonetici, ida, "Tarih ve belge uyuşmuyor");
        Assert.Equal("RED", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.raporlar WHERE id = {ida}")));
        Assert.Contains(Liste(await IzinRaporService.RaporListeAsync(o.Saha1, null, false)), x => P(x, "durum") == "RED");            // sahibi ret sonucunu görür
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.bildirimler WHERE tur = 'RAPOR_RED'")));
        var b = await IzinRaporService.RaporKaydetAsync(o.Saha1, null, D(70), D(71), "grip", Pdf, "rapor.pdf");                       // ret sonrası yeniden yüklenebilir
        var idb = N(b.GetType().GetProperty("id")!.GetValue(b));
        await IzinRaporService.RaporIptalAsync(o.Saha1, idb, "yanlış tarih, geri çekiyorum");
        Assert.Equal("IPTAL", Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.raporlar WHERE id = {idb}")));
        var y = await IzinRaporService.RaporKaydetAsync(o.Yonetici, "1006", D(70), D(71), "grip", Pdf, "rapor.pdf");
        Assert.Equal("AKTIF", P(y, "durum"));
    }

    private static Task<object> AtamaServiceBildirim(SqlService s) => AtamaService.BildirimListeAsync(s, true);
}
