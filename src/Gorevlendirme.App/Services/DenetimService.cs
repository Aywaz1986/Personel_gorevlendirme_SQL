using System.Text;
using System.Text.Json;

namespace Gorevlendirme;

/// <summary>
/// Denetim Merkezi (Dilim 43, 028): çift katmanlı denetim. Veri değişiklikleri gorev.islem_log'a yordamların içinde yazılır;
/// okuma, dışa aktarım, oturum, 50023/50024 engelleri ve arayüz hareketleri gorev.olay_log'a bu sınıf üzerinden yazılır.
/// İşlemi yapanı sunucu yazar (ORIGINAL_LOGIN()). Olay yazımı en iyi çabadır: başarısızlığı asıl işlemi bozmaz.
/// </summary>
public static class DenetimService
{
    public static readonly string[] Alanlar = { "TALEP", "ATAMA", "IZIN_RAPOR", "HAFTALIK", "ANALIZ", "HAVUZ_TAKVIM", "YETKI_KADRO", "SISTEM_OTURUM" };
    public static readonly string[] Tipler = { "YAZMA", "OKUMA", "DISA_AKTARIM", "OTURUM", "YETKI_HATASI", "DOGRULAMA", "ARAYUZ" };
    private static readonly string[] ArayuzTurleri = { "Sekme", "Düğme", "Kart", "Satır", "Filtre", "Sayfa", "Pencere", "Seçim" };
    public const int ToplamEnFazlaOlay = 300;
    public const int EtiketEnFazla = 60;

    /// <summary>Köprü komutu → uygulama alanı. Bilinmeyen komut SISTEM_OTURUM sayılır (yeni komut eklenince denetim testi uyarır).</summary>
    public static string AlanBul(string komut)
    {
        var k = komut ?? "";
        bool Basla(params string[] on) => on.Any(o => k.StartsWith(o, StringComparison.Ordinal));
        if (Basla("atama", "revizeOnayla", "revizeFazlalik", "revizeMusaitlik", "ikameBekleyenler", "gorevlerim")) return "ATAMA";
        if (Basla("talep", "bildirim", "revize", "sorumluDevir", "sayaclar")) return "TALEP";
        if (Basla("izin", "rapor")) return "IZIN_RAPOR";
        if (Basla("matris")) return "HAFTALIK";
        if (Basla("analiz", "arsiv", "eski")) return "ANALIZ";
        if (Basla("havuz", "takvim")) return "HAVUZ_TAKVIM";
        if (Basla("kadro", "eslestirme", "istisna", "ben", "rolPersonel", "personelAra")) return "YETKI_KADRO";
        return "SISTEM_OTURUM";
    }

    /// <summary>Arayüz sayfa kimliği (S.sayfa; Ayarlar için "ayarlar:&lt;sekme&gt;") → uygulama alanı. Arayüzdeki denetimAlani() ile aynı tablo.</summary>
    public static string SayfaAlani(string? sayfa) => (sayfa ?? "") switch
    {
        "talep" => "TALEP",
        "gorevim" or "izin" => "IZIN_RAPOR",
        "matris" => "HAFTALIK",
        "analiz" or "ayarlar:eskiveri" => "ANALIZ",
        "havuz" or "takvim" => "HAVUZ_TAKVIM",
        "yetki" or "ayarlar:kadro" => "YETKI_KADRO",
        _ => "SISTEM_OTURUM",
    };

    public record Kanca(string Alan, string Tip, string Islem, string Nesne);

    /// <summary>Başarılı olunca olay yazılan komutlar (hassas okuma ve dışa aktarım). Rapor evrakı sunucuda (sp_rapor_evrak) yazılır.</summary>
    public static readonly IReadOnlyDictionary<string, Kanca> Kancalar = new Dictionary<string, Kanca>(StringComparer.Ordinal)
    {
        ["izinListe"] = new("IZIN_RAPOR", "OKUMA", "IZIN_LISTE_OKU", "IzinKayitlari"),
        ["raporListe"] = new("IZIN_RAPOR", "OKUMA", "RAPOR_LISTE_OKU", "RaporKayitlari"),
        ["analizPersonel"] = new("ANALIZ", "OKUMA", "PERSONEL_KAPASITE_OKU", "PersonelAnaliz"),
        ["analizPersonelDetay"] = new("ANALIZ", "OKUMA", "PERSONEL_DETAY_OKU", "PersonelDetay"),
        ["matrisExcel"] = new("HAFTALIK", "DISA_AKTARIM", "MATRIS_EXCEL", "HaftalikMatris"),
        ["matrisEposta"] = new("HAFTALIK", "DISA_AKTARIM", "MATRIS_EPOSTA", "HaftalikMatris"),
        ["matrisHtml"] = new("HAFTALIK", "DISA_AKTARIM", "MATRIS_YAZDIR", "HaftalikMatris"),
        ["analizExcel"] = new("ANALIZ", "DISA_AKTARIM", "EXCEL_AKTAR", "AnalizRapor"),
        ["planlamaExcel"] = new("ANALIZ", "DISA_AKTARIM", "PLANLAMA_EXCEL", "PlanlamaRapor"),
        ["talepListeExcel"] = new("TALEP", "DISA_AKTARIM", "TALEP_EXCEL", "TalepListesi"),
        ["takvimSablonXlsx"] = new("HAVUZ_TAKVIM", "DISA_AKTARIM", "TAKVIM_SABLON_AKTAR", "TakvimSablon"),
        ["dosyaKaydet"] = new("SISTEM_OTURUM", "DISA_AKTARIM", "DOSYA_KAYDET", "Dosya"),
    };

