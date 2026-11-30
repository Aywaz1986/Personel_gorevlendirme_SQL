using System.Globalization;
using System.IO.Compression;
using System.Security;
using System.Text;

namespace Gorevlendirme;

/// <summary>Akademik Takvim şablonu (.xlsx, Dilim 45). Tarih sütunu GERÇEK Excel tarihidir (sayısal değer + GG.AA.YYYY biçimi, sütun baştan biçimli);
/// yüklemede <see cref="XlsxOkuyucu"/> bu hücreleri yyyy-MM-dd'ye çevirir, metin olarak yazılan GG.AA.YYYY ve sayısal değerler de <see cref="TakvimCozumleyici"/> ile okunur.
/// Sütunlar: Tarih; Tatil_Turu; Zaman_Dilimi; Aciklama (içe aktarma başlık adlarıyla birebir). Birinci sayfa veridir, ikinci sayfa yönergedir.</summary>
public static class TakvimSablonXlsx
{
    public static readonly string[] Basliklar = { "Tarih", "Tatil_Turu", "Zaman_Dilimi", "Aciklama" };
    public static readonly string[] TurEtiketleri = { "Resmi Tatil", "İdari & Kurumsal Tatil", "Akademik Tatil" };
    public static readonly string[] DilimEtiketleri = { "Tam Gün", "Öğleden Önce (ÖÖ)", "Öğleden Sonra (ÖS)" };
    private const int EnFazlaSatir = 5000;

    /// <summary>Excel seri günü (1900 sistemi).</summary>
    public static int Seri(DateTime t) => (int)(t.Date - new DateTime(1899, 12, 30)).TotalDays;

    /// <summary>Hiç kayıt yoksa örnek satırlar (yıla göre) konur.</summary>
    public static List<(DateTime Tarih, string Tur, string Dilim, string Ad)> Ornek(int yil) => new()
    {
        (new DateTime(yil, 1, 1), TurEtiketleri[0], DilimEtiketleri[0], "Yılbaşı"),
        (new DateTime(yil, 4, 23), TurEtiketleri[0], DilimEtiketleri[0], "Ulusal Egemenlik ve Çocuk Bayramı"),
        (new DateTime(yil, 10, 28), TurEtiketleri[1], DilimEtiketleri[2], "Cumhuriyet Bayramı Arifesi"),
    };

