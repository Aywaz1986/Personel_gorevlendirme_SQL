using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.SqlTests;

/// <summary>Dilim 99 (074): sp_kadro_tahmin ve sp_yuk_dengesi — yalnız Yönetici; eksik/müsait/risk ve doluluk hesabı.</summary>
public class Dilim99Tests
{
    private sealed record Ortam(TestDb T, SqlService Sorumlu, SqlService Yonetici, SqlService Saha1);

    private static string Iso(DateTime d) => d.ToString("yyyy-MM-dd");
    private static decimal Dec(object? o) => Convert.ToDecimal(o, System.Globalization.CultureInfo.InvariantCulture);

    /// <summary>Yarından itibaren n. iş günü (hafta sonu atlanır).</summary>
    private static DateTime IsGunu(int n)
    {
        var d = DateTime.Today.AddDays(1); var say = 0;
        while (true)
        {
            if (d.DayOfWeek != DayOfWeek.Saturday && d.DayOfWeek != DayOfWeek.Sunday) { if (say == n) return d; say++; }
            d = d.AddDays(1);
        }
    }

    private static async Task<Ortam> KurAsync()
    {
        var t = await TestDb.OlusturAsync();
        await t.MigrateAsync();
        await t.ExecAsync("DELETE FROM gorev.takvim_tatil;");   // tohumlanan tatiller testin iş günü varsayımını bozmasın
        await t.ExecAsync(@"INSERT INTO gorev.personel (sicil_no, adi_soyadi, bolum) VALUES
            (N'1001', N'Erdem Efe', N'Proje'), (N'1002', N'Ahmet Sümbül', N'Teknik'), (N'1005', N'Yönetici Kişi', N'Merkez'), (N'1006', N'Ali Örnek', N'Teknik');");
        var (hs, sorumlu) = await t.KisiAsync();
        var (hy, yon) = await t.KisiAsync();
        var (h1, saha1) = await t.KisiAsync();
        var (h2, _) = await t.KisiAsync();
        await t.ExecAsync($@"INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, sorumlu_mu) VALUES (N'{hs}', N'1001', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, yonetici_mi) VALUES (N'{hy}', N'1005', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h1}', N'1002', 1);
            INSERT INTO gorev.kullanici_yetki_istisna (hesap, sicil_no, saha_mi) VALUES (N'{h2}', N'1006', 1);");
        return new Ortam(t, sorumlu, yon, saha1);
    }

    private static async Task<int> TalepAsync(Ortam o, string tarih, int kisi)
    {
        var a = await TalepService.KaydetAsync(o.Sorumlu, null, null, "Toroman", null, "AY Kabul", "Ankara İvedik", "07:30", "16:35", "İş", null,
            new[] { new TalepService.GunGirdisi(tarih, "TAM", kisi) }, Array.Empty<string>(), true);
        return Convert.ToInt32(a.GetType().GetProperty("id")!.GetValue(a));
    }

    [SqlFact]
    public async Task Kadro_tahmini_ve_yuk_dengesi_yalniz_yoneticiye_acilir()
    {
        var o = await KurAsync(); await using var _t = o.T;
        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.TahminAsync(o.Saha1, 14))).Code);
        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.TahminAsync(o.Sorumlu, 14))).Code);
        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.YukAsync(o.Saha1, Iso(DateTime.Today), Iso(DateTime.Today.AddDays(7)), null))).Code);
        Assert.Equal("yetki", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.YukAsync(o.Sorumlu, Iso(DateTime.Today), Iso(DateTime.Today.AddDays(7)), null))).Code);
    }

    [SqlFact]
    public async Task Kadro_tahmini_eksigi_gosterir_ve_musait_yetmezse_risk_der()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var gun = IsGunu(0);
        var talep = await TalepAsync(o, Iso(gun), 2);   // iki kişi gerekli
        await AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi("1002", Iso(gun), "TAM") }, "REDDET");   // yalnız biri atandı

        var satir = (await PlanlamaService.TahminHamAsync(o.Yonetici, 14)).Single(r => Convert.ToString(r["tarih"]) == Iso(gun));
        Assert.Equal(2.0m, Dec(satir["gerekli"]));
        Assert.Equal(1.0m, Dec(satir["atanan"]));
        Assert.Equal(1.0m, Dec(satir["eksik"]));
        Assert.Equal(1.0m, Dec(satir["musait"]));   // 1006 boşta, 1002 atamada
        Assert.Equal("ACIK", Convert.ToString(satir["durum"]));
        Assert.Contains("TLP-", Convert.ToString(satir["talepler_json"]));

        // Boştaki kişi o gün izne çıkınca müsait kalmaz: eksik doldurulamaz.
        await o.T.ExecAsync($@"DECLARE @i INT;
            INSERT INTO gorev.izin_talepleri (sicil_no, durum, tur) VALUES (N'1006', 'ONAYLANDI', N'Yıllık izin');
            SET @i = SCOPE_IDENTITY();
            INSERT INTO gorev.izin_gunleri (izin_id, tarih, zaman_dilimi, durum) VALUES (@i, '{Iso(gun)}', 'TAM', 'ONAYLI');");
        var risk = (await PlanlamaService.TahminHamAsync(o.Yonetici, 14)).Single(r => Convert.ToString(r["tarih"]) == Iso(gun));
        Assert.Equal(0.0m, Dec(risk["musait"]));
        Assert.Equal("RISK", Convert.ToString(risk["durum"]));

        // Eksiği olmayan günde durum TAMAM; bütün günler listelenir.
        var hepsi = await PlanlamaService.TahminHamAsync(o.Yonetici, 14);
        Assert.Equal(14, hepsi.Count);
        Assert.All(hepsi.Where(r => Convert.ToString(r["tarih"]) != Iso(gun)), r => Assert.Equal("TAMAM", Convert.ToString(r["durum"])));
        // Hafta sonu müsait kapasite 0 sayılır ve tatil işaretlenir.
        var hs = hepsi.First(r => DateTime.Parse(Convert.ToString(r["tarih"])!).DayOfWeek is DayOfWeek.Saturday or DayOfWeek.Sunday);
        Assert.Equal(0.0m, Dec(hs["musait"]));
        Assert.True(Convert.ToBoolean(hs["tatil"]));
    }

    [SqlFact]
    public async Task Yuk_dengesi_yalniz_saha_personelini_listeler_ve_bostakini_isaretler()
    {
        var o = await KurAsync(); await using var _t = o.T;
        var gun = IsGunu(0);
        var talep = await TalepAsync(o, Iso(gun), 1);
        await AtamaService.OnaylaAsync(o.Yonetici, talep, new[] { new AtamaService.AtamaGirdisi("1002", Iso(gun), "TAM") }, "REDDET");

        var bas = Iso(DateTime.Today); var bit = Iso(DateTime.Today.AddDays(13));
        var l = await PlanlamaService.YukHamAsync(o.Yonetici, bas, bit, null);
        Assert.Equal(new[] { "1002", "1006" }, l.Select(r => Convert.ToString(r["sicil_no"])!).OrderBy(x => x).ToArray());   // sorumlu ve yönetici saha değildir
        var a = l.Single(r => Convert.ToString(r["sicil_no"]) == "1002");
        var b = l.Single(r => Convert.ToString(r["sicil_no"]) == "1006");
        Assert.Equal(1.0m, Dec(a["adam_gun"]));
        Assert.Equal(0.0m, Dec(b["adam_gun"]));
        Assert.Equal("BOSTA", Convert.ToString(b["durum"]));
        Assert.True(Dec(a["calisilabilir"]) >= 9m);   // 14 günde en az 9-10 iş günü
        Assert.True(Dec(a["doluluk"]) > 0m);

        // Bölüm süzgeci ve tarih doğrulaması.
        Assert.Empty(await PlanlamaService.YukHamAsync(o.Yonetici, bas, bit, "Olmayan Bölüm"));
        Assert.Equal("dogrulama", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.YukAsync(o.Yonetici, bit, bas, null))).Code);
        Assert.Equal("dogrulama", (await Assert.ThrowsAsync<GorevException>(() => PlanlamaService.YukAsync(o.Yonetici, "2025-01-01", "2026-12-31", null))).Code);
    }
}