    private static readonly Dictionary<string, DateTime> _son = new();

    private static string Temiz(string? s, int en)
    {
        if (string.IsNullOrEmpty(s)) return "";
        var sb = new StringBuilder(Math.Min(s.Length, en));
        foreach (var c in s) { if (sb.Length >= en) break; sb.Append(char.IsControl(c) ? ' ' : c); }
        return sb.ToString().Trim();
    }

    public static async Task OlayYazAsync(SqlService sql, string alan, string tip, string islem, string? yordam, string? nesne, string? nesneNo, string? ayrinti)
    {
        await sql.ProcAsync("gorev.sp_olay_yaz", ("@alan", alan), ("@tip", tip), ("@islem", islem), ("@yordam", yordam), ("@nesne", nesne), ("@nesne_no", nesneNo),
            ("@ayrinti", ayrinti), ("@surum", AppInfo.Version));
    }

    /// <summary>En iyi çaba: hata yutulur (şema henüz kurulu değil, bağlantı koptu vb.). Aynı olay 10 sn içinde tekrar yazılmaz.</summary>
    public static async Task<bool> GuvenliYazAsync(SqlService? sql, string alan, string tip, string islem, string? yordam, string? nesne, string? nesneNo, string? ayrinti)
    {
        if (sql is null) return false;
        var anahtar = string.Join("|", alan, tip, islem, yordam, nesneNo, ayrinti);
        lock (_son)
        {
            var simdi = DateTime.UtcNow;
            if (_son.TryGetValue(anahtar, out var t) && (simdi - t).TotalSeconds < 10) return false;
            _son[anahtar] = simdi;
            if (_son.Count > 500) foreach (var k in _son.Where(x => (simdi - x.Value).TotalMinutes > 5).Select(x => x.Key).ToList()) _son.Remove(k);
        }
        try { await OlayYazAsync(sql, alan, tip, islem, yordam, nesne, nesneNo, Temiz(ayrinti, 3900)); return true; }
        catch (Exception) { return false; }
    }

    /// <summary>Sunucu hata numarasından olay tipi ve işlem kodu: 50023 yetki; 50030/50031/50024… doğrulama.</summary>
    public static (string Tip, string Islem) HataSinifi(GorevException ex) => ex.Numara switch
    {
        50023 or 50022 => ("YETKI_HATASI", "YETKISIZ_ISLEM_DENEMESI"),
        50030 => ("DOGRULAMA", "CAKISMA_ENGELI"),
        50031 => ("DOGRULAMA", "IZIN_RAPOR_ENGELI"),
        _ => ex.Code == "yetki" ? ("YETKI_HATASI", "YETKISIZ_ISLEM_DENEMESI") : ("DOGRULAMA", "DOGRULAMA_HATASI"),
    };

    public static bool HataLoglanir(GorevException ex) => ex.Code is "yetki" or "dogrulama" or "cakisma" or "izin_rapor";

    /// <summary>Komut bağımsız değişkenlerinden kısa, veri içermeyen bir özet (yalnız tarih/kimlik/süzgeç anahtarları).</summary>
    public static string ArgOzet(JsonElement a)
    {
        if (a.ValueKind != JsonValueKind.Object) return "";
        var parcalar = new List<string>();
        foreach (var k in new[] { "bas", "bit", "durum", "sicil", "id", "tur", "ana", "bolum" })
            if (a.TryGetProperty(k, out var v) && v.ValueKind is JsonValueKind.String or JsonValueKind.Number)
            {
                var d = Temiz(v.ToString(), 40);
                if (d.Length > 0) parcalar.Add(k + "=" + d);
            }
        return string.Join(", ", parcalar);
    }

