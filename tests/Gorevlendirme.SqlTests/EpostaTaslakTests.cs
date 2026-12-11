using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 49 (034): 15 olay taslağı, yer tutucular, zorunlu olay kilidi, olay bazında CC, talep gönderme / kişiye atama tetikleri.</summary>
public class EpostaTaslakTests
{
    private static async Task<string> Kod(Func<Task> f) => (await Assert.ThrowsAsync<GorevException>(f)).Code;
    private static async Task<int> N(TestDb t, string sql) => Convert.ToInt32(await t.SkalerAsync(sql));
    private static async Task<string> S(TestDb t, string sql) => Convert.ToString(await t.SkalerAsync(sql)) ?? "";

    private static async Task<(TestDb T, SqlService Yon, SqlService Saha, int TalepId)> HazirAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (hy, yon) = await t.KisiAsync();
        var (_, saha) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, gsm_no, eposta) VALUES
            (N'9', N'Yönetici Kişi', N'M', NULL, N'yonetici@ornek.kurum'),
            (N'1', N'Sorumlu Kişi', N'A', N'0555 111 22 33', N'sorumlu@ornek.kurum'),
            (N'2', N'Atanan Kişi', N'A', NULL, N'atanan@ornek.kurum'),
            (N'3', N'Müdür Kişi', N'A', NULL, N'mudur@ornek.kurum');
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);
            INSERT INTO gorev.proje_havuzu (seviye, ad) VALUES (1, N'Ana');
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 2, N'Alt', id FROM gorev.proje_havuzu WHERE seviye = 1;
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 3, N'Faaliyet', id FROM gorev.proje_havuzu WHERE seviye = 2;
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 4, N'Yerleşke X', id FROM gorev.proje_havuzu WHERE seviye = 3;
            INSERT INTO gorev.talepler (sorumlu_sicil_no, havuz_id, gorev_metni, saat_baslangic, saat_bitis, durum, ilk_tarih, son_tarih)
              SELECT N'1', id, N'Deneme', '08:30', '17:30', 'TASLAK', '2027-01-12', '2027-01-14' FROM gorev.proje_havuzu WHERE seviye = 4;");
        return (t, yon, saha, await N(t, "SELECT MAX(id) FROM gorev.talepler"));
    }

    [SqlFact]
    public async Task On_bes_olay_tohumlanir_hepsi_acik_yalniz_5_zorunlu()
    {
        var (t, yon, _, _) = await HazirAsync(); await using var _t = t;
        Assert.Equal(20, await N(t, "SELECT COUNT(*) FROM gorev.eposta_taslak WHERE acik = 1"));
        Assert.Equal("5", await S(t, "SELECT CAST(olay_no AS NVARCHAR(5)) FROM gorev.eposta_taslak WHERE zorunlu = 1"));
        Assert.Equal(20, ((System.Collections.IList)await EpostaService.OlayListeAsync(yon)).Count);
    }

    [SqlFact]
    public async Task Talep_onaya_gidince_yoneticiye_taslakla_posta_yer_tutucular_dolar()
    {
        var (t, _, _, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1 AND alici_sicil = N'9' AND durum = 'BEKLIYOR'"));
        var konu = await S(t, "SELECT konu FROM gorev.eposta_kuyrugu WHERE olay_no = 1");
        var govde = await S(t, "SELECT govde FROM gorev.eposta_kuyrugu WHERE olay_no = 1");
        Assert.Contains("TLP-", konu); Assert.DoesNotContain("{", konu + govde);
        Assert.Contains("Sayın Yönetici Kişi", govde); Assert.Contains("Ana › Alt", govde); Assert.Contains("Faaliyet", govde);
        Assert.Contains("Yerleşke X", govde); Assert.Contains("12 Ocak - 14 Ocak (3 gün)", govde); Assert.Contains("08:30 - 17:30", govde);
        Assert.Contains("Proje Sorumlusu: Sorumlu Kişi", govde);
        await t.ExecAsync($"UPDATE gorev.talepler SET gorev_metni = N'Değişti' WHERE id = {id};");   // durum aynı: yeni posta yok
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1"));
    }

    [SqlFact]
    public async Task Dilim72_ek_alici_eklenir_standart_kapatilabilir_zorunlu_olayda_kapatilamaz()
    {
        var (t, yon, saha, id) = await HazirAsync(); await using var _t = t;
        await EpostaService.AliciKaydetAsync(yon, 1, "[{\"tip\":\"KISI\",\"sicilNo\":\"3\"}]", true);
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1 AND alici_sicil = N'9'"));
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1 AND alici_sicil = N'3'"));
        await EpostaService.AliciKaydetAsync(yon, 1, "[{\"tip\":\"KISI\",\"sicilNo\":\"3\"}]", false);
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'TASLAK' WHERE id = {id}; DELETE FROM gorev.eposta_kuyrugu; UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1 AND alici_sicil = N'9'"));
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 1 AND alici_sicil = N'3'"));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.AliciKaydetAsync(yon, 1, "[]", false)));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.AliciKaydetAsync(yon, 5, "[{\"tip\":\"KISI\",\"sicilNo\":\"3\"}]", false)));
        Assert.Equal("yetki", await Kod(() => EpostaService.AliciKaydetAsync(saha, 1, "[]", true)));
    }

    [SqlFact]
    public async Task Dilim76_yonetici_epostayi_susturunca_islem_yapilir_bildirim_olusur_posta_uretilmez()
    {
        var (t, yon, _, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id}; DELETE FROM gorev.eposta_kuyrugu;");
        SqlService.EpostaSus.Value = true;
        try { await AtamaService.ReddetAsync(yon, id, "Deneme"); } finally { SqlService.EpostaSus.Value = false; }
        Assert.Equal("REDDEDILDI", await S(t, $"SELECT durum FROM gorev.talepler WHERE id = {id}"));
        Assert.True(await N(t, "SELECT COUNT(*) FROM gorev.bildirimler WHERE tur = 'REDDEDILDI'") >= 1);   // uygulama içi bildirim korunur
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu"));
    }

    [SqlFact]
    public async Task Kisiye_atama_ve_atandi_bildirimi_olay_2_taslagiyla_gider_cc_kurali_uygulanir()
    {
        var (t, yon, _, id) = await HazirAsync(); await using var _t = t;
        await EpostaService.CcKaydetAsync(yon, 2, "[{\"tip\":\"TALEP_SORUMLUSU\"},{\"tip\":\"KISI\",\"sicilNo\":\"3\"},{\"tip\":\"YONETICILER\"}]");
        await t.ExecAsync($"INSERT INTO gorev.atamalar (talep_id, sicil_no, tarih, zaman_dilimi) VALUES ({id}, N'2', '2027-01-12', 'TAM'), ({id}, N'2', '2027-01-13', 'TAM');");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 2 AND alici_sicil = N'2'"));   // iki gün tek posta
        var cc = await S(t, "SELECT cc FROM gorev.eposta_kuyrugu WHERE olay_no = 2");
        Assert.Contains("sorumlu@ornek.kurum", cc); Assert.Contains("mudur@ornek.kurum", cc); Assert.Contains("yonetici@ornek.kurum", cc);
        Assert.DoesNotContain("atanan@ornek.kurum", cc);                                                           // asıl alıcı CC'de tekrar yazılmaz
    }

    [SqlFact]
    public async Task Kapali_olay_posta_uretmez_zorunlu_olay_kapatilamaz_ve_genel_kapali_olsa_da_gider()
    {
        var (t, yon, saha, _) = await HazirAsync(); await using var _t = t;
        await EpostaService.OlayAcAsync(yon, 3, false);
        await t.ExecAsync("INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'1', 'REDDEDILDI', N'x');");
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu"));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.OlayAcAsync(yon, 5, false)));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.TurKaydetAsync(yon, "GOREV_CIKARILDI", false)));
        await EpostaService.OlayAcAsync(yon, null, false);                                                         // toplu kapatma: zorunlu açık kalır
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_taslak WHERE acik = 1"));
        await EpostaService.GenelKaydetAsync(yon, false);
        await t.ExecAsync("INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'2', 'GOREV_CIKARILDI', N'Çıkarıldınız');");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 5"));
        await EpostaService.OlayAcAsync(yon, null, true);
        Assert.Equal(20, await N(t, "SELECT COUNT(*) FROM gorev.eposta_taslak WHERE acik = 1"));
    }

    [SqlFact]
    public async Task Vekaleten_talep_gidince_sorumluya_ve_vekaleten_acana_olay_16_postasi_gider()
    {
        var (t, _, _, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET acan_hesap = (SELECT hesap FROM gorev.kullanici_yetki_istisna WHERE sicil_no = N'9') WHERE id = {id};");
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 16 AND alici_sicil = N'1'"));
        Assert.Equal(1, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 16 AND alici_sicil = N'9'"));
        var govde = await S(t, "SELECT TOP 1 govde FROM gorev.eposta_kuyrugu WHERE olay_no = 16");
        Assert.Contains("vekâleten", govde); Assert.DoesNotContain("{", govde);
    }

    [SqlFact]
    public async Task Vekalet_degilse_ya_da_eski_arac_kaydiysa_olay_16_gitmez()
    {
        var (t, _, _, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");   // acan_hesap boş
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 16"));
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'TASLAK' WHERE id = {id};");
        await t.ExecAsync($"UPDATE gorev.talepler SET acan_hesap = (SELECT hesap FROM gorev.kullanici_yetki_istisna WHERE sicil_no = N'9'), kaynak = 'ESKI_ARAC' WHERE id = {id};");
        await t.ExecAsync($"UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = {id};");
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 16"));
    }

    [SqlFact]
    public async Task Taslak_kaydet_sifirla_ve_cc_dogrulama_yalniz_yonetici()
    {
        var (t, yon, saha, _) = await HazirAsync(); await using var _t = t;
        Assert.Equal("yetki", await Kod(() => EpostaService.OlayListeAsync(saha)));
        Assert.Equal("yetki", await Kod(() => EpostaService.OlayKaydetAsync(saha, 3, "k", "g")));
        Assert.Equal("yetki", await Kod(() => EpostaService.CcKaydetAsync(saha, 3, "[]")));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.OlayKaydetAsync(yon, 3, " ", "g")));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.OlayKaydetAsync(yon, 77, "k", "g")));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.CcKaydetAsync(yon, 3, "[{\"tip\":\"KISI\",\"sicilNo\":\"YOK\"}]")));
        Assert.Equal("dogrulama", await Kod(() => EpostaService.CcKaydetAsync(yon, 3, "[{\"tip\":\"BILINMEZ\"}]")));
        await EpostaService.OlayKaydetAsync(yon, 3, "Özel konu {talep_no}", "Merhaba {alici_adi}");
        await t.ExecAsync("INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj) VALUES (N'1', 'REDDEDILDI', N'x');");
        Assert.StartsWith("Özel konu", await S(t, "SELECT konu FROM gorev.eposta_kuyrugu WHERE olay_no = 3"));
        await EpostaService.OlaySifirlaAsync(yon, 3);
        Assert.Equal(0, await N(t, "SELECT COUNT(*) FROM gorev.eposta_taslak WHERE olay_no = 3 AND konu_sablon <> konu_varsayilan"));
        Assert.Equal(2, await N(t, "SELECT COUNT(*) FROM gorev.islem_log WHERE islem = N'EPOSTA_TASLAK'"));
    }
}
