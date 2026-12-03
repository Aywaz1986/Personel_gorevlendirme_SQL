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

    /// <summary>Yöntemler sırayla denenir: 0 kabuk belirteci, 1 görev zamanlayıcı (sınırlı yetki), 2 explorer.exe (argümansız).</summary>
    internal const int YontemSayisi = 3;

    /// <summary>Hangi yöntemle denenecek: yönetici değilse ya da tüm yöntemler bittiyse -1. İşaret yakınsa bir sonraki yöntem.</summary>
    internal static int Yontem(bool yonetici, int? sonYontem, DateTime? sonDeneme, DateTime simdi)
    {
        if (!yonetici) return -1;
        var yakin = sonDeneme is not null && sonDeneme.Value <= simdi && simdi - sonDeneme.Value <= Pencere;
        if (!yakin) return 0;
        var n = (sonYontem ?? -1) + 1;
        return n < YontemSayisi ? n : -1;
    }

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

    /// <summary>Son kayıtlar (en çok 6 satır, " | " ile); yoksa null.</summary>
    public static string? SonDurum()
    {
        try { return File.Exists(Gunluk) ? string.Join(" | ", File.ReadLines(Gunluk).TakeLast(6)) : null; }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { return null; }
    }

    private static string Tani(string exe)
    {
        string luA = "?", onay = "?", uyum = "yok";
        try
        {
            using var k = Microsoft.Win32.Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System");
            luA = Convert.ToString(k?.GetValue("EnableLUA")) ?? "?"; onay = Convert.ToString(k?.GetValue("ConsentPromptBehaviorAdmin")) ?? "?";
            foreach (var kok in new[] { Microsoft.Win32.Registry.CurrentUser, Microsoft.Win32.Registry.LocalMachine })
            {
                using var l = kok.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers");
                if (l?.GetValue(exe) is string v && v.Contains("RUNASADMIN", StringComparison.OrdinalIgnoreCase)) uyum = "RUNASADMIN(" + (kok == Microsoft.Win32.Registry.CurrentUser ? "HKCU" : "HKLM") + ")";
            }
        }
        catch (Exception ex) when (ex is System.Security.SecurityException or UnauthorizedAccessException or IOException) { /* okunamadı */ }
        bool? kabukYuksek = null;
        try { GetWindowThreadProcessId(GetShellWindow(), out var pid); if (pid != 0) kabukYuksek = OutlookTani.YuksekMi((int)pid); } catch (Exception ex) when (ex is DllNotFoundException or EntryPointNotFoundException) { }
        return $"[tanı: belirteç tipi={OutlookTani.BelirecTipi()} (2=yükseltilmiş), kabuk yükseltilmiş={(kabukYuksek is null ? "?" : kabukYuksek.ToString())}, EnableLUA={luA}, ConsentPromptBehaviorAdmin={onay}, uyumluluk={uyum}]";
    }

    /// <summary>true: yeni (normal yetkili) süreç başlatıldı, bu süreç kapanmalı.</summary>
    public static bool Dene(string[] args)
    {
        try
        {
            if (!OperatingSystem.IsWindows() || !OutlookGonderici.YoneticiMi()) return false;
            var exe = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe)) { Yaz("YÖNETİCİ: exe yolu bulunamadı"); return false; }
            DateTime? son = null; int? sonY = null;
            if (File.Exists(Isaret))
            {
                son = File.GetLastWriteTimeUtc(Isaret);
                var t = File.ReadAllText(Isaret).Split('|');
                if (t.Length > 1 && int.TryParse(t[1], out var y)) sonY = y;
            }
            var yontem = Yontem(true, sonY, son, DateTime.UtcNow);
            Yaz("YÖNETİCİ: yöntem " + yontem + " " + Tani(exe));
            if (yontem < 0) { Yaz("YÖNETİCİ: tüm yöntemler denendi, yönetici olarak sürüyor"); return false; }
            File.WriteAllText(Isaret, DateTime.UtcNow.ToString("O") + "|" + yontem);
            var satir = Tirnakla(exe) + string.Concat(args.Select(a => " " + Tirnakla(a)));
            string? hata = yontem switch
            {
                0 => KabukBelirteciyleBaslat(exe, satir),
                1 => GorevZamanlayiciylaBaslat(exe, args),
                _ => args.Length == 0 ? ExplorerIleBaslat(exe) : "argümanlı: explorer yöntemi atlandı",
            };
            Yaz(hata is null ? "YÖNETİCİ: yeniden başlatıldı (yöntem " + yontem + ", argüman " + args.Length + ")" : "YÖNETİCİ: yöntem " + yontem + " başarısız: " + hata);
            if (hata is null) return true;
            // bu yöntem başlatamadı: aynı süreçte sıradaki yöntemi dene
            for (var y = yontem + 1; y < YontemSayisi; y++)
            {
                File.WriteAllText(Isaret, DateTime.UtcNow.ToString("O") + "|" + y);
                hata = y == 1 ? GorevZamanlayiciylaBaslat(exe, args) : args.Length == 0 ? ExplorerIleBaslat(exe) : "argümanlı: atlandı";
                Yaz(hata is null ? "YÖNETİCİ: yeniden başlatıldı (yöntem " + y + ")" : "YÖNETİCİ: yöntem " + y + " başarısız: " + hata);
                if (hata is null) return true;
            }
            return false;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.ComponentModel.Win32Exception or InvalidOperationException)
        { Yaz("YÖNETİCİ: yeniden başlatma hatası: " + ex.Message); return false; }
    }

    private static string? ExplorerIleBaslat(string exe)
    {
        var explorer = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe");
        using var p = Process.Start(new ProcessStartInfo(explorer, Tirnakla(exe)) { UseShellExecute = false });
        return p is null ? "explorer başlatılamadı" : null;
    }

    /// <summary>Görev zamanlayıcıda "sınırlı yetki" (/RL LIMITED) ile tek seferlik görev: görev kullanıcının sınırlı belirteciyle çalışır.</summary>
    private static string? GorevZamanlayiciylaBaslat(string exe, string[] args)
    {
        const string ad = "GorevlendirmeNormalYetki";
        var tr = Tirnakla(exe) + string.Concat(args.Select(a => " " + Tirnakla(a)));
        var sys = Environment.GetFolderPath(Environment.SpecialFolder.System);
        string Calistir(string arg)
        {
            using var p = Process.Start(new ProcessStartInfo(Path.Combine(sys, "schtasks.exe"), arg) { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true })!;
            var o = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd(); p.WaitForExit(15000);
            return p.ExitCode == 0 ? "" : "schtasks " + p.ExitCode + ": " + o.Trim().Replace("\r", " ").Replace("\n", " ");
        }
        var h = Calistir($"/Create /TN {ad} /TR \"{tr.Replace("\"", "\\\"")}\" /SC ONCE /ST 00:00 /RL LIMITED /F");
        if (h != "") return h;
        h = Calistir($"/Run /TN {ad}");
        _ = Calistir($"/Delete /TN {ad} /F");   // çalıştırıldıktan sonra görev silinir (başlatılmış süreç etkilenmez)
        return h == "" ? null : h;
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
