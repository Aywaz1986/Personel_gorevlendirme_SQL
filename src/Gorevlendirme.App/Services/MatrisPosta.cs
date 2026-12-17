using System.Net;
using System.Text;
using System.Text.Json;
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

    public readonly record struct Tatil(DateTime Bas, DateTime Bit, string Zaman, string Ad);
    public readonly record struct Kisi(string Ad, string Bolum, string? HucrelerJson, string? IzinlerJson);

    /// <summary>Haftanın tatilleri (resmî/idari; Akademik Takvim). Okunamazsa boş döner: e-posta yine gider, tatil işareti olmaz.</summary>
    public static async Task<List<Tatil>> TatilleriAlAsync(SqlService sql, DateTime pazartesi)
    {
        var l = new List<Tatil>();
        try
        {
            foreach (var y in new[] { pazartesi.Year, pazartesi.AddDays(6).Year }.Distinct())
                foreach (var r in await sql.ProcAsync("gorev.sp_takvim_listele", ("@yil", y)))
                {
                    if (!DateTime.TryParseExact(Convert.ToString(r["baslangic"]), "yyyy-MM-dd", null, System.Globalization.DateTimeStyles.None, out var b)) continue;
                    var bit = DateTime.TryParseExact(Convert.ToString(r["bitis"]), "yyyy-MM-dd", null, System.Globalization.DateTimeStyles.None, out var e) ? e : b;
                    l.Add(new Tatil(b, bit, Convert.ToString(r["zaman_dilimi"]) ?? "TAM", Convert.ToString(r["ad"]) ?? "Tatil"));
                }
        }
        catch (Exception) { /* takvim okunamazsa tatil işareti olmaz */ }
        return l;
    }

    private static string J(JsonElement e, string ad) => e.TryGetProperty(ad, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";
    private sealed record Blok(string Tur, string Anahtar, string? Ana, string? Alt, string? Konum, string? Kod, string? Sorumlu, string? Saat, string? Metin);

    private static (string Zemin, string Serit) Renk(string tur) => tur switch
    {
        "GOREV" => ("#dbeafe", "#2563eb"), "IZIN" => ("#fef3c7", "#d97706"), "RAPOR" => ("#fee2e2", "#dc2626"),
        "MUSAIT" => ("#dcfce7", "#16a34a"), "TATIL" => ("#ede9fe", "#7c3aed"), _ => ("#f3f4f6", "#9ca3af")
    };

    /// <summary>Dilim 96: Haftalık Özet ekranına benzer görsel tablo — her kişi bir satır, 7 gün sütunu; hücrelerde renkli kartlar
    /// (görev: ana proje, yerleşke, talep no, sorumlu · izin · rapor · müsait · tatil), hafta sonu açık mor zemin.
    /// Outlook (Word işleyici) uyumlu: yalnız tablo, bgcolor ve satır içi stil kullanılır.</summary>
    public static string Gorsel(DateTime pazartesi, IEnumerable<Kisi> kisiler, IReadOnlyList<Tatil> tatiller, string? not = null)
    {
        var liste = kisiler.ToList();
        var sb = new StringBuilder();
        sb.Append("<div style=\"font-family:Segoe UI,Arial,sans-serif;font-size:12px;color:#111827\">");
        sb.Append("<p style=\"margin:0 0 6px;font-size:15px\"><b>Haftalık Özet — ").Append(E(pazartesi.ToString("dd.MM.yyyy"))).Append(" – ").Append(E(pazartesi.AddDays(6).ToString("dd.MM.yyyy"))).Append("</b></p>");
        if (!string.IsNullOrWhiteSpace(not)) sb.Append("<p style=\"margin:0 0 8px\">").Append(E(not!.Trim()).Replace("\r\n", "\n").Replace("\n", "<br>")).Append("</p>");
        if (liste.Count == 0) { sb.Append("<p><i>Bu hafta için gösterilecek personel yok.</i></p></div>"); return sb.ToString(); }
        var gunAd = new[] { "PZT", "SAL", "ÇAR", "PER", "CUM", "CMT", "PAZ" };
        sb.Append("<table border=\"0\" cellspacing=\"0\" cellpadding=\"0\" style=\"border-collapse:collapse;border:1px solid #cbd5e1\">");
        sb.Append("<tr><td width=\"150\" bgcolor=\"#1e3a5f\" style=\"padding:6px 8px;color:#ffffff;border:1px solid #cbd5e1\"><b>Personel</b></td>");
        for (var i = 0; i < 7; i++)
        {
            var hs = i >= 5; var d = pazartesi.AddDays(i); var bg = hs ? "#6d28d9" : "#1e3a5f";
            sb.Append("<td width=\"").Append(hs ? 105 : 135).Append("\" align=\"center\" bgcolor=\"").Append(bg).Append("\" style=\"padding:6px 4px;color:#ffffff;border:1px solid #cbd5e1\"><b>").Append(gunAd[i]).Append("</b><br>").Append(d.ToString("dd.MM")).Append("</td>");
        }
        sb.Append("</tr>");
        foreach (var k in liste)
        {
            var gorev = Oku(k.HucrelerJson); var izin = Oku(k.IzinlerJson);
            sb.Append("<tr><td valign=\"top\" bgcolor=\"#ffffff\" style=\"padding:6px 8px;border:1px solid #cbd5e1\"><b>").Append(E(k.Ad)).Append("</b>");
            if (!string.IsNullOrWhiteSpace(k.Bolum)) sb.Append("<br><span style=\"color:#6b7280;font-size:11px\">").Append(E(k.Bolum)).Append("</span>");
            sb.Append("</td>");
            for (var i = 0; i < 7; i++)
            {
                var d = pazartesi.AddDays(i); var iso = d.ToString("yyyy-MM-dd"); var hs = i >= 5;
                var blok = GunBloklari(iso, hs, gorev, izin, tatiller, d);
                sb.Append("<td valign=\"top\" bgcolor=\"").Append(hs ? "#faf5ff" : "#ffffff").Append("\" style=\"padding:3px;border:1px solid #cbd5e1\">");
                if (blok.Count == 0) sb.Append("<div align=\"center\" style=\"color:#9ca3af\">—</div>");
                else
                {
                    sb.Append("<table width=\"100%\" border=\"0\" cellspacing=\"0\" cellpadding=\"0\">");
                    foreach (var (onek, b) in blok)
                    {
                        var (zemin, serit) = Renk(b.Tur);
                        sb.Append("<tr><td style=\"padding-bottom:3px\"><table width=\"100%\" border=\"0\" cellspacing=\"0\" cellpadding=\"0\"><tr><td width=\"4\" bgcolor=\"").Append(serit).Append("\"></td><td bgcolor=\"").Append(zemin).Append("\" style=\"padding:3px 5px;font-size:11px\">");
                        if (onek != "") sb.Append("<b style=\"color:#374151\">").Append(onek).Append(" ·</b> ");
                        if (b.Tur == "GOREV")
                        {
                            sb.Append("<b>").Append(E(b.Ana ?? "")).Append("</b>");
                            if (!string.IsNullOrWhiteSpace(b.Alt)) sb.Append("<br><span style=\"color:#4b5563\">").Append(E(b.Alt!)).Append("</span>");
                            if (!string.IsNullOrWhiteSpace(b.Konum)) sb.Append("<br>📍 ").Append(E(b.Konum!));
                            if (!string.IsNullOrWhiteSpace(b.Saat)) sb.Append("<br>🕒 ").Append(E(b.Saat!));
                            if (!string.IsNullOrWhiteSpace(b.Kod)) sb.Append("<br><span style=\"font-family:Consolas,monospace;color:#1d4ed8\">").Append(E(b.Kod!)).Append("</span>");
                            if (!string.IsNullOrWhiteSpace(b.Sorumlu)) sb.Append("<br>👤 ").Append(E(b.Sorumlu!));
                        }
                        else sb.Append("<b>").Append(E(b.Metin ?? "")).Append("</b>");
                        sb.Append("</td></tr></table></td></tr>");
                    }
                    sb.Append("</table>");
                }
                sb.Append("</td>");
            }
            sb.Append("</tr>");
        }
        sb.Append("</table>");
        sb.Append("<p style=\"margin:8px 0 0;font-size:11px;color:#6b7280\"><span style=\"color:#2563eb\">■</span> Görev &nbsp; <span style=\"color:#d97706\">■</span> İzin &nbsp; <span style=\"color:#dc2626\">■</span> Rapor &nbsp; <span style=\"color:#16a34a\">■</span> Müsait &nbsp; <span style=\"color:#7c3aed\">■</span> Tatil &nbsp; ÖÖ: öğleden önce · ÖS: öğleden sonra</p></div>");
        return sb.ToString();
    }

    private static List<JsonElement> Oku(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return new List<JsonElement>();
        using var doc = JsonDocument.Parse(json);
        return doc.RootElement.EnumerateArray().Select(x => x.Clone()).ToList();
    }

    /// <summary>Bir günün kartları: TAM ya da ÖÖ/ÖS ayrı; iki yarım aynıysa tek kart. Ekrandaki gunCoz mantığı: görev > izin/rapor > tatil > (hafta içi) müsait.</summary>
    private static List<(string Onek, Blok B)> GunBloklari(string iso, bool haftaSonu, List<JsonElement> gorev, List<JsonElement> izin, IReadOnlyList<Tatil> tatiller, DateTime gun)
    {
        var o = gorev.Where(c => J(c, "tarih") == iso).ToList();
        var iz = izin.Where(c => J(c, "tarih") == iso && J(c, "durum") != "IPTAL").ToList();
        Blok? Dilim(string z)
        {
            var a = o.FirstOrDefault(c => J(c, "zaman") == "TAM"); if (a.ValueKind == JsonValueKind.Undefined) a = o.FirstOrDefault(c => J(c, "zaman") == z);
            if (a.ValueKind != JsonValueKind.Undefined)
                return new Blok("GOREV", "G" + J(a, "kod") + J(a, "zaman"), J(a, "ana"), J(a, "faaliyet"), J(a, "konum"), J(a, "kod"), J(a, "sorumlu") + (J(a, "sorumluGsm") != "" ? " • " + J(a, "sorumluGsm") : ""), J(a, "saat"), null);
            JsonElement? ik = null;
            foreach (var aday in iz.Where(c => J(c, "zaman") == "TAM" && J(c, "tur") == "RAPOR").Concat(iz.Where(c => J(c, "zaman") == z && J(c, "tur") == "RAPOR"))
                                    .Concat(iz.Where(c => J(c, "zaman") == "TAM")).Concat(iz.Where(c => J(c, "zaman") == z))) { ik = aday; break; }
            if (ik is JsonElement ikE)
            {
                var rapor = J(ikE, "tur") == "RAPOR";
                return new Blok(rapor ? "RAPOR" : "IZIN", (rapor ? "R" : "I") + J(ikE, "kod"), null, null, null, null, null, null, rapor ? "Rapor" : J(ikE, "durum") == "BEKLIYOR" ? "İzin (onay bekliyor)" : "İzin");
            }
            var t = tatiller.FirstOrDefault(x => x.Bas.Date <= gun && x.Bit.Date >= gun && (x.Zaman == "TAM" || x.Zaman == z));
            if (t.Ad != null) return new Blok("TATIL", "T" + t.Ad, null, null, null, null, null, null, t.Ad);
            return haftaSonu ? null : new Blok("MUSAIT", "M", null, null, null, null, null, null, "● Müsait");
        }
        var oo = Dilim("OO"); var os = Dilim("OS");
        var l = new List<(string, Blok)>();
        if (oo != null && os != null && oo.Anahtar == os.Anahtar) l.Add(("", oo));
        else { if (oo != null) l.Add(("ÖÖ", oo)); if (os != null) l.Add(("ÖS", os)); }
        return l;
    }

    /// <summary>Dilim 97: haftanın görev listesi — her talep bir satır: talep no, ana proje/faaliyet, yerleşke, günler, saat, sorumlu, görevli personel.
    /// Veri, ekrandaki (süzgeçli) haftalık tablonun hücrelerinden toplanır.</summary>
    public static (string Html, int Gorev) GorevListesi(DateTime pazartesi, IEnumerable<Kisi> kisiler, string? not = null, bool baslik = false)
    {
        var gunKisa = new[] { "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz" };
        var gruplar = new Dictionary<string, (JsonElement Ilk, SortedDictionary<DateTime, string> Gunler, SortedDictionary<string, SortedSet<string>> Kisiler)>();
        foreach (var k in kisiler)
            foreach (var c in Oku(k.HucrelerJson))
            {
                var kod = J(c, "kod"); if (kod == "") continue;
                if (!DateTime.TryParseExact(J(c, "tarih"), "yyyy-MM-dd", null, System.Globalization.DateTimeStyles.None, out var t)) continue;
                var gun = (int)((t.Date - pazartesi.Date).TotalDays); if (gun < 0 || gun > 6) continue;
                if (!gruplar.TryGetValue(kod, out var g)) { g = (c, new SortedDictionary<DateTime, string>(), new SortedDictionary<string, SortedSet<string>>()); gruplar[kod] = g; }
                var z = J(c, "zaman"); var onek = z == "OO" ? " (ÖÖ)" : z == "OS" ? " (ÖS)" : "";
                var etiket = gunKisa[gun] + " " + t.ToString("dd.MM") + onek;
                var anah = t.Date.AddMinutes(z == "OS" ? 1 : 0); if (!g.Gunler.ContainsKey(anah)) g.Gunler[anah] = etiket;
                if (!g.Kisiler.TryGetValue(k.Ad, out var gl)) { gl = new SortedSet<string>(); g.Kisiler[k.Ad] = gl; }
                gl.Add(gunKisa[gun] + onek);
            }
        var sb = new StringBuilder();
        sb.Append("<div style=\"font-family:Segoe UI,Arial,sans-serif;font-size:12px;color:#111827\">");
        if (baslik)
        {
            sb.Append("<p style=\"margin:0 0 6px;font-size:15px\"><b>Haftalık Görev Listesi — ").Append(E(pazartesi.ToString("dd.MM.yyyy"))).Append(" – ").Append(E(pazartesi.AddDays(6).ToString("dd.MM.yyyy"))).Append("</b></p>");
            if (!string.IsNullOrWhiteSpace(not)) sb.Append("<p style=\"margin:0 0 8px\">").Append(E(not!.Trim()).Replace("\r\n", "\n").Replace("\n", "<br>")).Append("</p>");
        }
        else sb.Append("<p style=\"margin:14px 0 6px;font-size:14px\"><b>Haftanın Görev Listesi (").Append(gruplar.Count).Append(" görev)</b></p>");
        if (gruplar.Count == 0) { sb.Append("<p><i>Bu hafta için görev yok.</i></p></div>"); return (sb.ToString(), 0); }
        sb.Append("<table border=\"0\" cellspacing=\"0\" cellpadding=\"0\" style=\"border-collapse:collapse;border:1px solid #cbd5e1\"><tr>");
        foreach (var (ad, w) in new[] { ("Talep No", 80), ("Ana proje / Faaliyet", 190), ("Yerleşke", 120), ("Günler", 150), ("Saat", 80), ("Sorumlu", 140), ("Görevli personel", 240) })
            sb.Append("<td width=\"").Append(w).Append("\" bgcolor=\"#1e3a5f\" style=\"padding:6px 8px;color:#ffffff;border:1px solid #cbd5e1\"><b>").Append(ad).Append("</b></td>");
        sb.Append("</tr>");
        var n = 0;
        foreach (var (kod, g) in gruplar.OrderBy(x => x.Value.Gunler.Keys.First()).ThenBy(x => x.Key, StringComparer.Ordinal))
        {
            var bg = (n++ % 2 == 0) ? "#ffffff" : "#f8fafc"; var c = g.Ilk;
            var sorumlu = J(c, "sorumlu") + (J(c, "sorumluGsm") != "" ? " • " + J(c, "sorumluGsm") : "");
            string Td(string ic) => "<td valign=\"top\" bgcolor=\"" + bg + "\" style=\"padding:5px 8px;border:1px solid #cbd5e1\">" + ic + "</td>";
            sb.Append("<tr>").Append(Td("<span style=\"font-family:Consolas,monospace;color:#1d4ed8\"><b>" + E(kod) + "</b></span>"));
            sb.Append(Td("<b>" + E(J(c, "ana")) + "</b>" + (J(c, "faaliyet") != "" ? "<br><span style=\"color:#4b5563\">" + E(J(c, "faaliyet")) + "</span>" : "")));
            sb.Append(Td(E(J(c, "konum")))).Append(Td(string.Join("<br>", g.Gunler.Values.Select(E)))).Append(Td(E(J(c, "saat")))).Append(Td(E(sorumlu)));
            sb.Append(Td(string.Join("<br>", g.Kisiler.Select(x => "<b>" + E(x.Key) + "</b> <span style=\"color:#6b7280\">" + E(string.Join(", ", x.Value)) + "</span>"))));
            sb.Append("</tr>");
        }
        sb.Append("</table></div>");
        return (sb.ToString(), gruplar.Count);
    }
}