    /// <summary>Başarılı komut için olay (hassas okuma / dışa aktarım). Kayıt penceresi iptal edilmişse yazılmaz.</summary>
    public static async Task KancaAsync(AppState st, string komut, JsonElement args, object? sonuc)
    {
        if (!Kancalar.TryGetValue(komut, out var k)) return;
        string? dosya = null; int? satir = null;
        if (sonuc is not null)
        {
            var je = JsonSerializer.SerializeToElement(sonuc);
            if (je.ValueKind == JsonValueKind.Object)
            {
                if (je.TryGetProperty("iptal", out var ip) && ip.ValueKind == JsonValueKind.True) return;
                if (je.TryGetProperty("yol", out var y) && y.ValueKind == JsonValueKind.String) dosya = Path.GetFileName(y.GetString());
                if (je.TryGetProperty("satir", out var s) && s.ValueKind == JsonValueKind.Number && s.TryGetInt32(out var n)) satir = n;
            }
        }
        var sayfa = Args.S(args, "sayfa");
        var alan = komut == "dosyaKaydet" ? SayfaAlani(sayfa) : k.Alan;
        if (komut == "dosyaKaydet" && sayfa == "ayarlar:log") k = new Kanca(alan, k.Tip, "LOG_CSV_AKTAR", "DenetimMerkezi");
        var ayr = k.Tip == "DISA_AKTARIM"
            ? $"{dosya ?? Args.S(args, "ad", "dosya")} dosyaya kaydedildi" + (satir is int sn ? $" ({sn} satır)." : ".")
            : $"{komut} sorgulandı" + (ArgOzet(args) is { Length: > 0 } o ? " (" + o + ")." : ".");
        await GuvenliYazAsync(st.Sql, alan, k.Tip, k.Islem, komut, k.Nesne, dosya ?? (ArgOzet(args) is { Length: > 0 } o2 ? o2 : null), ayr);
    }

    /// <summary>Sunucu 50023/50024/50030/50031 ile reddettiğinde olay.</summary>
    public static async Task HataAsync(AppState st, string komut, JsonElement args, GorevException ex)
    {
        if (!HataLoglanir(ex) || komut is "olayToplu" or "oturumBildir" or "denetimListe" or "denetimOzet" or "denetimKapsam" or "olayTemizle") return;
        var (tip, islem) = HataSinifi(ex);
        var numara = ex.Numara > 0 ? ex.Numara : (tip == "YETKI_HATASI" ? 50023 : 50024);
        var arg = ArgOzet(args);
        await GuvenliYazAsync(st.Sql, AlanBul(komut), tip, islem, komut, "Komut", "HATA-" + numara,
            $"SQL {numara}: {Temiz(ex.Message, 600)}" + (arg.Length > 0 ? " [" + arg + "]" : ""));
    }

    // ---- Arayüz hareketleri (10 sn'lik yığın) ----

    public record ArayuzOlay(string Alan, string Tur, string Ad);

    /// <summary>Arayüzden gelen yığını doğrular (alan ve tür beyaz listesi, etiket kısaltma, en çok 300 olay).</summary>
    public static List<ArayuzOlay> YiginOku(JsonElement a)
    {
        var liste = new List<ArayuzOlay>();
        if (a.ValueKind != JsonValueKind.Object || !a.TryGetProperty("olaylar", out var o) || o.ValueKind != JsonValueKind.Array) return liste;
        foreach (var e in o.EnumerateArray())
        {
            if (liste.Count >= ToplamEnFazlaOlay) break;
            if (e.ValueKind != JsonValueKind.Object) continue;
            var alan = Args.S(e, "a"); var tur = Args.S(e, "t"); var ad = Temiz(Args.S(e, "ad"), EtiketEnFazla);
            if (!Alanlar.Contains(alan) || !ArayuzTurleri.Contains(tur) || ad.Length == 0) continue;
            liste.Add(new ArayuzOlay(alan, tur, ad));
        }
        return liste;
    }

    /// <summary>Ardışık aynı alandaki olayları tek satırda toplar: "4 olay: Sekme[Haftalık Özet] → Düğme[…]".</summary>
    public static List<(string Alan, int Adet, string Ayrinti)> YiginGrupla(IReadOnlyList<ArayuzOlay> olaylar)
    {
        var sonuc = new List<(string, int, string)>();
        foreach (var grup in olaylar.GroupBy(x => x.Alan, StringComparer.Ordinal))
        {
            var l = grup.ToList();
            var metin = string.Join(" → ", l.Select(x => $"{x.Tur}[{x.Ad}]"));
            sonuc.Add((grup.Key, l.Count, $"10 sn toplu arayüz yığını ({l.Count} olay): " + (metin.Length > 3500 ? metin[..3500] + "…" : metin)));
        }
        return sonuc;
    }

