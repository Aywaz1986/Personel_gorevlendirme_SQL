using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 99: kadro tahmini, yük dengesi ve talep listesi Excel tabloları (SQL'siz).</summary>
public class PlanlamaTabloTests
{
    private static Dictionary<string, object?> Tahmin(string tarih, bool tatil, decimal gerekli, decimal atanan, decimal eksik, decimal musait, string durum, string? json) => new()
    {
        ["tarih"] = tarih, ["tatil"] = tatil, ["gerekli"] = gerekli, ["atanan"] = atanan, ["eksik"] = eksik, ["musait"] = musait, ["durum"] = durum, ["talepler_json"] = json,
    };

    [Fact]
    public void Eksik_gorev_metni_kod_sorumlu_ve_eksik_sayisini_birlestirir()
    {
        var json = "[{\"talepId\":1,\"kod\":\"TLP-0001\",\"gorev\":\"Kurulum\",\"sorumlu\":\"Ayşe Kaya\",\"eksik\":2},{\"talepId\":4,\"kod\":\"TLP-0004\",\"gorev\":\"Ölçüm\",\"sorumlu\":\"Ali Can\",\"eksik\":1}]";
        Assert.Equal("TLP-0001 Ayşe Kaya (2); TLP-0004 Ali Can (1)", PlanlamaService.EksikGorevMetni(json));
        Assert.Equal("", PlanlamaService.EksikGorevMetni(null));
        Assert.Equal("", PlanlamaService.EksikGorevMetni(""));
    }

    [Fact]
    public void Tahmin_tablosu_baslik_gun_adi_tatil_ve_durum_metnini_yazar()
    {
        var t = PlanlamaService.TahminTablo(new[]
        {
            Tahmin("2026-12-21", false, 4m, 2m, 2m, 5m, "ACIK", "[{\"talepId\":1,\"kod\":\"TLP-0001\",\"gorev\":\"x\",\"sorumlu\":\"A B\",\"eksik\":2}]"),
            Tahmin("2026-12-26", true, 1m, 0m, 1m, 0m, "RISK", null),
            Tahmin("2026-12-22", false, 0m, 0m, 0m, 6m, "TAMAM", null),
        });
        Assert.Equal(4, t.Count);
        Assert.Equal(9, t[0].Count);
        Assert.Equal("Pazartesi", t[1][1]);
        Assert.Equal("", t[1][2]);
        Assert.Equal("2.0", t[1][5]);
        Assert.Equal("Eksik var", t[1][7]);
        Assert.Equal("TLP-0001 A B (2)", t[1][8]);
        Assert.Equal("Cumartesi", t[2][1]);
        Assert.Equal("Evet", t[2][2]);
        Assert.Equal("Risk: müsait personel yetmiyor", t[2][7]);
        Assert.Equal("Tamam", t[3][7]);
        Assert.All(t.Skip(1), s => Assert.Equal(t[0].Count, s.Count));
    }

    [Fact]
    public void Tahmin_tablosu_sayi_sutunlari_sayisal_yazilir()
    {
        var t = PlanlamaService.TahminTablo(new[] { Tahmin("2026-12-21", false, 4.5m, 2m, 2.5m, 5m, "ACIK", null) });
        foreach (var c in PlanlamaService.TahminSayiSutunlari) Assert.True(decimal.TryParse(t[1][c], System.Globalization.NumberStyles.Number, System.Globalization.CultureInfo.InvariantCulture, out _));
        Assert.Equal("4.5", t[1][3]);
    }

    private static Dictionary<string, object?> Yuk(string sicil, string ad, decimal adam, decimal? doluluk, decimal? ort, string durum) => new()
    {
        ["sicil_no"] = sicil, ["adi_soyadi"] = ad, ["bolum"] = "Saha", ["adam_gun"] = adam, ["gun"] = 3, ["gorev"] = 2, ["izin_gun"] = 1m, ["rapor_gun"] = 0,
        ["calisilabilir"] = 19m, ["doluluk"] = doluluk, ["ortalama"] = ort, ["durum"] = durum,
    };

    [Fact]
    public void Yuk_tablosu_doluluk_yuzde_ve_durum_metnini_yazar()
    {
        var t = PlanlamaService.YukTablo(new[] { Yuk("1001", "Ahmet Sümbül", 10m, 0.52m, 0.40m, "YUKSEK"), Yuk("1002", "Zeynep Er", 0m, 0m, 0.40m, "BOSTA"), Yuk("1003", "Can Aydın", 0m, null, null, "DENGELI") });
        Assert.Equal(4, t.Count);
        Assert.Equal(12, t[0].Count);
        Assert.Equal("10.0", t[1][3]);
        Assert.Equal("52", t[1][9]);
        Assert.Equal("40", t[1][10]);
        Assert.Equal("Yüksek yük", t[1][11]);
        Assert.Equal("Boşta (görev yok)", t[2][11]);
        Assert.Equal("", t[3][9]);   // çalışılabilir gün yoksa doluluk boş
        Assert.Equal("Dengeli", t[3][11]);
    }

    [Fact]
    public void Talep_tablosu_saati_dakikaya_kisaltir_ve_tarihi_duz_yazar()
    {
        var r = new Dictionary<string, object?>
        {
            ["kod"] = "TLP-0007", ["durum"] = "KISMEN_ATANDI", ["sorumlu_adi"] = "Ayşe Kaya", ["ilk_tarih"] = new DateTime(2026, 12, 21), ["son_tarih"] = "2026-12-23",
            ["ana"] = "A", ["alt"] = "B", ["faaliyet"] = "C", ["konum"] = "D", ["gorev_metni"] = "Kurulum", ["nitelik"] = null,
            ["saat_baslangic"] = new TimeSpan(8, 30, 0), ["saat_bitis"] = new TimeSpan(17, 0, 0), ["gun_sayisi"] = 3, ["kisi_gun"] = 6, ["atanan"] = 2, ["ret_nedeni"] = DBNull.Value,
        };
        var t = PlanlamaService.TalepTablo(new[] { r });
        Assert.Equal(2, t.Count);
        Assert.Equal(16, t[0].Count);
        Assert.Equal(t[0].Count, t[1].Count);
        Assert.Equal("2026-12-21", t[1][3]);
        Assert.Equal("2026-12-23", t[1][4]);
        Assert.Equal("08:30-17:00", t[1][11]);
        Assert.Equal("", t[1][10]);
        Assert.Equal("", t[1][15]);
    }

    [Fact]
    public void Tablolar_xlsx_olarak_yazilabilir()
    {
        var t = PlanlamaService.YukTablo(new[] { Yuk("1001", "Ahmet Sümbül", 10m, 0.52m, 0.40m, "YUKSEK") });
        var bayt = MatrisExcel.Xlsx(t, "Yük dengesi", 0, PlanlamaService.YukSayiSutunlari);
        Assert.True(bayt.Length > 200);
        Assert.Equal((byte)'P', bayt[0]);   // zip imzası (PK)
    }
}
