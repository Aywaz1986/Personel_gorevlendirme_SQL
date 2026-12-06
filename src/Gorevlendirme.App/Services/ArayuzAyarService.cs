using System.Text.Json;
using System.Text.RegularExpressions;

namespace Gorevlendirme;

/// <summary>Arayüz ayarları (bağlantı kutusu konumu, logo/filigran) veritabanında: tüm kullanıcılar için ortak (Dilim 56).</summary>
public static class ArayuzAyarService
{
    public const int LogoEnFazlaKarakter = 450_000;   // ~300 KB dosya, base64

    public static string KonumJson(int x, int y, int w, int h)
    {
        if (x is < 0 or > 20000 || y is < 0 or > 20000 || w is < 0 or > 5000 || h is < 0 or > 5000) throw new GorevException("dogrulama", "Konum geçersiz.");
        return JsonSerializer.Serialize(new { x, y, w, h });
    }

    public static string LogoJson(string img, bool ust, bool filigran, int opak, int boyut)
    {
        if (string.IsNullOrEmpty(img) || img.Length > LogoEnFazlaKarakter || !Regex.IsMatch(img, @"^data:image/(png|jpeg|svg\+xml|webp);base64,[A-Za-z0-9+/=]+$"))
            throw new GorevException("dogrulama", "Logo geçersiz (PNG/JPG/SVG/WebP, en çok 300 KB).");
        if (opak is < 2 or > 30) throw new GorevException("dogrulama", "Filigran koyuluğu 2-30 arasında olmalı.");
        if (boyut is < 10 or > 200) throw new GorevException("dogrulama", "Filigran boyutu 10-200 arasında olmalı.");
        return JsonSerializer.Serialize(new { img, ust, filigran, opak, boyut });
    }

    public static async Task<object> OkuAsync(SqlService sql)
    {
        var d = new Dictionary<string, JsonElement?> { ["pencere"] = null, ["logo"] = null };
        foreach (var r in await sql.ProcAsync("gorev.sp_arayuz_ayar_oku"))
        {
            try { d[Convert.ToString(r["anahtar"])!] = JsonDocument.Parse(Convert.ToString(r["deger"])!).RootElement.Clone(); } catch (JsonException) { /* bozuk kayıt yok sayılır */ }
        }
        return d;
    }

    public static Task YazAsync(SqlService sql, string anahtar, string? deger) => sql.ProcAsync("gorev.sp_arayuz_ayar_yaz", ("@anahtar", anahtar), ("@deger", deger));
}
