using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

namespace Gorevlendirme;

/// <summary>
/// Dilim 50: uygulama "Yönetici olarak çalıştır" ile açıldıysa kendini normal yetkiyle yeniden başlatır.
/// Neden: Outlook COM yalnız aynı yetki düzeyinde çalışır (yönetici + normal karışımı 0x80080005 verir).
/// Yöntem: masaüstü kabuğunun (explorer.exe) normal yetki belirteciyle CreateProcessWithTokenW (argümanları korur);
/// olmazsa argümansız durumda explorer.exe aracılığıyla. Döngüye karşı kısa süreli işaret dosyası.
/// Her deneme %LocalAppData%\Gorevlendirme\yetki_dusur.log dosyasına yazılır; son durum Outlook sınamasında görünür.
/// </summary>
public static class YetkiDusurucu
{
    internal static readonly TimeSpan Pencere = TimeSpan.FromSeconds(30);

    /// <summary>Karar: yalnız yönetici ise ve yakın zamanda denenmemişse yeniden başlat.</summary>
    internal static bool Yeniden(bool yonetici, DateTime? sonDeneme, DateTime simdi) =>
        yonetici && (sonDeneme is null || simdi - sonDeneme.Value > Pencere || sonDeneme.Value > simdi);

    private static string Klasor => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Gorevlendirme");
    private static string Isaret => Path.Combine(Path.GetTempPath(), "gorevlendirme_yetki_dusur.tmp");
    private static string Gunluk => Path.Combine(Klasor, "yetki_dusur.log");

    private static void Yaz(string s)
    {
        try { Directory.CreateDirectory(Klasor); File.AppendAllText(Gunluk, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " " + s + Environment.NewLine); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { /* günlük yazılamadı: önemsiz */ }
    }

    /// <summary>Son kayıt (en çok bir satır); yoksa null.</summary>
    public static string? SonDurum()
    {
        try { return File.Exists(Gunluk) ? File.ReadLines(Gunluk).LastOrDefault() : null; }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { return null; }
    }

    /// <summary>true: yeni (normal yetkili) süreç başlatıldı, bu süreç kapanmalı.</summary>
    public static bool Dene(string[] args)
    {
        try
        {
            if (!OperatingSystem.IsWindows() || !OutlookGonderici.YoneticiMi()) return false;
            var exe = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe)) { Yaz("YÖNETİCİ: exe yolu bulunamadı"); return false; }
            DateTime? son = File.Exists(Isaret) ? File.GetLastWriteTimeUtc(Isaret) : null;
            if (!Yeniden(true, son, DateTime.UtcNow)) { Yaz("YÖNETİCİ: 30 sn içinde zaten denendi, yeniden başlatılmadı (kabuk de yönetici olabilir)"); return false; }
            File.WriteAllText(Isaret, DateTime.UtcNow.ToString("O"));
            var satir = Tirnakla(exe) + string.Concat(args.Select(a => " " + Tirnakla(a)));
            var hata = KabukBelirteciyleBaslat(exe, satir);
            if (hata is null) { Yaz("YÖNETİCİ: normal yetkiyle yeniden başlatıldı (kabuk belirteci), argüman " + args.Length); return true; }
            if (args.Length == 0)
            {
                var explorer = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe");
                using var p = Process.Start(new ProcessStartInfo(explorer, Tirnakla(exe)) { UseShellExecute = false });
                if (p is not null) { Yaz("YÖNETİCİ: normal yetkiyle yeniden başlatıldı (explorer); kabuk belirteci hatası: " + hata); return true; }
            }
            Yaz("YÖNETİCİ: yeniden başlatılamadı: " + hata);
            return false;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.ComponentModel.Win32Exception or InvalidOperationException)
        { Yaz("YÖNETİCİ: yeniden başlatma hatası: " + ex.Message); return false; }
    }

    internal static string Tirnakla(string s) => s.Length > 0 && s.IndexOfAny(new[] { ' ', '\t', '"' }) < 0 ? s : "\"" + s.Replace("\"", "\\\"") + "\"";

    [StructLayout(LayoutKind.Sequential)]
    private struct STARTUPINFO
    {
        public int cb; public IntPtr lpReserved, lpDesktop, lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }

    [DllImport("user32.dll")] private static extern IntPtr GetShellWindow();
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("kernel32.dll", SetLastError = true)] private static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr h);
    [DllImport("advapi32.dll", SetLastError = true)] private static extern bool OpenProcessToken(IntPtr p, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool DuplicateTokenEx(IntPtr token, uint access, IntPtr attr, int impLevel, int tokenType, out IntPtr yeni);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CreateProcessWithTokenW(IntPtr token, int logon, string? app, StringBuilder cmd, int flags, IntPtr env, string? dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);

    /// <summary>Masaüstü kabuğunun (normal yetkili) belirteciyle süreç başlatır; hata metni ya da başarıda null.</summary>
    private static string? KabukBelirteciyleBaslat(string exe, string komutSatiri)
    {
        IntPtr hp = IntPtr.Zero, tk = IntPtr.Zero, dup = IntPtr.Zero;
        try
        {
            var kabuk = GetShellWindow();
            if (kabuk == IntPtr.Zero) return "kabuk penceresi yok";
            GetWindowThreadProcessId(kabuk, out var pid);
            hp = OpenProcess(0x1000, false, pid);
            if (hp == IntPtr.Zero) return "kabuk süreci açılamadı (" + Marshal.GetLastWin32Error() + ")";
            if (!OpenProcessToken(hp, 0x2, out tk)) return "kabuk belirteci açılamadı (" + Marshal.GetLastWin32Error() + ")";
            if (!DuplicateTokenEx(tk, 0x02000000, IntPtr.Zero, 2, 1, out dup)) return "belirteç kopyalanamadı (" + Marshal.GetLastWin32Error() + ")";
            var si = new STARTUPINFO { cb = Marshal.SizeOf<STARTUPINFO>() };
            if (!CreateProcessWithTokenW(dup, 0, null, new StringBuilder(komutSatiri), 0, IntPtr.Zero, Path.GetDirectoryName(exe), ref si, out var pi))
                return "süreç başlatılamadı (" + Marshal.GetLastWin32Error() + ")";
            CloseHandle(pi.hProcess); CloseHandle(pi.hThread);
            return null;
        }
        finally { foreach (var h in new[] { dup, tk, hp }) if (h != IntPtr.Zero) CloseHandle(h); }
    }
}
