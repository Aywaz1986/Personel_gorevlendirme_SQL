using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Gorevlendirme;

/// <summary>Outlook tanı sonucu (Dilim 50). <c>OutlookYonetici</c> null: öğrenilemedi (erişim reddedildi → büyük olasılıkla yüksek yetkili).</summary>
public sealed record TaniSonucu(bool UygulamaYonetici, bool OutlookCalisiyor, bool? OutlookYonetici, string? Hesap, bool Gonderildi, long SureMs, string? Hata, bool Zamanasimi);

/// <summary>Açılış / periyodik posta durumu (Dilim 52). Seviye: aktif, uyari, hata.</summary>
public sealed record PostaDurumu(string Seviye, string Metin, bool UygulamaYonetici, bool OutlookCalisiyor, bool? OutlookYonetici, bool KlasikOutlookVar);

/// <summary>
/// "Outlook sınaması": yetki düzeylerini denetler, Outlook'un varsayılan hesabına (kendine) bir sınama postası gönderir.
/// Outlook gönderimden önce sınıflandırma / güvenlik sınıfı penceresi açıyorsa Send() bu pencere onaylanana kadar bekler; süre aşılırsa
/// kullanıcıya Outlook penceresine bakması söylenir (gönderim iş parçacığı arka planda sürer, onaylanınca posta yine gider).
/// Gerçek Outlook gerektirdiğinden yalnız metin üreten kısım birim testlidir.
/// </summary>
public static class OutlookTani
{
    internal static readonly TimeSpan Bekleme = TimeSpan.FromSeconds(45);

    /// <summary>Posta göndermeden uygulama ve Outlook yetkisine bakar (açılışta ve ~30 sn'de bir). Gönderim kuyruğuna dokunmaz.</summary>
    public static PostaDurumu Denetle()
    {
        var klasik = OperatingSystem.IsWindows() && Type.GetTypeFromProgID("Outlook.Application") is not null;
        var uyg = OutlookGonderici.YoneticiMi();
        var (calisiyor, oy) = OutlookSureci();
        var (seviye, metin) = Karar(klasik, uyg, calisiyor, oy);
        return new PostaDurumu(seviye, metin, uyg, calisiyor, oy, klasik);
    }

    /// <summary>Karar tablosu (birim testli): yalnız ikisi de normal yetkideyse "aktif"; Outlook kapalıysa gönderimde otomatik açılır.</summary>
    internal static (string Seviye, string Metin) Karar(bool klasikOutlookVar, bool uygulamaYonetici, bool outlookCalisiyor, bool? outlookYonetici)
    {
        if (!klasikOutlookVar) return ("hata", "Posta gönderilmez: klasik Outlook kurulu değil (Yeni Outlook desteklenmez).");
        if (uygulamaYonetici && !outlookCalisiyor) return ("hata", "Posta gönderilmez: uygulama YÖNETİCİ yetkisiyle çalışıyor. Uygulamayı normal açın.");
        if (!outlookCalisiyor) return ("aktif", "Posta gönderimi aktif (Outlook kapalı; gönderimde otomatik açılır).");
        if (outlookYonetici is null) return ("uyari", uygulamaYonetici ? "Belirsiz: uygulama YÖNETİCİ, Outlook yetkisi okunamadı. İkisini de normal açın." : "Belirsiz: Outlook yetkisi okunamadı (yönetici olabilir). Outlook'u normal açın.");
        if (uygulamaYonetici && outlookYonetici == true) return ("uyari", "Uygulama ve Outlook YÖNETİCİ yetkisiyle çalışıyor. İkisini de normal yetkiyle açın.");
        if (uygulamaYonetici) return ("hata", "Posta gönderilmez: uygulama YÖNETİCİ, Outlook normal yetkide. Uygulamayı normal açın.");
        if (outlookYonetici == true) return ("hata", "Posta gönderilmez: Outlook YÖNETİCİ yetkisiyle çalışıyor. Outlook'u kapatıp normal açın.");
        return ("aktif", "Posta gönderimi aktif.");
    }

    public static async Task<TaniSonucu> CalistirAsync()
    {
        var yon = OutlookGonderici.YoneticiMi();
        var (calisiyor, oy) = OutlookSureci();
        var sw = Stopwatch.StartNew();
        var tcs = new TaskCompletionSource<(bool Ok, string? Hesap, string? Hata)>();
        var t = new Thread(() =>
        {
            string? hesap = null;
            try { tcs.SetResult(Sina(out hesap)); }
            catch (Exception ex) { tcs.SetResult((false, hesap, OutlookGonderici.Cevir(ex))); }
        });
        t.SetApartmentState(ApartmentState.STA); t.IsBackground = true; t.Start();
        var bitti = await Task.WhenAny(tcs.Task, Task.Delay(Bekleme));
        if (bitti != tcs.Task)
            return new TaniSonucu(yon, calisiyor, oy, null, false, sw.ElapsedMilliseconds, null, true);
        var (ok, h, hata) = await tcs.Task;
        return new TaniSonucu(yon, calisiyor, oy, h, ok, sw.ElapsedMilliseconds, hata, false);
    }

