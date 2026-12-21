using System.Globalization;
using System.Text.Json;

namespace Gorevlendirme;

/// <summary>Kadro tahmini ve yük dengesi (Dilim 99, 074_kadro_tahmin_yuk.sql; yalnız Yönetici) ile talep listesi Excel tablosu. Tablo üreticileri SQL'siz birim testlidir.</summary>
public static class PlanlamaService
{
    private static readonly string[] GunAd = { "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi" };

    private static string T(object? o) => o is null or DBNull ? "" : Convert.ToString(o, CultureInfo.InvariantCulture) ?? "";
    private static decimal D(object? o) => o is null or DBNull ? 0m : Convert.ToDecimal(o, CultureInfo.InvariantCulture);
    private static string Sayi(object? o) => D(o).ToString("0.0", CultureInfo.InvariantCulture);
    private static string Yuzde(object? o) => o is null or DBNull ? "" : (D(o) * 100m).ToString("0", CultureInfo.InvariantCulture);
    private static object JsonOku(string? json) => string.IsNullOrWhiteSpace(json) ? Array.Empty<object>() : JsonSerializer.Deserialize<JsonElement>(json);

    /// <summary>Tarih sütunu DateTime ya da metin gelebilir; her ikisi de yyyy-MM-dd olur.</summary>
    private static string Tarih(object? o) => o is DateTime d ? d.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) : T(o);

    public static string DurumMetni(string durum) => durum switch
    {
        "TAMAM" => "Tamam",
        "ACIK" => "Eksik var",
        "RISK" => "Risk: müsait personel yetmiyor",
        _ => durum,
    };

    public static string YukDurumMetni(string durum) => durum switch
    {
        "BOSTA" => "Boşta (görev yok)",
        "YUKSEK" => "Yüksek yük",
        "DUSUK" => "Düşük yük",
        "DENGELI" => "Dengeli",
        _ => durum,
    };

    // ---- Kadro tahmini ----
    public static async Task<List<Dictionary<string, object?>>> TahminHamAsync(SqlService sql, int gun) =>
        await sql.ProcAsync("gorev.sp_kadro_tahmin", ("@gun", gun));

    public static async Task<object> TahminAsync(SqlService sql, int gun) =>
        (await TahminHamAsync(sql, gun)).Select(r => new
        {
            tarih = T(r["tarih"]), tatil = r["tatil"] is bool b ? b : Convert.ToInt32(r["tatil"], CultureInfo.InvariantCulture) != 0,
            gerekli = D(r["gerekli"]), atanan = D(r["atanan"]), eksik = D(r["eksik"]), musait = D(r["musait"]), durum = T(r["durum"]),
            talepler = JsonOku(r["talepler_json"] as string),
        }).ToList();

    /// <summary>"TLP-0001 Sorumlu (2); TLP-0004 Sorumlu (1)" biçiminde eksik görev özeti.</summary>
    public static string EksikGorevMetni(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return "";
        using var doc = JsonDocument.Parse(json);
        if (doc.RootElement.ValueKind != JsonValueKind.Array) return "";
        var parcalar = new List<string>();
        foreach (var e in doc.RootElement.EnumerateArray())
        {
            string S(string k) => e.TryGetProperty(k, out var v) ? (v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : v.ToString()) : "";
            parcalar.Add(S("kod") + " " + S("sorumlu") + " (" + S("eksik") + ")");
        }
        return string.Join("; ", parcalar);
    }

    public static List<List<string>> TahminTablo(IEnumerable<Dictionary<string, object?>> satirlar)
    {
        var t = new List<List<string>> { new() { "Tarih", "Gün", "Tatil", "Gerekli (kişi-gün)", "Atanmış (kişi-gün)", "Eksik (kişi-gün)", "Müsait saha (kişi-gün)", "Durum", "Eksik görevler" } };
        foreach (var r in satirlar)
        {
            var tarih = T(r["tarih"]);
            var gun = DateTime.TryParseExact(tarih, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? GunAd[(int)d.DayOfWeek] : "";
            var tatil = r["tatil"] is bool b ? b : Convert.ToInt32(r["tatil"], CultureInfo.InvariantCulture) != 0;
            t.Add(new List<string> { tarih, gun, tatil ? "Evet" : "", Sayi(r["gerekli"]), Sayi(r["atanan"]), Sayi(r["eksik"]), Sayi(r["musait"]), DurumMetni(T(r["durum"])), EksikGorevMetni(r["talepler_json"] as string) });
        }
        return t;
    }

    public static readonly ISet<int> TahminSayiSutunlari = new HashSet<int> { 3, 4, 5, 6 };

    // ---- Yük dengesi ----
    public static async Task<List<Dictionary<string, object?>>> YukHamAsync(SqlService sql, string bas, string bit, string? bolum) =>
        await sql.ProcAsync("gorev.sp_yuk_dengesi", ("@bas", bas), ("@bit", bit), ("@bolum", string.IsNullOrWhiteSpace(bolum) ? null : bolum));

    public static async Task<object> YukAsync(SqlService sql, string bas, string bit, string? bolum) =>
        (await YukHamAsync(sql, bas, bit, bolum)).Select(r => new
        {
            sicil = T(r["sicil_no"]), ad = T(r["adi_soyadi"]), bolum = T(r["bolum"]), adamGun = D(r["adam_gun"]), gun = r["gun"], gorev = r["gorev"],
            izinGun = D(r["izin_gun"]), raporGun = r["rapor_gun"], calisilabilir = D(r["calisilabilir"]),
            doluluk = r["doluluk"] is null or DBNull ? (decimal?)null : D(r["doluluk"]), ortalama = r["ortalama"] is null or DBNull ? (decimal?)null : D(r["ortalama"]), durum = T(r["durum"]),
        }).ToList();

    public static List<List<string>> YukTablo(IEnumerable<Dictionary<string, object?>> satirlar)
    {
        var t = new List<List<string>> { new() { "Sicil", "Ad soyad", "Bölüm", "Adam-gün", "Görev günü", "Görev sayısı", "İzin (gün)", "Rapor (iş günü)", "Çalışılabilir gün", "Doluluk (%)", "Ortalama (%)", "Durum" } };
        foreach (var r in satirlar)
            t.Add(new List<string> { T(r["sicil_no"]), T(r["adi_soyadi"]), T(r["bolum"]), Sayi(r["adam_gun"]), T(r["gun"]), T(r["gorev"]), Sayi(r["izin_gun"]), T(r["rapor_gun"]), Sayi(r["calisilabilir"]), Yuzde(r["doluluk"]), Yuzde(r["ortalama"]), YukDurumMetni(T(r["durum"])) });
        return t;
    }

    public static readonly ISet<int> YukSayiSutunlari = new HashSet<int> { 3, 4, 5, 6, 7, 8, 9, 10 };

    // ---- Talep listesi (Excel) ----
    public static async Task<List<Dictionary<string, object?>>> TalepHamAsync(SqlService sql, string? durum) =>
        await sql.ProcAsync("gorev.sp_talep_listele", ("@durum", string.IsNullOrWhiteSpace(durum) ? null : durum));

    public static List<List<string>> TalepTablo(IEnumerable<Dictionary<string, object?>> satirlar)
    {
        var t = new List<List<string>> { new() { "Talep no", "Durum", "Sorumlu", "Başlangıç", "Bitiş", "Ana proje", "Alt proje", "Faaliyet", "Konum", "Görev", "Nitelik", "Saat", "Gün sayısı", "İstenen (kişi-gün)", "Atanan", "Ret/iptal nedeni" } };
        foreach (var r in satirlar)
        {
            var saat = T(r["saat_baslangic"]) is { Length: > 5 } a ? a[..5] : T(r["saat_baslangic"]);
            var saat2 = T(r["saat_bitis"]) is { Length: > 5 } b ? b[..5] : T(r["saat_bitis"]);
            t.Add(new List<string> { T(r["kod"]), T(r["durum"]), T(r["sorumlu_adi"]), Tarih(r["ilk_tarih"]), Tarih(r["son_tarih"]), T(r["ana"]), T(r["alt"]), T(r["faaliyet"]), T(r["konum"]), T(r["gorev_metni"]), T(r["nitelik"]), saat + "-" + saat2, T(r["gun_sayisi"]), T(r["kisi_gun"]), T(r["atanan"]), T(r["ret_nedeni"]) });
        }
        return t;
    }

    public static readonly ISet<int> TalepSayiSutunlari = new HashSet<int> { 12, 13 };
}
