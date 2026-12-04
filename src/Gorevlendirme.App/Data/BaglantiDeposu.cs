using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Gorevlendirme;

/// <summary>Kullanıcıya özel bağlantı kaydı (Windows DPAPI ile şifreli).</summary>
public static class ConnectionStore
{
    private static string FilePath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Gorevlendirme", "conn.dat");

    public static void Save(ConnInfo c)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        var plain = JsonSerializer.SerializeToUtf8Bytes(c);
        File.WriteAllBytes(FilePath, ProtectedData.Protect(plain, null, DataProtectionScope.CurrentUser));
    }

    public static ConnInfo? Load()
    {
        try
        {
            if (!File.Exists(FilePath)) return null;
            var plain = ProtectedData.Unprotect(File.ReadAllBytes(FilePath), null, DataProtectionScope.CurrentUser);
            return JsonSerializer.Deserialize<ConnInfo>(plain);
        }
        catch { return null; }
    }

    public static void Clear()
    {
        try { if (File.Exists(FilePath)) File.Delete(FilePath); } catch { /* silinemezse sorun değil */ }
    }
}

/// <summary>
/// Ortak varsayılan bağlantı: exe klasöründeki <c>Gorevlendirme.baglanti.json</c>; yoksa aynı klasördeki Özlük'ün
/// <c>Ozluk.baglanti.json</c> dosyası (aynı sunucu/veritabanı) okunur. Parola/kullanıcı adı TUTULMAZ.
/// Normal kullanıcı bağlantı penceresi görmez; dosyayı yalnızca Yönetici komutla yazar/siler.
/// </summary>
public static class SharedConnection
{
    public const string FileName = "Gorevlendirme.baglanti.json";
    public const string OzlukFileName = "Ozluk.baglanti.json";

    private static string Klasor => CalismaYeri.Klasor;
    public static string DefaultPath => Path.Combine(Klasor, FileName);
    public static string OzlukPath => Path.Combine(Klasor, OzlukFileName);

    private record Dosya(string Server, string Database, bool Encrypt = true, bool Trust = false, int ZamanAsimi = 0);
    private static readonly JsonSerializerOptions Secenek = new() { PropertyNameCaseInsensitive = true, WriteIndented = true };

    /// <summary>Sunucu ve veritabanı adı doğrulaması; hata iletisini döndürür, geçerliyse null.</summary>
    public static string? Dogrula(string? server, string? db)
    {
        server = server?.Trim() ?? ""; db = db?.Trim() ?? "";
        if (server.Length == 0 || db.Length == 0 || server.Length > 200 || db.Length > 128
            || server.Any(char.IsControl) || db.Any(char.IsControl))
            return "Sunucu ve veritabanı adı geçerli olmalı.";
        return null;
    }

    public static ConnInfo? Read(string path)
    {
        try
        {
            if (!File.Exists(path)) return null;
            var d = JsonSerializer.Deserialize<Dosya>(File.ReadAllText(path), Secenek);
            if (d is null || Dogrula(d.Server, d.Database) is not null) return null;
            return new ConnInfo(d.Server.Trim(), d.Database.Trim(), true, "", "", d.Encrypt, d.Trust, ConnInfo.ZamanAsimiAyarla(d.ZamanAsimi));
        }
        catch { return null; }
    }

    /// <summary>Kaynağıyla birlikte okur: "ortak" (kendi dosyası), "ozluk" (Özlük'ün dosyası) ya da null.</summary>
    public static (ConnInfo? Bilgi, string? Kaynak) LoadKaynakli(string? kendi = null, string? ozluk = null)
    {
        var c = Read(kendi ?? DefaultPath);
        if (c is not null) return (c, "ortak");
        c = Read(ozluk ?? OzlukPath);
        return c is not null ? (c, "ozluk") : (null, null);
    }

    public static ConnInfo? Load() => LoadKaynakli().Bilgi;

    /// <summary>Tek ortak dosya (Dilim 42): bağlantı anahtarları (server, database, encrypt, trust) ve yüzen pencerenin kurum konumu (<c>pencere</c>) aynı JSON'dadır.</summary>
    internal static JsonObject DosyaOku(string path)
    {
        try { if (File.Exists(path) && JsonNode.Parse(File.ReadAllText(path)) is JsonObject o) return o; } catch { /* bozuk dosya: boş sayılır */ }
        return new JsonObject();
    }

    /// <summary>Nesne boşsa dosyayı siler, değilse önce .tmp sonra taşıma ile yazar.</summary>
    internal static void DosyaYaz(string path, JsonObject o)
    {
        if (o.Count == 0) { if (File.Exists(path)) File.Delete(path); return; }
        var tmp = path + ".tmp";
        File.WriteAllText(tmp, o.ToJsonString(Secenek));
        File.Move(tmp, path, overwrite: true);
    }

    /// <summary>Varsayılan bağlantıyı yazar; dosyadaki <c>pencere</c> konumu korunur. Klasör yazılamazsa istisna atar.</summary>
    public static void Write(string path, string server, string db, bool encrypt, bool trust)
    {
        var hata = Dogrula(server, db);
        if (hata is not null) throw new ArgumentException(hata);
        var o = DosyaOku(path);
        PencereKonumu.EskiDosyayiTasi(path, o);
        o["server"] = server.Trim(); o["database"] = db.Trim(); o["encrypt"] = encrypt; o["trust"] = trust;
        DosyaYaz(path, o);
    }

