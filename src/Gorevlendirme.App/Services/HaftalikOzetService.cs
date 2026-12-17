using System.Globalization;
using System.Text.Json;

namespace Gorevlendirme;

/// <summary>Pazartesi sabahı otomatik haftalık özet e-postası (Dilim 83). Alıcı planı, içerik ve gönderim kaydı sunucudadır (yalnız Yönetici);
/// gönderim Yönetici'nin Outlook'uyla uygulama tarafında yapılır. Gönderim işlevi dışarıdan verilir (sınamada taklit edilir).</summary>
public static class HaftalikOzetService
{
    public delegate Task<PostaSonucu> Gonderici(string adres, string konu, string html, string? cc);

    public sealed record Sonuc(string Hafta, int Gonderilen, int Hatali, int Atlanan, bool Durduruldu, string? SonHata);

    private static string T(object? o) => Convert.ToString(o, CultureInfo.InvariantCulture) ?? "";

    public static async Task<object> AyarAsync(SqlService sql)
    {
        var d = (await sql.ProcAsync("gorev.sp_haftalik_ozet_ayar_oku")).ToDictionary(r => T(r["anahtar"]), r => T(r["deger"]));
        string V(string k, string v) => d.TryGetValue(k, out var x) && !string.IsNullOrEmpty(x) ? x : v;
        return new
        {
            acik = V("HAFTALIK_OZET_ACIK", "0") == "1", saat = V("HAFTALIK_OZET_SAAT", "08:00"),
            sorumlu = V("HAFTALIK_OZET_SORUMLU", "1") == "1", saha = V("HAFTALIK_OZET_SAHA", "1") == "1",
            ek = V("HAFTALIK_OZET_EK", "1") == "1", telafi = V("HAFTALIK_OZET_TELAFI", "1") == "1"
        };
    }

    public static async Task<object> AyarKaydetAsync(SqlService sql, bool acik, string saat, bool sorumlu, bool saha, bool ek, bool telafi)
    {
        await sql.ProcAsync("gorev.sp_haftalik_ozet_ayar_kaydet", ("@acik", acik), ("@saat", saat), ("@sorumlu", sorumlu), ("@saha", saha), ("@ek", ek), ("@telafi", telafi));
        return new { tamam = true };
    }

    public static async Task<object> EkListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_haftalik_ozet_ek_listele")).Select(r => new { sicil = r["sicil_no"], ad = r["ad"], eposta = r["eposta"], aktif = r["aktif"] }).ToList();

    public static async Task<object> EkKaydetAsync(SqlService sql, IEnumerable<string> sicilListesi)
    {
        await sql.ProcAsync("gorev.sp_haftalik_ozet_ek_kaydet", ("@liste", JsonSerializer.Serialize(sicilListesi.Select(x => x.Trim()).Where(x => x.Length > 0).Distinct())));
        return new { tamam = true };
    }

    public static async Task<object> GecmisAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_haftalik_ozet_gecmis", ("@adet", 200))).Select(r => new { hafta = r["hafta"], sicil = r["sicil_no"], ad = r["ad"], tur = r["tur"], durum = r["durum"], hata = r["hata"], zaman = r["zaman"] }).ToList();

    /// <summary>Önizleme: bu hafta kimlere gideceği (kayıt yazmaz, ayar/saat denetimi yok).</summary>
    /// <summary>Dilim 95: yalnız bu hafta ya da önümüzdeki hafta seçilebilir (hafta başı Pazartesi'ye çekilir). null = bu hafta.</summary>
    public static DateTime? HaftaDogrula(string? hafta)
    {
        if (string.IsNullOrWhiteSpace(hafta)) return null;
        if (!DateTime.TryParseExact(hafta, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)) throw new GorevException("dogrulama", "Hafta tarihi okunamadı.");
        var bugun = DateTime.Today; var pzt = bugun.AddDays(-(((int)bugun.DayOfWeek + 6) % 7));
        var bas = d.Date.AddDays(-(((int)d.DayOfWeek + 6) % 7));
        if (bas != pzt && bas != pzt.AddDays(7)) throw new GorevException("dogrulama", "Yalnız bu hafta ya da önümüzdeki hafta için gönderilebilir.");
        return bas;
    }