    public static byte[] Xlsx(int yil, IEnumerable<(DateTime Tarih, string Tur, string Dilim, string Ad)> satirlar)
    {
        var liste = satirlar.Take(EnFazlaSatir).ToList();
        if (liste.Count == 0) liste = Ornek(yil);
        using var ms = new MemoryStream();
        using (var z = new ZipArchive(ms, ZipArchiveMode.Create, true))
        {
            const string X = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>";
            const string Ns = "xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"";
            Yaz(z, "[Content_Types].xml", X + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/>"
                + "<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"
                + "<Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
                + "<Override PartName=\"/xl/worksheets/sheet2.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
                + "<Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/></Types>");
            Yaz(z, "_rels/.rels", X + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>");
            Yaz(z, "xl/workbook.xml", X + "<workbook " + Ns + " xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets><sheet name=\"Akademik Takvim\" sheetId=\"1\" r:id=\"rId1\"/><sheet name=\"Nasıl doldurulur\" sheetId=\"2\" r:id=\"rId2\"/></sheets></workbook>");
            Yaz(z, "xl/_rels/workbook.xml.rels", X + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
                + "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/>"
                + "<Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet2.xml\"/>"
                + "<Relationship Id=\"rId3\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/></Relationships>");
            // Stiller: 0 düz, 1 başlık (kalın, açık mavi zemin), 2 metin, 3 tarih GG.AA.YYYY, 4 sarılmış metin
            Yaz(z, "xl/styles.xml", X + "<styleSheet " + Ns + "><numFmts count=\"1\"><numFmt numFmtId=\"164\" formatCode=\"dd.mm.yyyy\"/></numFmts>"
                + "<fonts count=\"2\"><font><sz val=\"11\"/><name val=\"Calibri\"/></font><font><b/><sz val=\"11\"/><name val=\"Calibri\"/></font></fonts>"
                + "<fills count=\"3\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill><fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFDCE6F1\"/><bgColor indexed=\"64\"/></patternFill></fill></fills>"
                + "<borders count=\"1\"><border><left/><right/><top/><bottom/><diagonal/></border></borders>"
                + "<cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs>"
                + "<cellXfs count=\"5\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/>"
                + "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"2\" borderId=\"0\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\"/>"
                + "<xf numFmtId=\"49\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyNumberFormat=\"1\"/>"
                + "<xf numFmtId=\"164\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyNumberFormat=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\"/></xf>"
                + "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyAlignment=\"1\"><alignment wrapText=\"1\" vertical=\"top\"/></xf></cellXfs>"
                + "<cellStyles count=\"1\"><cellStyle name=\"Normal\" xfId=\"0\" builtinId=\"0\"/></cellStyles></styleSheet>");

            var sb = new StringBuilder(X + "<worksheet " + Ns + "><sheetViews><sheetView workbookViewId=\"0\"><pane ySplit=\"1\" topLeftCell=\"A2\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews>"
                + "<cols><col min=\"1\" max=\"1\" width=\"14\" style=\"3\" customWidth=\"1\"/><col min=\"2\" max=\"2\" width=\"26\" customWidth=\"1\"/><col min=\"3\" max=\"3\" width=\"24\" customWidth=\"1\"/><col min=\"4\" max=\"4\" width=\"52\" customWidth=\"1\"/></cols><sheetData>");
            sb.Append("<row r=\"1\">");
            for (var c = 0; c < Basliklar.Length; c++) sb.Append("<c r=\"").Append((char)('A' + c)).Append("1\" t=\"inlineStr\" s=\"1\"><is><t>").Append(Kac(Basliklar[c])).Append("</t></is></c>");
            sb.Append("</row>");
            for (var i = 0; i < liste.Count; i++)
            {
                var r = i + 2; var x = liste[i];
                sb.Append("<row r=\"").Append(r).Append("\"><c r=\"A").Append(r).Append("\" s=\"3\"><v>").Append(Seri(x.Tarih).ToString(CultureInfo.InvariantCulture)).Append("</v></c>");
                sb.Append(Metin("B", r, x.Tur)).Append(Metin("C", r, x.Dilim)).Append(Metin("D", r, x.Ad)).Append("</row>");
            }
            var son = Math.Max(liste.Count + 1, 500);
            sb.Append("</sheetData><dataValidations count=\"2\">")
              .Append("<dataValidation type=\"list\" allowBlank=\"1\" showErrorMessage=\"1\" errorTitle=\"Tatil türü\" error=\"Listeden seçin.\" sqref=\"B2:B").Append(son).Append("\"><formula1>\"").Append(Kac(string.Join(",", TurEtiketleri))).Append("\"</formula1></dataValidation>")
              .Append("<dataValidation type=\"list\" allowBlank=\"1\" showErrorMessage=\"1\" errorTitle=\"Zaman dilimi\" error=\"Listeden seçin.\" sqref=\"C2:C").Append(son).Append("\"><formula1>\"").Append(Kac(string.Join(",", DilimEtiketleri))).Append("\"</formula1></dataValidation>")
              .Append("</dataValidations></worksheet>");
            Yaz(z, "xl/worksheets/sheet1.xml", sb.ToString());

            var yon = new[]
            {
                "Akademik Takvim şablonu — nasıl doldurulur?",
                "Her satır bir tatil GÜNÜDÜR. Birkaç günlük tatil için her gün için ayrı satır yazın.",
                "Tarih: gerçek Excel tarihi olarak GG.AA.YYYY girin (örn. 23.04." + yil.ToString(CultureInfo.InvariantCulture) + "). Sütun tarih biçimlidir; metin olarak yazılan GG.AA.YYYY ve sayısal tarih değerleri de okunur.",
                "Tatil_Turu: " + string.Join(" / ", TurEtiketleri) + " (listeden seçin).",
                "Zaman_Dilimi: " + string.Join(" / ", DilimEtiketleri) + " (listeden seçin). Boş bırakılırsa Tam Gün sayılır.",
                "Aciklama: tatilin adı. Yıllık izinden kesilecek idari günlerde açıklamanın sonuna \"(YILLIK İZİNDEN KESİLECEK)\" yazın.",
                "Dosyayı .xlsx olarak kaydedip Akademik Takvim sayfasında \"Şablon Yükle (Önizlemeli)\" ile yükleyin; önce önizleme gösterilir, onaylamadan hiçbir şey yazılmaz.",
                "Yüklemede yalnızca ilk sayfa (Akademik Takvim) okunur; bu yönerge sayfasını silebilirsiniz.",
            };
            var sb2 = new StringBuilder(X + "<worksheet " + Ns + "><cols><col min=\"1\" max=\"1\" width=\"120\" customWidth=\"1\"/></cols><sheetData>");
            for (var i = 0; i < yon.Length; i++)
                sb2.Append("<row r=\"").Append(i + 1).Append("\"><c r=\"A").Append(i + 1).Append("\" t=\"inlineStr\" s=\"").Append(i == 0 ? 1 : 4).Append("\"><is><t xml:space=\"preserve\">").Append(Kac(yon[i])).Append("</t></is></c></row>");
            sb2.Append("</sheetData></worksheet>");
            Yaz(z, "xl/worksheets/sheet2.xml", sb2.ToString());
        }
        return ms.ToArray();
    }

    private static string Metin(string sutun, int satir, string? v) =>
        string.IsNullOrEmpty(v) ? "" : "<c r=\"" + sutun + satir + "\" t=\"inlineStr\"><is><t xml:space=\"preserve\">" + Kac(v) + "</t></is></c>";

    private static string Kac(string s) => SecurityElement.Escape(new string(s.Where(ch => ch >= ' ' || ch == '\t').ToArray())) ?? "";

    private static void Yaz(ZipArchive z, string ad, string icerik)
    {
        var e = z.CreateEntry(ad); using var w = new StreamWriter(e.Open(), new UTF8Encoding(false)); w.Write(icerik);
    }
}