    /// <summary>Bağlantı anahtarlarını siler (pencere konumu kalır); dosyada bağlantı yoksa false.</summary>
    public static bool Delete(string path)
    {
        var o = DosyaOku(path);
        if (!o.ContainsKey("server") && !o.ContainsKey("database")) return false;
        foreach (var k in new[] { "server", "database", "encrypt", "trust" }) o.Remove(k);
        DosyaYaz(path, o);
        return true;
    }
}

/// <summary>Yüzen bağlantı penceresinin tüm kullanıcılar için varsayılan konumu/boyutu. Dilim 42'den beri ayrı dosya yok:
/// <c>Gorevlendirme.baglanti.json</c> içindeki <c>pencere</c> anahtarıdır. Eski <c>Gorevlendirme.pencere.json</c> varsa okunur ve ilk yazmada taşınır.</summary>
public static class PencereKonumu
{
    public const string EskiFileName = "Gorevlendirme.pencere.json";
    public record Konum(int X, int Y, int W, int H);
    public static string DefaultPath => SharedConnection.DefaultPath;
    private static string EskiYol(string path) => Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path)) ?? ".", EskiFileName);
    private static readonly JsonSerializerOptions Secenek = new() { PropertyNameCaseInsensitive = true };

    private static Konum? Coz(JsonNode? n)
    {
        try { var k = n?.Deserialize<Konum>(Secenek); return k is not null && Gecerli(k) ? k : null; }
        catch { return null; }
    }

    private static Konum? EskiOku(string path)
    {
        try { var e = EskiYol(path); return File.Exists(e) ? Coz(JsonNode.Parse(File.ReadAllText(e))) : null; }
        catch { return null; }
    }

    public static Konum? Read(string? path = null)
    {
        path ??= DefaultPath;
        return Coz(SharedConnection.DosyaOku(path)["pencere"]) ?? EskiOku(path);
    }

    public static bool Gecerli(Konum k) =>
        k.X is >= -100 and <= 20000 && k.Y is >= -100 and <= 20000 && k.W is >= 0 and <= 5000 && k.H is >= 0 and <= 5000;

    /// <summary>Eski ayrı konum dosyası varsa içeriğini (yoksa) <c>pencere</c> anahtarına taşır ve dosyayı siler.</summary>
    internal static void EskiDosyayiTasi(string path, JsonObject o)
    {
        var e = EskiYol(path);
        if (!File.Exists(e)) return;
        var k = EskiOku(path);
        if (k is not null && !o.ContainsKey("pencere")) o["pencere"] = JsonSerializer.SerializeToNode(k);
        try { File.Delete(e); } catch { /* silinemezse sorun değil */ }
    }

    public static void Write(string path, Konum k)
    {
        if (!Gecerli(k)) throw new ArgumentException("Konum geçersiz.");
        var o = SharedConnection.DosyaOku(path);
        EskiDosyayiTasi(path, o);
        o["pencere"] = JsonSerializer.SerializeToNode(k);
        SharedConnection.DosyaYaz(path, o);
    }

    /// <summary>Kurum varsayılan konumunu kaldırır (eski ayrı dosya da); kaldırılacak bir şey yoksa false.</summary>
    public static bool Delete(string path)
    {
        var o = SharedConnection.DosyaOku(path);
        var silindi = o.Remove("pencere");
        var e = EskiYol(path);
        if (File.Exists(e)) { try { File.Delete(e); silindi = true; } catch { /* silinemezse sorun değil */ } }
        if (silindi) SharedConnection.DosyaYaz(path, o);
        return silindi;
    }
}

/// <summary>Kurum logosu ve filigranı: tüm kullanıcılar için ortak <c>Gorevlendirme.baglanti.json</c> içindeki <c>logo</c> anahtarı (Dilim 54).</summary>
public static class KurumLogosu
{
    public const int EnFazlaKarakter = 450_000;   // ~300 KB dosya, base64
    public record Logo(string Img, bool Ust, bool Filigran, int Opak);
    private static readonly JsonSerializerOptions Secenek = new() { PropertyNameCaseInsensitive = true };

    public static bool Gecerli(Logo l) =>
        l.Img.Length is > 0 and <= EnFazlaKarakter && l.Opak is >= 2 and <= 30 &&
        System.Text.RegularExpressions.Regex.IsMatch(l.Img, @"^data:image/(png|jpeg|svg\+xml|webp);base64,[A-Za-z0-9+/=]+$");

    public static Logo? Read(string? path = null)
    {
        try
        {
            var l = SharedConnection.DosyaOku(path ?? SharedConnection.DefaultPath)["logo"]?.Deserialize<Logo>(Secenek);
            return l is not null && Gecerli(l) ? l : null;
        }
        catch { return null; }
    }

    public static void Write(string path, Logo l)
    {
        if (!Gecerli(l)) throw new ArgumentException("Logo geçersiz.");
        var o = SharedConnection.DosyaOku(path);
        o["logo"] = JsonSerializer.SerializeToNode(l);
        SharedConnection.DosyaYaz(path, o);
    }

    public static bool Delete(string path)
    {
        var o = SharedConnection.DosyaOku(path);
        var silindi = o.Remove("logo");
        if (silindi) SharedConnection.DosyaYaz(path, o);
        return silindi;
    }
}
