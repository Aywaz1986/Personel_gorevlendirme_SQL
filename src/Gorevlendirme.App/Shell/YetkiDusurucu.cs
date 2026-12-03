using System.Diagnostics;

namespace Gorevlendirme;

/// <summary>
/// Dilim 50: uygulama "Yönetici olarak çalıştır" ile açıldıysa kendini normal yetkiyle yeniden başlatır (explorer.exe aracılığıyla).
/// Neden: Outlook COM yalnız aynı yetki düzeyinde çalışır (yönetici + normal karışımı 0x80080005 verir) ve e-posta gönderimi bozulur.
/// Döngüye karşı: kısa süreli işaret dosyası; yeniden başlatılan süreç yine yöneticiyse (ör. UAC kapalı) bir daha denenmez.
/// </summary>
public static class YetkiDusurucu
{
    internal static readonly TimeSpan Pencere = TimeSpan.FromSeconds(30);

    /// <summary>Karar: yalnız yönetici, argümansız (çift tıklama) ve yakın zamanda denenmemişse yeniden başlat.</summary>
    internal static bool Yeniden(bool yonetici, int argumanSayisi, DateTime? sonDeneme, DateTime simdi) =>
        yonetici && argumanSayisi == 0 && (sonDeneme is null || simdi - sonDeneme.Value > Pencere || sonDeneme.Value > simdi);

    private static string Isaret => Path.Combine(Path.GetTempPath(), "gorevlendirme_yetki_dusur.tmp");

    /// <summary>true: yeni (normal yetkili) süreç başlatıldı, bu süreç kapanmalı.</summary>
    public static bool Dene(string[] args)
    {
        try
        {
            if (!OperatingSystem.IsWindows() || !OutlookGonderici.YoneticiMi()) return false;
            var exe = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe)) return false;
            DateTime? son = File.Exists(Isaret) ? File.GetLastWriteTimeUtc(Isaret) : null;
            if (!Yeniden(true, args.Length, son, DateTime.UtcNow)) return false;
            File.WriteAllText(Isaret, DateTime.UtcNow.ToString("O"));
            var explorer = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe");
            using var p = Process.Start(new ProcessStartInfo(explorer, "\"" + exe + "\"") { UseShellExecute = false });
            return p is not null;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.ComponentModel.Win32Exception or InvalidOperationException) { return false; }
    }
}
