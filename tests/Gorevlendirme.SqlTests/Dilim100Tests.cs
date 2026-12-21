using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 100 (075): vekâleten açılan talepte onay (ATANDI) ve ret (REDDEDILDI) e-postası talebi açana da gider.</summary>
public class Dilim100Tests
{
    private static async Task<int> N(TestDb t, string sql) => Convert.ToInt32(await t.SkalerAsync(sql));

    /// <summary>Sicil 9 = Yönetici (hesap hy), 1 = talep sorumlusu, 2 = atanan saha personeli. Talep taslak; açan henüz boş.</summary>
    private static async Task<(TestDb T, string YonHesap, int TalepId)> HazirAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.Migrator.UygulaAsync(false);
        var (hy, _) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum, gsm_no, eposta) VALUES
            (N'9', N'Yönetici Kişi', N'M', NULL, N'yonetici@ornek.kurum'),
            (N'1', N'Sorumlu Kişi', N'A', NULL, N'sorumlu@ornek.kurum'),
            (N'2', N'Atanan Kişi', N'A', NULL, N'atanan@ornek.kurum');
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'9', 1);
            INSERT INTO gorev.proje_havuzu (seviye, ad) VALUES (1, N'Ana');
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 2, N'Alt', id FROM gorev.proje_havuzu WHERE seviye = 1;
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 3, N'Faaliyet', id FROM gorev.proje_havuzu WHERE seviye = 2;
            INSERT INTO gorev.proje_havuzu (seviye, ad, ust_id) SELECT 4, N'Yerleşke X', id FROM gorev.proje_havuzu WHERE seviye = 3;
            INSERT INTO gorev.talepler (sorumlu_sicil_no, havuz_id, gorev_metni, saat_baslangic, saat_bitis, durum, ilk_tarih, son_tarih)
              SELECT N'1', id, N'Deneme', '08:30', '17:30', 'TASLAK', '2027-01-12', '2027-01-14' FROM gorev.proje_havuzu WHERE seviye = 4;");
        return (t, hy, await N(t, "SELECT MAX(id) FROM gorev.talepler"));
    }

    private static Task Bildirim(TestDb t, string sicil, string tur, int talep) =>
        t.ExecAsync($"INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (N'{sicil}', '{tur}', N'Deneme bildirimi', {talep});");

    private static Task<int> Say(TestDb t, int olay, string alici, int talep) =>
        N(t, $"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = {olay} AND alici_sicil = N'{alici}' AND talep_id = {talep}");

    [SqlFact]
    public async Task Vekaleten_acilan_talepte_onay_ve_ret_postasi_acana_da_gider()
    {
        var (t, hy, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET acan_hesap = N'{hy}' WHERE id = {id};");
        await Bildirim(t, "1", "ATANDI", id);
        Assert.Equal(1, await Say(t, 2, "1", id));   // proje sorumlusu
        Assert.Equal(1, await Say(t, 2, "9", id));   // vekâleten açan
        await Bildirim(t, "1", "REDDEDILDI", id);
        Assert.Equal(1, await Say(t, 3, "1", id));
        Assert.Equal(1, await Say(t, 3, "9", id));
        Assert.Equal("yonetici@ornek.kurum", Convert.ToString(await t.SkalerAsync($"SELECT TOP 1 alici_adres FROM gorev.eposta_kuyrugu WHERE olay_no = 2 AND alici_sicil = N'9' AND talep_id = {id}")));
    }

    [SqlFact]
    public async Task Vekalet_degilse_ya_da_acan_sorumluysa_ek_posta_gitmez()
    {
        var (t, _, id) = await HazirAsync(); await using var _t = t;
        await Bildirim(t, "1", "ATANDI", id);   // açan boş
        Assert.Equal(1, await Say(t, 2, "1", id));
        Assert.Equal(1, await N(t, $"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 2 AND talep_id = {id}"));
        // Açan sorumlunun kendisi: sorumluya tek posta gider, ikinci satır eklenmez.
        var (hs, _) = await t.KisiAsync();
        await t.ExecAsync($"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1', 1); UPDATE gorev.talepler SET acan_hesap = N'{hs}' WHERE id = {id};");
        await Bildirim(t, "1", "REDDEDILDI", id);
        Assert.Equal(1, await N(t, $"SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE olay_no = 3 AND talep_id = {id}"));
    }

    [SqlFact]
    public async Task Acan_ek_alici_kuralinda_da_varsa_cift_posta_gitmez()
    {
        var (t, hy, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET acan_hesap = N'{hy}' WHERE id = {id}; INSERT INTO gorev.eposta_alici_kural (olay_no, tip) VALUES (2, 'TALEP_ACAN');");
        await Bildirim(t, "1", "ATANDI", id);
        Assert.Equal(1, await Say(t, 2, "9", id));   // hem varsayılan hem ek alıcı kuralı: tek satır
        Assert.Equal(1, await Say(t, 2, "1", id));
    }

    [SqlFact]
    public async Task Atanan_personele_giden_kisisel_atama_postasi_acana_gitmez()
    {
        var (t, hy, id) = await HazirAsync(); await using var _t = t;
        await t.ExecAsync($"UPDATE gorev.talepler SET acan_hesap = N'{hy}' WHERE id = {id};");
        await Bildirim(t, "2", "ATAMA_KISI", id);
        Assert.Equal(1, await Say(t, 2, "2", id));   // saha personeli kendi postasını alır
        Assert.Equal(0, await Say(t, 2, "9", id));   // açan kişi başına gelen postalarla doldurulmaz
    }
}