    public static async Task<object> OnizleAsync(SqlService sql, DateTime? hafta = null, bool tekrar = false) =>
        (await sql.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta?.Date), ("@zorla", true), ("@yaz", false), ("@tekrar", tekrar))).Select(r => new { sicil = r["sicil_no"], ad = r["ad"], eposta = r["eposta"], tur = r["tur"] }).ToList();

    private static string Not(string tur) => tur switch
    {
        "EK" => "Haftalık görevlendirme özeti (tüm personel).",
        "SORUMLU" => "Sorumlu olduğunuz görevlerde bu hafta çalışacak personel ve kendi görevleriniz.",
        _ => "Bu hafta görevlendirildiğiniz günler."
    };

    /// <summary>Planı çalıştırır. zorla=false: ayar açık + Pazartesi sabahı (ya da telafi günü) + saat gelmişse; zorla=true: şimdi (bu hafta, HATA olanlar dahil).
    /// Outlook kalıcı hata verirse (kurulu değil / yetki uyuşmazlığı) kalan alıcılar denenmez.</summary>
    public static async Task<Sonuc> CalistirAsync(SqlService sql, bool zorla, Gonderici gonder, DateTime? hafta = null, bool tekrar = false)
    {
        var plan = (await sql.ProcAsync("gorev.sp_haftalik_ozet_plan", ("@bas", hafta?.Date), ("@zorla", zorla), ("@yaz", true), ("@tekrar", zorla && tekrar))).ToList();
        if (plan.Count == 0) return new Sonuc("", 0, 0, 0, false, null);
        var bas = Convert.ToDateTime(plan[0]["hafta_bas"], CultureInfo.InvariantCulture).Date;
        var tatiller = await MatrisPosta.TatilleriAlAsync(sql, bas);
        int ok = 0, hata = 0; bool dur = false; string? son = null;
        foreach (var r in plan)
        {
            if (dur) break;
            var sicil = T(r["sicil_no"]); var tur = T(r["tur"]); var adres = T(r["eposta"]);
            try
            {
                var rows = await sql.ProcAsync("gorev.sp_haftalik_ozet_icerik", ("@bas", bas), ("@sicil", sicil), ("@tur", tur));
                var html = MatrisPosta.Gorsel(bas, rows.Select(x => new MatrisPosta.Kisi(T(x["adi_soyadi"]), T(x["bolum"]), x["hucreler_json"] as string, x["izinler_json"] as string)), tatiller, Not(tur));
                var konu = "Haftalık Görevlendirme Özeti " + bas.ToString("dd.MM.yyyy") + " – " + bas.AddDays(6).ToString("dd.MM.yyyy");
                var s = await gonder(adres, konu, html, null);
                if (s.Basarili) { await Kaydet(sql, bas, sicil, tur, "GONDERILDI", null); ok++; }
                else { await Kaydet(sql, bas, sicil, tur, "HATA", s.Hata); hata++; son = s.Hata; if (s.Kalici) dur = true; }
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                var m = ex.Message.Length > 380 ? ex.Message[..380] : ex.Message;
                try { await Kaydet(sql, bas, sicil, tur, "HATA", m); } catch (Exception) { /* kayıt yazılamadı: bir sonraki turda yeniden denenir */ }
                hata++; son = m;
            }
        }
        return new Sonuc(bas.ToString("yyyy-MM-dd"), ok, hata, 0, dur, son);
    }

    private static Task Kaydet(SqlService sql, DateTime bas, string sicil, string tur, string durum, string? hata) =>
        sql.ProcAsync("gorev.sp_haftalik_ozet_kaydet", ("@bas", bas), ("@sicil", sicil), ("@tur", tur), ("@durum", durum), ("@hata", hata));
}
