using System.Runtime.InteropServices;
using System.Security.Principal;

namespace Gorevlendirme;

/// <summary>
/// Klasik Outlook'u COM (geç bağlama) ile kullanır: açık Outlook'a bağlanır, kapalıysa arka planda açar.
/// Gönderen hesap Outlook'un varsayılan hesabıdır (işlemi yapan kişinin kendi adresi). Outlook ile aynı yetki düzeyinde
/// çalışmak gerekir: biri yönetici ise COM 0x80080005 / 0x800401E3 verir. Gerçek Outlook gerektirdiğinden birim testi yok (Murat sahada sınar).
/// </summary>
public sealed class OutlookGonderici : IPostaGonderici
{
    private const string ProgId = "Outlook.Application";

    public Task<PostaSonucu> GonderAsync(string adres, string konu, string govde, string? cc = null) => GonderAsync(adres, konu, govde, cc, false);

    /// <summary>Dilim 81: gövde hazır HTML'dir (Haftalık Özet tablosu); altbilgi eklenir.</summary>
    public Task<PostaSonucu> GonderHtmlAsync(string adres, string konu, string html, string? cc = null) => GonderAsync(adres, konu, html, cc, true);

    private Task<PostaSonucu> GonderAsync(string adres, string konu, string govde, string? cc, bool html)
    {
        var tcs = new TaskCompletionSource<PostaSonucu>();
        var t = new Thread(() =>
        {
            try { tcs.SetResult(Gonder(adres, konu, govde, cc, html)); }
            catch (Exception ex) { tcs.SetResult(new PostaSonucu(Cevir(ex), Kalici(ex))); }
        });
        t.SetApartmentState(ApartmentState.STA);
        t.IsBackground = true;
        t.Start();
        return tcs.Task;
    }

    private static PostaSonucu Gonder(string adres, string konu, string govde, string? cc, bool html)
    {
        if (Type.GetTypeFromProgID(ProgId) is null)
            return new PostaSonucu("Klasik Outlook kurulu değil (Yeni Outlook COM desteklemez).", true);
        object? app = AcikOutlook();
        app ??= Activator.CreateInstance(Type.GetTypeFromProgID(ProgId)!);
        if (app is null) return new PostaSonucu("Outlook başlatılamadı.", true);
        object? ileti = null;
        try
        {
            dynamic o = app;
            ileti = o.CreateItem(0);
            dynamic m = ileti!;
            m.To = adres;
            if (!string.IsNullOrWhiteSpace(cc)) m.CC = cc;
            m.Subject = konu;
            if (html) { m.HTMLBody = govde + "<p style=\"font-size:11px;color:#6b7280\">— Personel Görevlendirme Sistemi</p>"; m.Send(); return PostaSonucu.Tamam; }
            var tam = govde + "\r\n\r\n— Personel Görevlendirme Sistemi (otomatik ileti)";
            if (PostaBicim.BaglantiVarMi(tam)) m.HTMLBody = PostaBicim.Html(tam);   // [işlem adı](adres) → tıklanabilir işlem adı, açık adres görünmez
            else m.Body = tam;
            m.Send();
            return PostaSonucu.Tamam;
        }
        finally
        {
            if (ileti is not null && Marshal.IsComObject(ileti)) Marshal.ReleaseComObject(ileti);
            if (Marshal.IsComObject(app)) Marshal.ReleaseComObject(app);
        }
    }

    [DllImport("ole32.dll", CharSet = CharSet.Unicode)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int CLSIDFromProgID(string progId, out Guid clsid);

    [DllImport("oleaut32.dll")]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int GetActiveObject(ref Guid rclsid, IntPtr reserved, [MarshalAs(UnmanagedType.IUnknown)] out object? obj);

    /// <summary>Çalışan Outlook'a bağlanır; yoksa ya da bağlanamazsa null (bu durumda yeni örnek denenir).</summary>
    internal static object? AcikOutlookAl() => AcikOutlook();

    private static object? AcikOutlook()
    {
        try
        {
            if (CLSIDFromProgID(ProgId, out var clsid) != 0) return null;
            return GetActiveObject(ref clsid, IntPtr.Zero, out var o) == 0 ? o : null;
        }
        catch (Exception ex) when (ex is DllNotFoundException or EntryPointNotFoundException or COMException) { return null; }
    }

    public static bool YoneticiMi()
    {
        try
        {
            using var kimlik = WindowsIdentity.GetCurrent();
            return new WindowsPrincipal(kimlik).IsInRole(WindowsBuiltInRole.Administrator);
        }
        catch (Exception ex) when (ex is System.Security.SecurityException or UnauthorizedAccessException) { return false; }
    }

    internal static bool Kalici(Exception ex) => Hresult(ex) is 0x80080005 or 0x800401E3 or 0x80040154;

    internal static string Cevir(Exception ex)
    {
        var h = Hresult(ex);
        if (h is 0x80080005 or 0x800401E3)
            return "Outlook ile uygulama farklı yetki düzeyinde çalışıyor (biri yönetici). Uygulamayı ve Outlook'u normal yetkiyle açın." + (YoneticiMi() ? " Uygulama şu an YÖNETİCİ olarak çalışıyor." : "");
        if (h == 0x80040154) return "Klasik Outlook kurulu değil.";
        var msg = ex.Message;
        return (string.IsNullOrWhiteSpace(msg) ? ex.GetType().Name : msg).Replace("\r", " ").Replace("\n", " ");
    }

    private static uint Hresult(Exception ex) => unchecked((uint)ex.HResult);
}
