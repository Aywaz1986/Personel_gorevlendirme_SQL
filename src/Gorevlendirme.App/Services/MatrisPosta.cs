using System.Net;
using System.Text;
using System.Text.RegularExpressions;

namespace Gorevlendirme;

/// <summary>Haftalık Özet tablosunu e-posta için HTML'e çevirir (Dilim 81). Giriş: <see cref="MatrisExcel.Tablo(System.DateTime, System.Collections.Generic.IEnumerable{ValueTuple{string,string,string,string?,string?}})"/> çıktısı.
/// Outlook (Word işleyici) için satır içi stil ve border özniteliği kullanılır; hücre renkleri ekrandaki lejanta uyar: görev mavi, izin turuncu, rapor kırmızı, boş gri.</summary>
public static partial class MatrisPosta
{
    public const int EnFazlaAdres = 30;

    [GeneratedRegex(@"^[^\s@;,<>""]+@[^\s@;,<>""]+\.[^\s@;,<>""]+$")]
    private static partial Regex AdresDeseni();

    /// <summary>"a@x.com; b@y.com" → temiz liste. Geçersiz adres ya da sınır aşımında <see cref="GorevException"/> (dogrulama).</summary>
    public static List<string> Adresler(string? ham, bool zorunlu)
    {
        var l = (ham ?? "").Split(new[] { ';', ',', '\n', ' ' }, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
        if (zorunlu && l.Count == 0) throw new GorevException("dogrulama", "En az bir alıcı adresi yazın.");
        if (l.Count > EnFazlaAdres) throw new GorevException("dogrulama", "En fazla " + EnFazlaAdres + " adres yazılabilir.");
        var kotu = l.FirstOrDefault(x => !AdresDeseni().IsMatch(x));
        if (kotu != null) throw new GorevException("dogrulama", "Geçersiz e-posta adresi: " + kotu);
        return l;
    }

    private static string E(string s) => WebUtility.HtmlEncode(s ?? "");

    private static string HucreRengi(string metin)
    {
        if (string.IsNullOrWhiteSpace(metin)) return "#f3f4f6";
        if (metin.Contains("Rapor (", StringComparison.Ordinal)) return "#fee2e2";
        if (metin.Contains("İzin", StringComparison.Ordinal)) return "#fef3c7";
        return "#dbeafe";
    }

    /// <summary>İlk satır başlık. Hücredeki satır sonları &lt;br&gt; olur. <paramref name="not"/> varsa tablonun üstüne eklenir.</summary>
    public static string Html(DateTime pazartesi, List<List<string>> tablo, string? not = null)
    {
        var sb = new StringBuilder();
        sb.Append("<div style=\"font-family:Segoe UI,Arial,sans-serif;font-size:13px;color:#111827\">");
        sb.Append("<p style=\"margin:0 0 6px\"><b>Haftalık Özet — ").Append(E(pazartesi.ToString("dd.MM.yyyy"))).Append(" – ").Append(E(pazartesi.AddDays(6).ToString("dd.MM.yyyy"))).Append("</b></p>");
        if (!string.IsNullOrWhiteSpace(not)) sb.Append("<p style=\"margin:0 0 8px\">").Append(E(not!.Trim()).Replace("\r\n", "\n").Replace("\n", "<br>")).Append("</p>");
        if (tablo.Count <= 1) { sb.Append("<p><i>Bu hafta için gösterilecek personel yok.</i></p></div>"); return sb.ToString(); }
        sb.Append("<table border=\"1\" cellspacing=\"0\" cellpadding=\"5\" style=\"border-collapse:collapse;border:1px solid #9ca3af;font-size:12px\">");
        sb.Append("<tr style=\"background:#1e3a5f;color:#ffffff\">");
        foreach (var b in tablo[0]) sb.Append("<th align=\"left\" style=\"border:1px solid #9ca3af;color:#ffffff\" bgcolor=\"#1e3a5f\">").Append(E(b)).Append("</th>");
        sb.Append("</tr>");
        for (var i = 1; i < tablo.Count; i++)
        {
            sb.Append("<tr>");
            for (var j = 0; j < tablo[i].Count; j++)
            {
                var m = tablo[i][j] ?? "";
                var renk = j >= 3 ? HucreRengi(m) : "#ffffff";
                sb.Append("<td valign=\"top\" style=\"border:1px solid #9ca3af;background:").Append(renk).Append("\" bgcolor=\"").Append(renk).Append("\">")
                  .Append(E(m).Replace("\r\n", "\n").Replace("\n", "<br>")).Append("</td>");
            }
            sb.Append("</tr>");
        }
        sb.Append("</table>");
        sb.Append("<p style=\"margin:8px 0 0;font-size:11px;color:#6b7280\">Mavi: görev · Turuncu: izin · Kırmızı: rapor · Gri: boş</p></div>");
        return sb.ToString();
    }
}
