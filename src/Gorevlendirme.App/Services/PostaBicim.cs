using System.Net;
using System.Text;
using System.Text.RegularExpressions;

namespace Gorevlendirme;

/// <summary>
/// E-posta gövdesindeki <c>[işlem adı](adres)</c> bağlantılarını HTML'e çevirir: alıcı açık adresi değil işlem adını
/// (ör. "Talebi İncele ve Onayla") görür. Adres boş ya da http(s) değilse yalnızca işlem adı yazılır. Saf metin işlevleri; COM gerekmez.
/// </summary>
public static class PostaBicim
{
    private static readonly Regex Baglanti = new(@"\[([^\]\r\n]+)\]\(([^)\r\n]*)\)", RegexOptions.Compiled);

    public static bool BaglantiVarMi(string? govde) => !string.IsNullOrEmpty(govde) && Baglanti.IsMatch(govde);

    /// <summary>Bağlantısız düz metin (ekranda gösterim ve HTML dışı gönderim): yalnız işlem adı kalır.</summary>
    public static string DuzMetin(string govde) => Baglanti.Replace(govde ?? "", m => m.Groups[1].Value);

    public static string Html(string govde)
    {
        var sb = new StringBuilder("<div style=\"font-family:Calibri,'Segoe UI',Arial,sans-serif;font-size:11pt\">");
        int son = 0;
        foreach (Match m in Baglanti.Matches(govde ?? ""))
        {
            sb.Append(Metin(govde!.Substring(son, m.Index - son)));
            var ad = m.Groups[1].Value; var adres = m.Groups[2].Value;
            var href = Href(adres);
            if (href != null)
                sb.Append("<a href=\"").Append(WebUtility.HtmlEncode(href)).Append("\">").Append(WebUtility.HtmlEncode(ad)).Append("</a>");
            else sb.Append(WebUtility.HtmlEncode(ad));
            son = m.Index + m.Length;
        }
        sb.Append(Metin((govde ?? "").Substring(son))).Append("</div>");
        return sb.ToString();
    }

    /// <summary>
    /// Bağlantı adresini Outlook'ta tıklanır href'e çevirir: http(s) ve file:// olduğu gibi; ağ yolu (\\\\sunucu\\paylasim\\x.exe) ve sürücü yolu (C:\\...) file:/// biçimine
    /// (boşluklar %20). Başka şema (javascript: vb.) ve boş adres için null: yalnız işlem adı yazılır.
    /// </summary>
    public static string? Href(string? adres)
    {
        var a = Temizle(adres);
        if (a.Length == 0 || a == "-") return null;
        if (a.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || a.StartsWith("https://", StringComparison.OrdinalIgnoreCase)) return a.Replace(" ", "%20");
        if (a.StartsWith("file://", StringComparison.OrdinalIgnoreCase)) return a.Replace(" ", "%20");
        if (a.StartsWith("file:", StringComparison.OrdinalIgnoreCase))
        {   // file:\\ ve file:\ (ters eğik çizgili) yazımları: yol kısmını al, ağ/sürücü yolu olarak yeniden kur
            var yol = Regex.Replace(a.Substring(5), @"^[\\/]+", "");
            if (Regex.IsMatch(yol, @"^[A-Za-z]:[\\/]")) return "file:///" + yol.Replace(" ", "%20");
            return yol.Length == 0 ? null : "file:///\\\\" + yol.Replace("/", "\\").Replace(" ", "%20");
        }
        if (a.StartsWith(@"\\", StringComparison.Ordinal) || Regex.IsMatch(a, @"^[A-Za-z]:[\\/]")) return "file:///" + a.Replace(" ", "%20");
        if (a.StartsWith("//", StringComparison.Ordinal)) return "file:///\\\\" + a.TrimStart('/').Replace("/", "\\").Replace(" ", "%20");
        return null;
    }

    /// <summary>Kullanıcının yapıştırdığı adresi arındırır: Windows "Yol olarak kopyala" tırnakları (" ' &lt; &gt;), baştaki/sondaki boşluklar.</summary>
    public static string Temizle(string? adres)
    {
        var a = (adres ?? "").Trim();
        while (a.Length >= 2 && ((a[0] == '"' && a[^1] == '"') || (a[0] == '\'' && a[^1] == '\'') || (a[0] == '<' && a[^1] == '>'))) a = a.Substring(1, a.Length - 2).Trim();
        return a.Trim('"', '\'');
    }

    private static string Metin(string s) => WebUtility.HtmlEncode(s).Replace("\r\n", "\n").Replace("\n", "<br>");
}
