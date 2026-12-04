using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Gorevlendirme;

/// <summary>
/// Dilim 51: Outlook gönderimden önce sınıflandırma / güvenlik sınıfı penceresi açar; bu pencere çoğu zaman Outlook'un veya diğer pencerelerin arkasında kalır.
/// Burada Outlook'un en son açık penceresi (varsa bu onay penceresi, yoksa ana pencere) öne getirilir. Yalnız Windows; gerçek Outlook gerektirir.
/// </summary>
public static class OutlookPencere
{
    private delegate bool EnumProc(IntPtr hwnd, IntPtr lp);
    [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc p, IntPtr lp);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] private static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] private static extern IntPtr GetLastActivePopup(IntPtr h);
    [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] private static extern bool BringWindowToTop(IntPtr h);

    /// <summary>Outlook penceresi bulunup öne getirildiyse true.</summary>
    public static bool OneGetir()
    {
        if (!OperatingSystem.IsWindows()) return false;
        try
        {
            var pidler = Process.GetProcessesByName("OUTLOOK").Select(p => (uint)p.Id).ToHashSet();
            if (pidler.Count == 0) return false;
            var bulunan = new List<IntPtr>();
            EnumWindows((h, _) =>
            {
                GetWindowThreadProcessId(h, out var pid);
                if (pidler.Contains(pid) && IsWindowVisible(h) && GetWindow(h, 4) == IntPtr.Zero) bulunan.Add(h);   // 4 = GW_OWNER: sahipsiz üst düzey pencereler
                return true;
            }, IntPtr.Zero);
            var oneGetirilen = false;
            foreach (var ana in bulunan)
            {
                var hedef = GetLastActivePopup(ana);   // modal onay penceresi varsa o
                if (hedef == IntPtr.Zero) hedef = ana;
                if (IsIconic(ana)) ShowWindow(ana, 9);   // SW_RESTORE
                BringWindowToTop(hedef);
                oneGetirilen |= SetForegroundWindow(hedef);
            }
            return bulunan.Count > 0 && (oneGetirilen || bulunan.Count > 0);
        }
        catch (Exception ex) when (ex is InvalidOperationException or System.ComponentModel.Win32Exception or DllNotFoundException or EntryPointNotFoundException) { return false; }
    }
}
