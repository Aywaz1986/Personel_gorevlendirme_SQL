using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Data.SqlClient;

namespace Gorevlendirme;

/// <summary>
/// Bağlantı hatası tanı metni (Dilim 46): IT'ye ya da geliştiriciye iletilebilir tek parça. Parola içermez; sunucu adı bağlantı
/// bilgisinde zaten ortak dosyada olduğundan metne yazılır.
/// </summary>
public static class BaglantiTani
{
    public static string Olustur(Exception ex, ConnInfo? c, string? kaynak, TimeSpan sure)
    {
        var sb = new StringBuilder();
        sb.AppendLine("=== Görevlendirme bağlantı tanısı ===");
        sb.AppendLine("Zaman          : " + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss"));
        sb.AppendLine("Uygulama       : " + AppInfo.Version);
        sb.AppendLine("Çalışma yeri   : " + CalismaYeri.Ozet());
        sb.AppendLine("Exe            : " + (Environment.ProcessPath ?? "?"));
        if (CalismaYeri.KaynakKlasor is not null) sb.AppendLine("Kaynak klasör  : " + CalismaYeri.KaynakKlasor);
        sb.AppendLine("Windows hesabı : " + Environment.UserDomainName + "\\" + Environment.UserName);
        sb.AppendLine("Windows        : " + Environment.OSVersion.VersionString);
        sb.AppendLine(".NET           : " + RuntimeInformation.FrameworkDescription);
        sb.AppendLine("SqlClient      : " + typeof(SqlConnection).Assembly.GetName().Version);
        if (c is not null)
        {
            sb.AppendLine("Sunucu         : " + c.Server + "  (kaynak: " + (kaynak ?? "?") + ")");
            sb.AppendLine("Veritabanı     : " + c.Database);
            sb.AppendLine("Şifreleme      : " + (c.Encrypt ? "zorunlu" : "isteğe bağlı") + ", sertifikaya güven: " + (c.Trust ? "evet" : "hayır"));
            sb.AppendLine("Zaman aşımı    : " + ConnInfo.ZamanAsimiAyarla(c.ZamanAsimi) + " sn");
        }
        sb.AppendLine("Geçen süre     : " + sure.TotalSeconds.ToString("0.0") + " sn");
        sb.AppendLine("--- Hata zinciri ---");
        var e = ex; var n = 0;
        while (e is not null && n++ < 8)
        {
            sb.AppendLine(e.GetType().FullName + " (HRESULT 0x" + e.HResult.ToString("X8") + ")");
            sb.AppendLine("  " + e.Message.Replace("\r", "").Replace("\n", " "));
            if (e is SqlException se)
            {
                sb.AppendLine("  SQL hata no: " + se.Number + ", durum: " + se.State + ", sınıf: " + se.Class + ", bağlantı kimliği: " + se.ClientConnectionId);
            }
            e = e.InnerException;
        }
        var ipucu = Ipucu(ex, c);
        if (ipucu is not null) { sb.AppendLine("--- Ön yorum ---"); sb.AppendLine(ipucu); }
        return sb.ToString();
    }

    /// <summary>Bilinen hata kalıplarına göre ilk bakılacak şey; tahmindir, kesin teşhis değildir.</summary>
    public static string? Ipucu(Exception ex, ConnInfo? c)
    {
        var m = string.Join(" | ", Zincir(ex).Select(x => x.Message));
        var agdan = YerelCalistirici.AgYolu(Environment.ProcessPath ?? "") && !CalismaYeri.Yerel;
        if (m.Contains("pre-login handshake", StringComparison.OrdinalIgnoreCase) || m.Contains("SSL Provider", StringComparison.OrdinalIgnoreCase))
            return "Sunucuyla TCP bağlantısı kuruldu, şifreli (TLS) el sıkışma tamamlanamadı. Bu bir yetki hatası değildir."
                 + (agdan ? "\nUygulama ağ klasöründen çalışıyor; yerel kopyadan çalıştırmak bu tür zaman aşımını gideriyordu (Dilim 46). Ayar kapalı olabilir: \"yerelCalistir\"." : "")
                 + "\nZaman aşımını artırmak için ortak bağlantı dosyasına \"zamanAsimi\": 60 ekleyin. SSMS bağlanıyorsa sorun programa/konuma özgüdür.";
        if (m.Contains("Login failed", StringComparison.OrdinalIgnoreCase) || m.Contains("Cannot open database", StringComparison.OrdinalIgnoreCase))
            return "Sunucuya ulaşıldı; giriş/veritabanı izni sorunu. Windows hesabının bağlanma izni için yöneticiye başvurun.";
        if (m.Contains("network-related", StringComparison.OrdinalIgnoreCase) || m.Contains("was not found", StringComparison.OrdinalIgnoreCase))
            return "Sunucuya ulaşılamıyor (ad çözümleme, port ya da güvenlik duvarı). Sunucu adı ve port ortak bağlantı dosyasında doğru mu?";
        return null;
    }

    private static IEnumerable<Exception> Zincir(Exception? e) { var n = 0; while (e is not null && n++ < 8) { yield return e; e = e.InnerException; } }
}
