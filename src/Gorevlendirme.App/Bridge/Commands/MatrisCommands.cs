using System.Text.Json;
using System.Windows.Forms;

namespace Gorevlendirme;

/// <summary>Haftalık matris komutları (Dilim 6): okuma ve Excel çıktısı. Yetkiyi sunucu denetler (kayıtlı her rol).</summary>
public static class MatrisCommands
{
    private static string? OptS(JsonElement a, string k) =>
        a.ValueKind == JsonValueKind.Object && a.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;
    private static bool OptB(JsonElement a, string k, bool varsayilan) =>
        a.ValueKind == JsonValueKind.Object && a.TryGetProperty(k, out var v) && (v.ValueKind == JsonValueKind.True || v.ValueKind == JsonValueKind.False) ? v.GetBoolean() : varsayilan;

    /// <summary>Kayıt penceresi STA iş parçacığında açılır. İptalde null.</summary>
    private static Task<string?> KayitYoluAsync(string ad)
    {
        var tcs = new TaskCompletionSource<string?>();
        var t = new Thread(() =>
        {
            try
            {
                using var d = new SaveFileDialog { Title = "Haftalık matrisi kaydet", Filter = "Excel çalışma kitabı (*.xlsx)|*.xlsx", FileName = ad, OverwritePrompt = true };
                tcs.SetResult(d.ShowDialog() == DialogResult.OK ? d.FileName : null);
            }
            catch (Exception ex) { tcs.SetException(ex); }
        });
        t.SetApartmentState(ApartmentState.STA);
        t.IsBackground = true;
        t.Start();
        return tcs.Task;
    }

    public static void Register(CommandRegistry r)
    {
        r.Register("matrisHafta", async (st, a) => await MatrisService.HaftaAsync(st.RequireSql, Args.S(a, "bas"), OptS(a, "bolum"), OptS(a, "ana"), OptS(a, "q"), OptB(a, "sadeceGorevli", true), OptS(a, "konum"), OptB(a, "sadeceMusait", false), OptB(a, "sadeceSaha", false)), kapiGerekli: true);
        r.Register("matrisSurum", async (st, a) => (object?)new { surum = await MatrisService.SurumAsync(st.RequireSql, Args.S(a, "bas")) }, kapiGerekli: true);
        r.Register("matrisBolumler", async (st, a) => await MatrisService.BolumlerAsync(st.RequireSql), kapiGerekli: true);
        r.Register("matrisExcel", async (st, a) =>
        {
            var (pzt, tablo, _) = await TabloAlAsync(st.RequireSql, a);
            var yol = await KayitYoluAsync("haftalik-matris-" + pzt.ToString("yyyy-MM-dd") + ".xlsx");
            if (yol == null) return (object?)new { iptal = true };
            await File.WriteAllBytesAsync(yol, MatrisExcel.Xlsx(tablo));
            return (object?)new { iptal = false, yol, satir = tablo.Count - 1 };
        }, kapiGerekli: true);
        // Dilim 82: yazdır / PDF — e-postadakiyle aynı HTML tablo; arayüz yazdırma görünümünde gösterir (WebView2 yazdır iletişim kutusunda "PDF olarak kaydet" vardır).
        r.Register("matrisHtml", async (st, a) =>
        {
            var (pzt, tablo, kisiler) = await TabloAlAsync(st.RequireSql, a);
            return (object?)new { html = MatrisPosta.Gorsel(pzt, kisiler, await MatrisPosta.TatilleriAlAsync(st.RequireSql, pzt), OptS(a, "not")), satir = tablo.Count - 1 };
        }, kapiGerekli: true);
        // Dilim 81/97: ekrandaki hafta + süzgeçler e-postayla (içerik: haftalık tablo ve/veya görev listesi); gönderen: işlemi yapanın Outlook hesabı.
        r.Register("matrisEposta", async (st, a) =>
        {
            var h = await EpostaHazirlaAsync(st.RequireSql, a, true);
            var sonuc = await new OutlookGonderici().GonderHtmlAsync(string.Join(";", h.Kime), h.Konu, h.Html, h.Cc.Count > 0 ? string.Join(";", h.Cc) : null);
            if (!sonuc.Basarili) throw new GorevException("dogrulama", "E-posta gönderilemedi: " + sonuc.Hata);
            return (object?)new { gonderildi = true, alici = h.Kime.Count + h.Cc.Count, satir = h.Satir, gorev = h.Gorev };
        }, kapiGerekli: true);
        // Dilim 97: gönderilecek e-postanın önizlemesi (gönderilmez).
        r.Register("matrisEpostaOnizle", async (st, a) =>
        {
            var h = await EpostaHazirlaAsync(st.RequireSql, a, false);
            return (object?)new { konu = h.Konu, kime = h.Kime, cc = h.Cc, html = h.Html, satir = h.Satir, gorev = h.Gorev };
        }, kapiGerekli: true);
        // Dilim 97: alıcı kutusunda ad yazınca Özlük kadrosundaki e-posta adresleri önerilir (yalnız Yönetici).
        r.Register("personelEpostaAra", async (st, a) => await TalepService.PersonelEpostaAraAsync(st.RequireSql, Args.S(a, "q")), kapiGerekli: true);
    }

