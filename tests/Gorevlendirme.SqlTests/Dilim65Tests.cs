using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 65 (043): atama yapılamayan günü talebi reddetmeden bildirme. Senaryo: başka göreve atanan kişinin eski görevdeki günü boş kalır.</summary>
public class Dilim65Tests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static int N(object? o) => Convert.ToInt32(o);
    private static RevizeService.GunGirdisi G(string t, int kisi = 1, string z = "TAM") => new(t, z, kisi);

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Seda Aksu', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);");
        return new Ortam(t, sorumlu, yon, saha1);
    }

    private static async Task<int> TalepAsync(Ortam o, params RevizeService.GunGirdisi[] gunler)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            gunler.Select(g => new TalepService.GunGirdisi(g.Tarih, g.Zaman, g.Kisi)).ToArray(), Array.Empty<string>(), true);
        return N(a.GetType().GetProperty("id")!.GetValue(a));
    }

    private static Task Ata(Ortam o, int talep, string sicil, string tarih, string zaman = "TAM") =>
        AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi(sicil, tarih, zaman) }, "REDDET");

    private static async Task<string> Durum(Ortam o, int id) => Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {id}")) ?? "";

    [SqlFact]
    public async Task Yeni_gelen_talepte_personel_bulunamayan_gun_reddetmeden_dusurulur_tum_gunler_dusurulemez()
    {
        // Dilim 69: onay bekleyen (hiç atanmamış) talepte Atanamadı
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, G(D(50)), G(D(51)), G(D(52)));
        Assert.Equal("ONAY_BEKLIYOR", await Durum(o, a));
        var r = await RevizeService.GunAtanamadiCokluAsync(o.Yonetici, a, new[] { (D(51), "TAM"), (D(52), "TAM") }, "Uygun personel bulunamadı");
        Assert.Equal("ONAY_BEKLIYOR", P(r, "durum"));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a}")));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {a}")));
        // Dilim 88: son gün de atanamadıysa talep reddedilmez; ATANAMADI durumuyla kapanır (günler kayıtta kalır)
        await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(50), "TAM", "Son gün");
        Assert.Equal("ATANAMADI", await Durum(o, a));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a}")));
        Assert.Equal(3, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {a}")));
    }

    [SqlFact]
    public async Task Baska_goreve_giden_kisinin_bos_gunu_talep_reddedilmeden_atanamadi_bildirilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, G(D(40)), G(D(41)), G(D(42)));
        await Ata(o, a, "1002", D(40)); await Ata(o, a, "1002", D(41)); await Ata(o, a, "1002", D(42));
        Assert.Equal("TAMAMEN_ATANDI", await Durum(o, a));
        var b = await TalepAsync(o, G(D(41)));
        await AtamaService.OnaylaAsync(o.Yonetici, b, new[] { new AtamaService.AtamaGirdisi("1002", D(41), "TAM") }, "CIKAR");   // Seda B'ye geçer, A'nın 2. günü boşalır
        Assert.Equal("KISMEN_ATANDI", await Durum(o, a));
        Assert.Contains(Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici)), x => P(x, "neden") == "BASKA_GOREV");

        var r = await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(41), "TAM", "Uygun personel bulunamadı");
        Assert.Equal("TAMAMEN_ATANDI", P(r, "durum"));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {a}")));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {a} AND tarih = '{D(41)}' AND eksik_kisi = 1")));
        Assert.DoesNotContain(Liste(await SenaryoService.IkameBekleyenlerAsync(o.Yonetici)), x => P(x, "neden") == "BASKA_GOREV");
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = N'1001' AND tur = 'GUN_ATANAMADI'")));
    }

    [SqlFact]
    public async Task Kisismen_dolu_gunde_kisi_sayisi_aktif_atama_sayisina_iner_ve_hatalar_reddedilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, G(D(40), 2), G(D(41)));
        await Ata(o, a, "1002", D(40));
        Assert.Equal("yetki", await Kod(() => RevizeService.GunAtanamadiAsync(o.Sorumlu, a, D(40), "TAM", "x")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(40), "TAM", " ")));     // neden zorunlu
        Assert.Equal("dogrulama", await Kod(() => RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(50), "TAM", "x")));    // talepte olmayan gün
        await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(40), "TAM", "Personel yok");
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT kisi_sayisi FROM gorev.talep_gunleri WHERE talep_id = {a} AND tarih = '{D(40)}'")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(40), "TAM", "tekrar")));   // artık eksik yok
        // Dilim 88: tek günlük talepte de Atanamadı bildirilebilir; talep ATANAMADI durumuyla kapanır
        var c = await TalepAsync(o, G(D(60)));
        await RevizeService.GunAtanamadiAsync(o.Yonetici, c, D(60), "TAM", "x");
        Assert.Equal("ATANAMADI", await Durum(o, c));
    }

    [SqlFact]
    public async Task Dilim89_atanamadi_gorev_yeniden_acilir_ve_eposta_eksik_raporu()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var a = await TalepAsync(o, G(D(70)));
        await RevizeService.GunAtanamadiAsync(o.Yonetici, a, D(70), "TAM", "Personel yok");
        Assert.Equal("ATANAMADI", await Durum(o, a));
        Assert.Equal("yetki", await Kod(() => RevizeService.YenidenAcAsync(o.Sorumlu, a, "Yanlışlıkla")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.YenidenAcAsync(o.Yonetici, a, " ")));
        await RevizeService.YenidenAcAsync(o.Yonetici, a, "Yanlışlıkla bildirildi");
        Assert.Equal("ONAY_BEKLIYOR", await Durum(o, a));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gun_atanamadi WHERE talep_id = {a}")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.YenidenAcAsync(o.Yonetici, a, "tekrar")));   // artık atanamadı değil
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'TALEP_YENIDEN_AC'")));
        // e-posta eksik raporu: adresi boş olan atanmış kişi listelenir, adresi olan listelenmez
        await Ata(o, a, "1002", D(70));
        await o.T.ExecAsync("UPDATE gorev.personel SET eposta = NULL WHERE sicil_no = N'1002';");
        Assert.Equal("yetki", await Kod(() => YonetimService.EpostaEksikListeAsync(o.Sorumlu)));
        Assert.Contains(Liste(await YonetimService.EpostaEksikListeAsync(o.Yonetici)), x => P(x, "sicil") == "1002");
        await o.T.ExecAsync("UPDATE gorev.personel SET eposta = N'k1002@kurum.gov.tr' WHERE sicil_no = N'1002';");
        Assert.DoesNotContain(Liste(await YonetimService.EpostaEksikListeAsync(o.Yonetici)), x => P(x, "sicil") == "1002");
    }
}
