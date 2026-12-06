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
    private static readonly Regex Baglanti = new(@"\[([^\]\r\n]+)\]\(([^)\s]*)\)", RegexOptions.Compiled);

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
            if (adres.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || adres.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
                sb.Append("<a href=\"").Append(WebUtility.HtmlEncode(adres)).Append("\">").Append(WebUtility.HtmlEncode(ad)).Append("</a>");
            else sb.Append(WebUtility.HtmlEncode(ad));
            son = m.Index + m.Length;
        }
        sb.Append(Metin((govde ?? "").Substring(son))).Append("</div>");
        return sb.ToString();
    }

    private static string Metin(string s) => WebUtility.HtmlEncode(s).Replace("\r\n", "\n").Replace("\n", "<br>");
}