    private static async Task<(string Konu, List<string> Kime, List<string> Cc, string Html, int Satir, int Gorev)> EpostaHazirlaAsync(SqlService sql, JsonElement a, bool adresZorunlu)
    {
        var kime = MatrisPosta.Adresler(OptS(a, "adres"), adresZorunlu);
        var cc = MatrisPosta.Adresler(OptS(a, "cc"), false);
        var icerik = (OptS(a, "icerik") ?? "tablo").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).ToHashSet();
        var tabloIste = icerik.Contains("tablo"); var gorevIste = icerik.Contains("gorev");
        if (!tabloIste && !gorevIste) throw new GorevException("dogrulama", "E-postaya en az bir içerik seçin (haftalık tablo ya da görev listesi).");
        var (pzt, tablo, kisiler) = await TabloAlAsync(sql, a);
        var konu = string.IsNullOrWhiteSpace(OptS(a, "konu")) ? (tabloIste ? "Haftalık Özet " : "Haftalık Görev Listesi ") + pzt.ToString("dd.MM.yyyy") + " – " + pzt.AddDays(6).ToString("dd.MM.yyyy") : OptS(a, "konu")!.Trim();
        if (konu.Length > 200) throw new GorevException("dogrulama", "Konu en fazla 200 karakter olabilir.");
        var not = OptS(a, "not");
        if (not != null && not.Length > 1000) throw new GorevException("dogrulama", "Not en fazla 1000 karakter olabilir.");
        var html = new System.Text.StringBuilder(); var gorevSayisi = 0;
        if (tabloIste) html.Append(MatrisPosta.Gorsel(pzt, kisiler, await MatrisPosta.TatilleriAlAsync(sql, pzt), not));
        if (gorevIste) { var (gh, n) = MatrisPosta.GorevListesi(pzt, kisiler, not, baslik: !tabloIste); html.Append(gh); gorevSayisi = n; }
        return (konu, kime, cc, html.ToString(), tablo.Count - 1, gorevSayisi);
    }

    private static async Task<(DateTime Pazartesi, List<List<string>> Tablo, List<MatrisPosta.Kisi> Kisiler)> TabloAlAsync(SqlService sql, JsonElement a)
    {
        var bas = Args.S(a, "bas");
        var satirlar = await sql.ProcAsync("gorev.sp_matris_hafta", ("@bas", bas), ("@bolum", OptS(a, "bolum")), ("@ana", OptS(a, "ana")), ("@q", OptS(a, "q")), ("@sadece_gorevli", OptB(a, "sadeceGorevli", true)), ("@konum", OptS(a, "konum")), ("@sadece_musait", OptB(a, "sadeceMusait", false)), ("@sadece_saha", OptB(a, "sadeceSaha", false)));
        var pzt = DateTime.ParseExact(bas, "yyyy-MM-dd", null).Date;
        pzt = pzt.AddDays(-(((int)pzt.DayOfWeek + 6) % 7));
        var tablo = MatrisExcel.Tablo(pzt, satirlar.Select(r => (Convert.ToString(r["sicil_no"]) ?? "", Convert.ToString(r["adi_soyadi"]) ?? "", Convert.ToString(r["bolum"]) ?? "", r["hucreler_json"] as string, r["izinler_json"] as string)));
        var kisiler = satirlar.Select(r => new MatrisPosta.Kisi(Convert.ToString(r["adi_soyadi"]) ?? "", Convert.ToString(r["bolum"]) ?? "", r["hucreler_json"] as string, r["izinler_json"] as string)).ToList();
        return (pzt, tablo, kisiler);
    }
}
