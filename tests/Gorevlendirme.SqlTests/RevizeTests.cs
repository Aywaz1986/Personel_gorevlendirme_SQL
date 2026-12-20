using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Görev iptali, erken bitiş, çıkarma, ikame, revize ve sorumlu devri (010).</summary>
public class RevizeTests
{
    private static string D(int n) => DateTime.Today.AddDays(n).ToString("yyyy-MM-dd");
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1, SqlService Saha2);
    private static List<object> Liste(object o) => ((System.Collections.IEnumerable)o).Cast<object>().ToList();
    private static string P(object o, string ad) => Convert.ToString(o.GetType().GetProperty(ad)!.GetValue(o)) ?? "";
    private static int N(object? o) => Convert.ToInt32(o);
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
        return N(a.GetType().GetProperty("id")!.GetValue(a));
    }

    private static Task Ata(Ortam o, int talep, string sicil, string tarih, string zaman = "TAM") =>
        AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi(sicil, tarih, zaman) }, "REDDET");

    private static async Task<string> Durum(Ortam o, int id) => Convert.ToString(await o.T.SkalerAsync($"SELECT durum FROM gorev.talepler WHERE id = {id}")) ?? "";
    private static async Task<int> Aktif(Ortam o, int id, string sicil) => N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'{sicil}' AND durum = 'AKTIF'"));
    private static async Task<int> Bildirim(SqlService s, string tur) => Liste(await AtamaService.BildirimListeAsync(s, true)).Count(x => P(x, "tur") == tur);

    [SqlFact]
    public async Task Iptal_atamalari_kaldirir_kisilere_bildirir_ve_yetkiyi_denetler()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.IptalAsync(o.Sorumlu, id, "vazgeçildi")));      // atama yok
        await Ata(o, id, "1002", D(40));
        Assert.Equal("yetki", await Kod(() => RevizeService.IptalAsync(o.Saha2, id, "vazgeçildi")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.IptalAsync(o.Sorumlu, id, "x")));               // neden kısa
        await RevizeService.IptalAsync(o.Sorumlu, id, "Proje ertelendi");
        Assert.Equal("IPTAL", await Durum(o, id));
        Assert.Equal(0, await Aktif(o, id, "1002"));
        Assert.Equal(1, await Bildirim(o.Saha1, "GOREV_IPTAL"));
        Assert.Equal(1, await Bildirim(o.Yonetici, "TALEP_IPTAL"));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.IptalAsync(o.Sorumlu, id, "tekrar")));          // zaten iptal
    }

    [SqlFact]
    public async Task Proje_baglami_atanmis_talepte_yalniz_yonetici_degistirir_atamalar_korunur_bildirim_gider()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)));
        Assert.Equal("dogrulama", await Kod(() => TalepService.ProjeDegistirAsync(o.Yonetici, id, "Yeni Ana", null, "Yeni Faaliyet", "Mersin", null)));   // henüz atama yok
        await Ata(o, id, "1002", D(40));
        Assert.Equal("yetki", await Kod(() => TalepService.ProjeDegistirAsync(o.Sorumlu, id, "Yeni Ana", null, "Yeni Faaliyet", "Mersin", null)));
        Assert.Equal("dogrulama", await Kod(() => TalepService.ProjeDegistirAsync(o.Yonetici, id, "", null, "F", "K", null)));
        Assert.Equal("dogrulama", await Kod(() => TalepService.ProjeDegistirAsync(o.Yonetici, id, "Toroman", null, "AY Kabul", "Ankara İvedik", null))); // aynı yol
        await TalepService.ProjeDegistirAsync(o.Yonetici, id, "Yeni Ana", null, "Yeni Faaliyet", "Mersin", "yanlış girilmişti");
        Assert.Equal("Yeni Ana", Convert.ToString(await o.T.SkalerAsync($"SELECT a.ad FROM gorev.talepler t JOIN gorev.proje_havuzu k ON k.id = t.havuz_id JOIN gorev.proje_havuzu f ON f.id = k.ust_id JOIN gorev.proje_havuzu al ON al.id = f.ust_id JOIN gorev.proje_havuzu a ON a.id = al.ust_id WHERE t.id = {id}")));
        Assert.Equal(1, await Aktif(o, id, "1002"));
        Assert.Equal(1, await Bildirim(o.Saha1, "PROJE_DEGISTI"));
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'TALEP_PROJE_DEGISTI'")));
    }

    [SqlFact]
    public async Task Baslamis_gorev_iptal_edilmez_erken_bitis_sonraki_gunleri_kaldirir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var gecmis = await TalepAsync(o, G(D(-3)));
        await o.T.ExecAsync($"INSERT INTO gorev.atamalar (talep_id, sicil_no, tarih, zaman_dilimi) VALUES ({gecmis}, N'1002', '{D(-3)}', 'TAM'); UPDATE gorev.talepler SET durum = 'TAMAMEN_ATANDI' WHERE id = {gecmis};");
        Assert.Equal("dogrulama", await Kod(() => RevizeService.IptalAsync(o.Yonetici, gecmis, "geçmiş")));

        var id = await TalepAsync(o, G(D(40)), G(D(41)), G(D(42)));
        await Ata(o, id, "1002", D(40)); await Ata(o, id, "1002", D(41)); await Ata(o, id, "1006", D(42));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ErkenBitirAsync(o.Sorumlu, id, D(42), "aynı")));     // mevcut son gün
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ErkenBitirAsync(o.Sorumlu, id, D(39), "önce")));     // ilk günden önce
        await RevizeService.ErkenBitirAsync(o.Sorumlu, id, D(41), "Erken bitti");
        Assert.Equal(0, await Aktif(o, id, "1006"));
        Assert.Equal(1, await Aktif(o, id, "1002") > 0 ? 1 : 0);
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {id}")));
        Assert.Equal("TAMAMEN_ATANDI", await Durum(o, id));
        Assert.Equal(1, await Bildirim(o.Saha2, "ERKEN_BITIS"));
    }

    [SqlFact]
    public async Task Ikame_atamayi_yeni_kisiye_tasir_cakismada_karar_sorar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)));
        await Ata(o, id, "1002", D(40));
        var diger = await TalepAsync(o, G(D(40)));
        await Ata(o, diger, "1006", D(40));                                                                     // 1006 aynı gün başka görevde
        Assert.Equal("yetki", await Kod(() => RevizeService.IkameAsync(o.Sorumlu, id, "1002", "1006", null, "REDDET", null)));
        Assert.Equal("cakisma", await Kod(() => RevizeService.IkameAsync(o.Yonetici, id, "1002", "1006", null, "REDDET", null)));
        Assert.Equal(1, await Aktif(o, id, "1002"));                                                            // geri alındı
        await RevizeService.IkameAsync(o.Yonetici, id, "1002", "1006", null, "CIKAR", "hastalandı");
        Assert.Equal(0, await Aktif(o, id, "1002"));
        Assert.Equal(1, await Aktif(o, id, "1006"));
        Assert.Equal(0, await Aktif(o, diger, "1006"));                                                         // çakışan görevden çıkarıldı
        Assert.Equal("TAMAMEN_ATANDI", await Durum(o, id));
        Assert.Equal(1, await Bildirim(o.Saha1, "IKAME_CIKTI"));
        Assert.Equal(1, await Bildirim(o.Saha2, "IKAME_ATANDI"));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.IkameAsync(o.Yonetici, id, "1002", "1006", null, "REDDET", null)));   // eski kişide aktif atama kalmadı
        var cik = await RevizeService.CikarAsync(o.Yonetici, id, "1006", null, null, "Görevden alındı");
        Assert.Equal("ONAY_BEKLIYOR", P(cik, "durum"));
        Assert.Equal("yetki", await Kod(() => RevizeService.CikarAsync(o.Sorumlu, id, "1006", null, null, "deneme")));
    }

    [SqlFact]
    public async Task Revize_onaya_gider_kisi_sayisi_degisir_azaltma_atamayi_korur_ve_sorumlu_devredilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ReviziteAsync(o.Sorumlu, id, "Yeni metin", null, null, null, null, "neden")));   // atama yok
        await Ata(o, id, "1002", D(40));
        var r = await RevizeService.ReviziteAsync(o.Sorumlu, id, "Yeni görev metni", null, "08:00", "17:00", null, "içerik değişti");
        Assert.Equal("BEKLIYOR", P(r, "durum"));
        Assert.Equal(1, await Bildirim(o.Yonetici, "REVIZE_TALEP"));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.ReviziteAsync(o.Sorumlu, id, "Bir daha", null, null, null, null, null)));        // bekleyen var
        Assert.Single(Liste(await RevizeService.RevizeListeAsync(o.Sorumlu, id, "BEKLIYOR")));
        Assert.Equal("yetki", await Kod(() => RevizeService.RevizeOnaylaAsync(o.Sorumlu, N(r.GetType().GetProperty("id")!.GetValue(r)))));
        await RevizeService.RevizeOnaylaAsync(o.Yonetici, N(r.GetType().GetProperty("id")!.GetValue(r)));
        Assert.Equal("Yeni görev metni", Convert.ToString(await o.T.SkalerAsync($"SELECT gorev_metni FROM gorev.talepler WHERE id = {id}")));
        Assert.Equal("08:00", Convert.ToString(await o.T.SkalerAsync($"SELECT CONVERT(CHAR(5), saat_baslangic, 108) FROM gorev.talepler WHERE id = {id}")));
        Assert.Equal(1, await Bildirim(o.Sorumlu, "REVIZE_ONAY"));

        // kişi sayısı artar: durum kısmen kalır; Yönetici doğrudan uygular
        await RevizeService.ReviziteAsync(o.Yonetici, id, null, null, null, null, new[] { G(D(40), 2), G(D(41), 2) }, "ek personel");
        Assert.Equal(4, N(await o.T.SkalerAsync($"SELECT SUM(kisi_sayisi) FROM gorev.talep_gunleri WHERE talep_id = {id}")));
        Assert.Equal("KISMEN_ATANDI", await Durum(o, id));
        // atanmış günü kaldıran revize onaylanamaz; revize beklemede kalır
        var r2 = await RevizeService.ReviziteAsync(o.Sorumlu, id, null, null, null, null, new[] { G(D(41), 2) }, "gün kalktı");
        var r2id = N(r2.GetType().GetProperty("id")!.GetValue(r2));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.RevizeOnaylaAsync(o.Yonetici, r2id)));
        Assert.Equal(2, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {id}")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.RevizeReddetAsync(o.Yonetici, r2id, "x")));
        await RevizeService.RevizeReddetAsync(o.Yonetici, r2id, "Atanmış gün kaldırılamaz");
        Assert.Equal(1, await Bildirim(o.Sorumlu, "REVIZE_RET"));
        var r3 = await RevizeService.ReviziteAsync(o.Sorumlu, id, "Geri çekilecek", null, null, null, null, null);
        await RevizeService.RevizeGeriCekAsync(o.Sorumlu, N(r3.GetType().GetProperty("id")!.GetValue(r3)));
        Assert.Empty(Liste(await RevizeService.RevizeListeAsync(o.Sorumlu, id, "BEKLIYOR")));

        // sorumlu devri
        Assert.Equal("yetki", await Kod(() => RevizeService.DevretAsync(o.Sorumlu, id, "1007", "x")));
        Assert.Equal("dogrulama", await Kod(() => RevizeService.DevretAsync(o.Yonetici, id, "9999", null)));
        await RevizeService.DevretAsync(o.Yonetici, id, "1007", "Görev değişti");
        Assert.Equal("1007", Convert.ToString(await o.T.SkalerAsync($"SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = {id}")));
        Assert.Single(Liste(await RevizeService.DevirListeAsync(o.Yonetici, id)));
        Assert.Equal(1, await Bildirim(o.Sorumlu, "SORUMLU_DEVIR"));
    }

    [SqlFact]
    public async Task Sure_uzatma_mevcut_atananlari_yeni_gunlere_otomatik_atar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)));
        await Ata(o, id, "1002", D(40));
        var diger = await TalepAsync(o, G(D(42)));
        await Ata(o, diger, "1002", D(42));                                                                     // 1002 D(42)'de başka görevde
        var r = await RevizeService.ReviziteAsync(o.Yonetici, id, null, null, null, null,
            new[] { G(D(40)), G(D(41)), G(D(42)), G(D(43)) }, "süre uzadı");
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1002' AND tarih = '{D(43)}' AND durum = 'AKTIF'")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1002' AND tarih = '{D(42)}' AND durum = 'AKTIF'")));   // çakışan atlandı
        Assert.Equal(1, await Aktif(o, diger, "1002"));                                                         // başka görevden çıkarılmadı
        Assert.Contains("yapılamadı", P(r, "uyari"));
        Assert.Equal(1, await Bildirim(o.Saha1, "GOREV_UZATILDI"));
    }

    [SqlFact]
    public async Task Dilim74_gun_atlayan_revize_cakisan_gunleri_gecer_bos_gunlere_atar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)));                                                                 // B: yalnız ilk gün
        await Ata(o, id, "1002", D(40));
        var a = await TalepAsync(o, G(D(42)), G(D(43)));                                                        // A: 1002'nin çarşamba-perşembe görevi
        await Ata(o, a, "1002", D(42)); await Ata(o, a, "1002", D(43));
        await RevizeService.ReviziteAsync(o.Yonetici, id, null, null, null, null,
            new[] { G(D(40)), G(D(41)), G(D(44)) }, "gün atlayan revize");                                      // Pzt, Sal, Cum (Çar-Per atlandı)
        Assert.Equal(3, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {id}")));
        Assert.Equal(0, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.talep_gunleri WHERE talep_id = {id} AND tarih IN ('{D(42)}','{D(43)}')")));
        Assert.Equal(3, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1002' AND durum = 'AKTIF'")));
        Assert.Equal(2, await Aktif(o, a, "1002"));                                                             // A görevinden çıkarılmadı
    }

    [SqlFact]
    public async Task Dilim80_eksik_kontenjan_geri_al_takvim_ve_temizlik()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(1)), G(D(2)));
        // eksik kontenjan: iki gün de boş
        var u = (System.Collections.IList)await YonetimService.EksikKontenjanAsync(o.Yonetici, 3);
        Assert.True(u.Count >= 1);
        Assert.Equal("yetki", await Kod(() => YonetimService.EksikKontenjanAsync(o.Sorumlu, 3)));
        await Ata(o, id, "1002", D(1)); await Ata(o, id, "1002", D(2));
        var u2 = (System.Collections.IList)await YonetimService.EksikKontenjanAsync(o.Yonetici, 3);
        Assert.True(u2.Count < u.Count || u2.Count == 0);
        // çıkarma + geri alma
        await RevizeService.CikarAsync(o.Yonetici, id, "1002", null, null, "Deneme");
        Assert.Equal(0, await Aktif(o, id, "1002"));
        var zaman = Convert.ToString(await o.T.SkalerAsync($"SELECT CONVERT(VARCHAR(19), MIN(cikarma_tarihi), 126) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1002'"))!;
        await YonetimService.CikarmaGeriAlAsync(o.Yonetici, id, "1002", zaman);
        Assert.Equal(2, await Aktif(o, id, "1002"));
        Assert.Equal("yetki", await Kod(() => YonetimService.CikarmaGeriAlAsync(o.Sorumlu, id, "1002", zaman)));
        Assert.Equal("dogrulama", await Kod(() => YonetimService.CikarmaGeriAlAsync(o.Yonetici, id, "1002", zaman)));   // zaten aktif: geri alınacak kayıt yok
        // takvim
        var ay = DateTime.Today.AddDays(1);
        var tk = (System.Collections.IList)await YonetimService.PersonelTakvimAsync(o.Yonetici, "1002", ay.Year, ay.Month);
        Assert.True(tk.Count >= 1);
        Assert.Equal("yetki", await Kod(() => YonetimService.PersonelTakvimAsync(o.Sorumlu, "1002", ay.Year, ay.Month)));
        // temizlik: yeni kayıt silinmez, ay sınırı doğrulanır
        var say = await YonetimService.TemizlikAsync(o.Yonetici, 18, true);
        Assert.NotNull(say);
        Assert.Equal("dogrulama", await Kod(() => YonetimService.TemizlikAsync(o.Yonetici, 1, true)));
        Assert.Equal("yetki", await Kod(() => YonetimService.TemizlikAsync(o.Sorumlu, 18, true)));
    }

    [SqlFact]
    public async Task Dilim82_ikame_geri_alma_ve_adres_listeleri()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(50)), G(D(51)));
        await Ata(o, id, "1002", D(50)); await Ata(o, id, "1002", D(51));
        await RevizeService.IkameAsync(o.Yonetici, id, "1002", "1006", null, "REDDET", null, null);
        Assert.Equal(0, await Aktif(o, id, "1002"));
        Assert.Equal(2, await Aktif(o, id, "1006"));
        var zaman = Convert.ToString(await o.T.SkalerAsync($"SELECT CONVERT(VARCHAR(19), MIN(cikarma_tarihi), 126) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1002' AND durum = 'CIKARILDI'"))!;
        Assert.Equal("yetki", await Kod(() => YonetimService.IkameGeriAlAsync(o.Sorumlu, id, "1002", zaman)));
        await YonetimService.IkameGeriAlAsync(o.Yonetici, id, "1002", zaman);
        Assert.Equal(2, await Aktif(o, id, "1002"));
        Assert.Equal(0, await Aktif(o, id, "1006"));
        Assert.Equal("dogrulama", await Kod(() => YonetimService.IkameGeriAlAsync(o.Yonetici, id, "1002", zaman)));   // zaten geri alındı
        // adres listeleri: kişiye özel, aynı adla güncellenir, geçersiz adres kaydedilmez
        await YonetimService.AdresListeKaydetAsync(o.Yonetici, "Müdürlük", "a@kurum.gov.tr; b@kurum.gov.tr");
        await YonetimService.AdresListeKaydetAsync(o.Yonetici, "Müdürlük", "c@kurum.gov.tr");
        var l = (System.Collections.IList)await YonetimService.AdresListeleriAsync(o.Yonetici);
        Assert.Single(l);
        Assert.Empty((System.Collections.IList)await YonetimService.AdresListeleriAsync(o.Sorumlu));
        Assert.Equal("dogrulama", await Kod(() => YonetimService.AdresListeKaydetAsync(o.Yonetici, "Kötü", "kotu-adres")));
        var lid = N(l[0]!.GetType().GetProperty("id")!.GetValue(l[0]));
        Assert.Equal("dogrulama", await Kod(() => YonetimService.AdresListeSilAsync(o.Sorumlu, lid)));
        await YonetimService.AdresListeSilAsync(o.Yonetici, lid);
        Assert.Empty((System.Collections.IList)await YonetimService.AdresListeleriAsync(o.Yonetici));
    }

    [SqlFact]
    public async Task Dilim84_eposta_muaf_kisi_plana_ve_kuyruga_girmez()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("UPDATE gorev.personel SET eposta = N'kisi' + sicil_no + N'@kurum.gov.tr', aktif = 1;");
        Assert.Equal("yetki", await Kod(() => YonetimService.EpostaMuafListeAsync(o.Sorumlu)));
        Assert.Equal("yetki", await Kod(() => YonetimService.EpostaMuafKaydetAsync(o.Sorumlu, new[] { "1002" })));
        Assert.Equal("dogrulama", await Kod(() => YonetimService.EpostaMuafKaydetAsync(o.Yonetici, new[] { "9999999" })));
        await YonetimService.EpostaMuafKaydetAsync(o.Yonetici, new[] { "1002" });
        Assert.Single((System.Collections.IList)await YonetimService.EpostaMuafListeAsync(o.Yonetici));
        var id = await TalepAsync(o, G(D(1)));
        await Ata(o, id, "1002", D(1));
        var hafta = DateTime.Today.AddDays(1).Date;
        var plan = await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", true), ("@yaz", false));
        Assert.DoesNotContain(plan, r => Convert.ToString(r["sicil_no"]) == "1002");
        Assert.Equal(0, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE alici_sicil = N'1002'")));
        // liste boşaltılınca kişi yeniden plana girer
        await YonetimService.EpostaMuafKaydetAsync(o.Yonetici, new string[0]);
        plan = await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", true), ("@yaz", false));
        Assert.Contains(plan, r => Convert.ToString(r["sicil_no"]) == "1002");
    }

    [SqlFact]
    public async Task Dilim83_haftalik_ozet_alicilar_icerik_ve_gonderim_kaydi()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("UPDATE gorev.personel SET eposta = N'kisi' + sicil_no + N'@kurum.gov.tr', aktif = 1;");
        var id = await TalepAsync(o, G(D(1)));
        await Ata(o, id, "1002", D(1));
        var hafta = DateTime.Today.AddDays(1).Date;
        // ayar: yalnız Yönetici; varsayılan kapalı
        Assert.Equal("yetki", await Kod(() => HaftalikOzetService.AyarAsync(o.Sorumlu)));
        Assert.Equal("dogrulama", await Kod(() => HaftalikOzetService.AyarKaydetAsync(o.Yonetici, true, "25:00", true, true, true, true)));
        await HaftalikOzetService.AyarKaydetAsync(o.Yonetici, true, "08:00", true, true, true, true);
        // ek alıcı
        await HaftalikOzetService.EkKaydetAsync(o.Yonetici, new[] { "1006" });
        Assert.Single((System.Collections.IList)await HaftalikOzetService.EkListeAsync(o.Yonetici));
        Assert.Equal("yetki", await Kod(() => HaftalikOzetService.EkKaydetAsync(o.Sorumlu, new[] { "1006" })));
        Assert.Equal("dogrulama", await Kod(() => HaftalikOzetService.EkKaydetAsync(o.Yonetici, new[] { "9999999" })));   // kadroda olmayan
        // plan: SAHA (1002), SORUMLU (görevi açan), EK (1006)
        var plan = await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", true), ("@yaz", false));
        Assert.Contains(plan, r => Convert.ToString(r["sicil_no"]) == "1002" && Convert.ToString(r["tur"]) == "SAHA");
        Assert.Contains(plan, r => Convert.ToString(r["tur"]) == "SORUMLU");
        Assert.Contains(plan, r => Convert.ToString(r["sicil_no"]) == "1006" && Convert.ToString(r["tur"]) == "EK");
        Assert.Equal(plan.Count, plan.Select(r => Convert.ToString(r["sicil_no"])).Distinct().Count());   // kişi başı tek posta
        // gönderim (taklit): hepsi gider, içerik rolüne göre
        var giden = new List<(string Adres, string Html)>();
        HaftalikOzetService.Gonderici fake = (adres, konu, html, cc) => { giden.Add((adres, html)); return Task.FromResult(PostaSonucu.Tamam); };
        var r1 = await HaftalikOzetService.CalistirAsync(o.Yonetici, true, fake, hafta);
        Assert.Equal(plan.Count, r1.Gonderilen);
        Assert.Equal(0, r1.Hatali);
        Assert.All(giden, g => Assert.Contains("<table", g.Html));
        var saha = giden.First(g => g.Adres == "kisi1002@kurum.gov.tr");
        Assert.Contains("Ahmet Sümbül", System.Net.WebUtility.HtmlDecode(saha.Html));   // Dilim 96: görsel tabloda sicil sütunu yok, kişi adı var
        // ikinci çalıştırma: zaten gönderildi
        var r2 = await HaftalikOzetService.CalistirAsync(o.Yonetici, true, fake, hafta);
        Assert.Equal(0, r2.Gonderilen);
        Assert.Equal("yetki", await Kod(() => HaftalikOzetService.CalistirAsync(o.Sorumlu, true, fake, hafta)));
        var gecmis = (System.Collections.IList)await HaftalikOzetService.GecmisAsync(o.Yonetici);
        Assert.True(gecmis.Count >= plan.Count);
        // hata: kalıcı hata durdurur, HATA kaydedilir; zorla ile yeniden denenir
        await o.T.ExecAsync("DELETE FROM gorev.haftalik_ozet_gonderim;");
        HaftalikOzetService.Gonderici bozuk = (a, k, h, c) => Task.FromResult(new PostaSonucu("Outlook yok", true));
        var r3 = await HaftalikOzetService.CalistirAsync(o.Yonetici, true, bozuk, hafta);
        Assert.True(r3.Durduruldu);
        Assert.Equal(1, r3.Hatali);
        Assert.Equal(1, N(await o.T.SkalerAsync("SELECT COUNT(*) FROM gorev.haftalik_ozet_gonderim WHERE durum = 'HATA'")));
        var r4 = await HaftalikOzetService.CalistirAsync(o.Yonetici, true, fake, hafta);
        Assert.Equal(plan.Count, r4.Gonderilen);
        // otomatik (zorla değil): ayar kapalıyken hiçbir şey dönmez
        await HaftalikOzetService.AyarKaydetAsync(o.Yonetici, false, "08:00", true, true, true, true);
        await o.T.ExecAsync("DELETE FROM gorev.haftalik_ozet_gonderim;");
        var r5 = await HaftalikOzetService.CalistirAsync(o.Yonetici, false, fake, hafta);
        Assert.Equal(0, r5.Gonderilen);
    }

    [SqlFact]
    public async Task Dilim77_tek_gunluk_ikame_yalniz_o_gunu_degistirir_ve_talep_denetim_gunlugu_dolar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var id = await TalepAsync(o, G(D(40)), G(D(41)), G(D(42)));
        await Ata(o, id, "1002", D(40)); await Ata(o, id, "1002", D(41)); await Ata(o, id, "1002", D(42));
        await RevizeService.IkameAsync(o.Yonetici, id, "1002", "1006", null, "REDDET", null, D(41));
        Assert.Equal(1, N(await o.T.SkalerAsync($"SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = {id} AND sicil_no = N'1006' AND durum = 'AKTIF' AND tarih = '{D(41)}'")));
        Assert.Equal(2, await Aktif(o, id, "1002"));                                                            // diğer günler eski kişide kalır
        var l = (System.Collections.IList)await RevizeService.TalepDenetimAsync(o.Yonetici, id);
        Assert.True(l.Count >= 3);                                                                              // atamalar + ikame + çıkarma
        Assert.Equal("yetki", await Kod(() => RevizeService.TalepDenetimAsync(o.Sorumlu, id)));
    }

    [SqlFact]
    public async Task Sorumlu_baska_sorumlu_adina_vekaleten_talep_acar()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'TESTALAN\\vekil.sorumlu', N'1007', 1);");
        Task<object> Ac(string? sahip) => TalepService.KaydetAsync(o.Sorumlu, null, sahip, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            new[] { new TalepService.GunGirdisi(D(40), "TAM", 1) }, Array.Empty<string>(), false);
        Assert.Equal("dogrulama", await Kod(() => Ac("1006")));                                                    // Sorumlu rolünde olmayan kişi adına açılamaz
        var a = await Ac("1007");
        var id = N(a.GetType().GetProperty("id")!.GetValue(a));
        Assert.Equal("1007", Convert.ToString(await o.T.SkalerAsync($"SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = {id}")));
        Assert.Contains(Liste(await TalepService.ListeAsync(o.Sorumlu, null)), x => N(x.GetType().GetProperty("id")!.GetValue(x)) == id);   // açan kişi listede görür
        Assert.Equal("1007", Convert.ToString(await o.T.SkalerAsync($"SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = {id}")));
        var pers = Liste(await SenaryoService.RolPersonelAsync(o.Sorumlu, "SORUMLU", null));
        Assert.Contains(pers, x => P(x, "sicil") == "1007");                                                       // Sorumlu da vekil listesini okur
        // Dilim 45: vekâleten talepte "Talep Eden" adı (açan hesap ≠ talep sahibi); kendi adına açılan ve eski araçtan gelen talepte NULL
        var vekil = Convert.ToString(await o.T.SkalerAsync($"SELECT gorev.fn_talep_vekil_adi(acan_hesap, sorumlu_sicil_no, kaynak) FROM gorev.talepler WHERE id = {id}"));
        Assert.False(string.IsNullOrWhiteSpace(vekil));
        Assert.Equal("", Convert.ToString(await o.T.SkalerAsync($"SELECT gorev.fn_talep_vekil_adi(acan_hesap, sorumlu_sicil_no, N'ESKI_ARAC') FROM gorev.talepler WHERE id = {id}")));
        Assert.Equal("", Convert.ToString(await o.T.SkalerAsync($"SELECT gorev.fn_talep_vekil_adi(acan_hesap, gorev.fn_hesap_sicil(acan_hesap), kaynak) FROM gorev.talepler WHERE id = {id}")));
    }

    [SqlFact]
    public async Task Dilim98_tekrar_secenegi_gonderilenleri_yeniden_plana_alir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        await o.T.ExecAsync("UPDATE gorev.personel SET eposta = N'kisi' + sicil_no + N'@kurum.gov.tr', aktif = 1;");
        var id = await TalepAsync(o, G(D(1)));
        await Ata(o, id, "1002", D(1));
        var hafta = DateTime.Today.AddDays(1).Date;
        await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_kaydet", ("@bas", hafta), ("@sicil", "1002"), ("@tur", "SAHA"), ("@durum", "GONDERILDI"), ("@hata", (object?)null));
        var plan = await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", true), ("@yaz", false), ("@tekrar", false));
        Assert.DoesNotContain(plan, r => Convert.ToString(r["sicil_no"]) == "1002");   // gönderilmiş: normal elle gönderimde yok
        plan = await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", true), ("@yaz", false), ("@tekrar", true));
        Assert.Contains(plan, r => Convert.ToString(r["sicil_no"]) == "1002");          // tekrar: yeniden plana girer
        // otomatik (zorla=0) gönderimde tekrar etkisizdir
        Assert.Equal(0, (await o.Yonetici.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta), ("@zorla", false), ("@yaz", false), ("@tekrar", true))).Count(r => Convert.ToString(r["sicil_no"]) == "1002"));
    }
}