    public static async Task<int> YiginYazAsync(AppState st, JsonElement a)
    {
        var olaylar = YiginOku(a);
        if (olaylar.Count == 0 || st.Sql is null) return 0;
        var yazilan = 0;
        foreach (var (alan, adet, ayr) in YiginGrupla(olaylar))
            if (await GuvenliYazAsync(st.Sql, alan, "ARAYUZ", "UI_TOPLU_OLAY", "olayToplu (10 sn yığın)", "Arayüz", "YIGIN-" + adet, ayr)) yazilan += adet;
        return yazilan;
    }

    // ---- Oturum olayları ----

    public static (string Islem, string Nesne, string Alan) OturumTanim(string durum) => durum switch
    {
        "ac" => ("OTURUM_AC", "Oturum", "SISTEM_OTURUM"),
        "yetkisiz" => ("YETKISIZ_GIRIS", "Oturum", "SISTEM_OTURUM"),
        "surum_red" => ("BAGLANTI_HATA", "SURUM-UYARI", "SISTEM_OTURUM"),
        "zaman_asimi" => ("ZAMAN_ASIMI", "Oturum", "SISTEM_OTURUM"),
        "kapat" => ("OTURUM_KAPAT", "Oturum", "SISTEM_OTURUM"),
        _ => ("", "", ""),
    };

    public static async Task<bool> OturumYazAsync(AppState st, string durum, string? ayrinti)
    {
        var (islem, nesne, alan) = OturumTanim(durum);
        if (islem.Length == 0 || st.Sql is null) return false;
        if (durum == "ac") { if (st.OturumAcildi) return false; st.OturumAcildi = true; }
        if (durum is "kapat" or "zaman_asimi") { if (st.OturumKapandi || !st.OturumAcildi && durum == "kapat") return false; st.OturumKapandi = true; }
        var ayr = string.IsNullOrWhiteSpace(ayrinti) ? islem switch
        {
            "OTURUM_AC" => "Windows kimlik doğrulaması başarılı.",
            "ZAMAN_ASIMI" => "20 dakika hareketsizlik nedeniyle istemci oturumu otomatik olarak kapatıldı.",
            "OTURUM_KAPAT" => "Uygulama kapatıldı.",
            _ => islem,
        } : ayrinti!;
        return await GuvenliYazAsync(st.Sql, alan, "OTURUM", islem, "oturumBildir", nesne, null, ayr + " İstemci: v" + AppInfo.Version + ".");
    }

    // ---- Listeler ----

    private static object? N(object? o) => o is DBNull ? null : o;

    public static async Task<object> ListeAsync(SqlService sql, string? bas, string? bit, string? katman, string? alan, string? tip, string? q, int ust, bool ac) =>
        (await sql.ProcAsync("gorev.sp_denetim_liste", ("@bas", Bos(bas)), ("@bit", Bos(bit)), ("@katman", Bos(katman)), ("@alan", Bos(alan)), ("@tip", Bos(tip)),
            ("@q", Bos(q)), ("@ust", ust), ("@ac", ac))).Select(r => new
        {
            kayitNo = r["kayit_no"], katman = r["katman"], zaman = r["zaman"], alan = r["alan"], tip = r["tip"], islem = r["islem"], yordam = N(r["yordam"]),
            kullanici = r["kullanici"], adSoyad = r["ad_soyad"], surum = N(r["surum"]), nesne = N(r["nesne"]), nesneNo = N(r["nesne_no"]), ayrinti = N(r["ayrinti"]), bugun = r["bugun"],
        }).ToList();

    public static async Task<object> OzetAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_denetim_ozet")).Select(r => new { katman = r["katman"], alan = r["alan"], tip = r["tip"], adet = r["adet"], bugun = r["bugun"], son = N(r["son"]) }).ToList();

    public static async Task<object> KapsamAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_denetim_kapsam")).Select(r => new { yordam = r["yordam"], yazar = r["yazar"], islemLog = r["islem_log_yazar"], olayLog = r["olay_log_yazar"] }).ToList();

    public static async Task<object> TemizleAsync(SqlService sql, string onay)
    {
        var r = (await sql.ProcAsync("gorev.sp_olay_temizle", ("@onay", onay))).First();
        return new { silinen = r["silinen"], saklamaAy = r["saklama_ay"] };
    }

    private static object? Bos(string? s) => string.IsNullOrWhiteSpace(s) ? null : s;
}