    private static (bool, string?, string?) Sina(out string? hesap)
    {
        hesap = null;
        if (Type.GetTypeFromProgID("Outlook.Application") is null) return (false, null, "Klasik Outlook kurulu değil (Yeni Outlook COM desteklemez).");
        object? app = OutlookGonderici.AcikOutlookAl() ?? Activator.CreateInstance(Type.GetTypeFromProgID("Outlook.Application")!);
        if (app is null) return (false, null, "Outlook başlatılamadı.");
        try
        {
            dynamic o = app;
            hesap = VarsayilanAdres(o);
            if (string.IsNullOrWhiteSpace(hesap)) return (false, null, "Outlook varsayılan hesap adresi okunamadı.");
            dynamic m = o.CreateItem(0);
            m.To = hesap;
            m.Subject = "[Görevlendirme] Outlook sınama postası";
            m.Body = "Bu ileti Personel Görevlendirme uygulamasının Outlook sınamasıdır; ulaştıysa gönderim çalışıyor demektir. Silebilirsiniz.";
            m.Send();
            return (true, hesap, null);
        }
        finally { if (Marshal.IsComObject(app)) Marshal.ReleaseComObject(app); }
    }

    private static string? VarsayilanAdres(dynamic o)
    {
        try { var s = (string?)o.Session.CurrentUser.AddressEntry.GetExchangeUser()?.PrimarySmtpAddress; if (!string.IsNullOrWhiteSpace(s)) return s; } catch { /* Exchange değil */ }
        try { var s = (string?)o.Session.Accounts[1].SmtpAddress; if (!string.IsNullOrWhiteSpace(s)) return s; } catch { /* hesap yok */ }
        try { return (string?)o.Session.CurrentUser.Address; } catch { return null; }
    }

    [DllImport("kernel32.dll", SetLastError = true)] private static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr h);
    [DllImport("advapi32.dll", SetLastError = true)] private static extern bool OpenProcessToken(IntPtr p, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true)] private static extern bool GetTokenInformation(IntPtr token, int cls, out int value, int len, out int ret);

    /// <summary>Sürecin belirteci yükseltilmiş mi? Okunamazsa null.</summary>
    internal static bool? YuksekMi(int pid)
    {
        var hp = OpenProcess(0x1000, false, pid);   // PROCESS_QUERY_LIMITED_INFORMATION
        if (hp == IntPtr.Zero) return null;
        try
        {
            if (!OpenProcessToken(hp, 0x8, out var tk)) return null;
            try { return GetTokenInformation(tk, 20, out var v, 4, out _) ? v != 0 : null; } finally { CloseHandle(tk); }
        }
        finally { CloseHandle(hp); }
    }

    /// <summary>Bu sürecin belirteç tipi: 1 varsayılan (UAC yok), 2 tam (yükseltilmiş), 3 sınırlı; okunamazsa 0.</summary>
    internal static int BelirecTipi()
    {
        var hp = OpenProcess(0x1000, false, Environment.ProcessId);
        if (hp == IntPtr.Zero) return 0;
        try
        {
            if (!OpenProcessToken(hp, 0x8, out var tk)) return 0;
            try { return GetTokenInformation(tk, 18, out var v, 4, out _) ? v : 0; } finally { CloseHandle(tk); }
        }
        finally { CloseHandle(hp); }
    }

    /// <summary>(çalışıyor mu, yüksek yetkili mi?) — okunamazsa ikincisi null.</summary>
    private static (bool, bool?) OutlookSureci()
    {
        try
        {
            var l = Process.GetProcessesByName("OUTLOOK");
            if (l.Length == 0) return (false, null);
            return (true, OperatingSystem.IsWindows() ? YuksekMi(l[0].Id) : null);
        }
        catch (Exception ex) when (ex is InvalidOperationException or System.ComponentModel.Win32Exception) { return (false, null); }
    }

    /// <summary>Kullanıcıya gösterilen özet ve öneri (birim testli).</summary>
    public static string Yorum(TaniSonucu s)
    {
        if (s.Zamanasimi)
            return $"Outlook {Bekleme.TotalSeconds:0} sn içinde yanıt vermedi. Outlook'ta açık bir pencere olabilir: gönderimden önce çıkan SINIFLANDIRMA / GÜVENLİK SINIFI penceresini bulup seçim yapın ve onaylayın (görev çubuğunda yanıp sönebilir ya da diğer pencerelerin arkasında kalabilir). Onaylanınca sınama postası yine gider.";
        if (s.Gonderildi) return "Gönderim çalışıyor: sınama postası " + s.Hesap + " adresine gönderildi (" + s.SureMs + " ms). Gelen kutunuzda görmelisiniz.";
        if (s.UygulamaYonetici && s.OutlookYonetici != true)
            return "Uygulama YÖNETİCİ yetkisiyle çalışıyor, Outlook normal yetkide: bu uyuşmazlık gönderimi engeller. Uygulamayı kapatıp normal (çift tıkla) açın." + Ek(s);
        if (!s.UygulamaYonetici && s.OutlookYonetici == true)
            return "Outlook YÖNETİCİ yetkisiyle çalışıyor, uygulama normal yetkide: Outlook'u kapatıp normal açın." + Ek(s);
        if (!s.OutlookCalisiyor) return "Outlook çalışmıyor; açılması denendi." + Ek(s);
        return "Gönderilemedi." + Ek(s);
    }

    private static string Ek(TaniSonucu s) => string.IsNullOrWhiteSpace(s.Hata) ? "" : " Ayrıntı: " + s.Hata;
}
