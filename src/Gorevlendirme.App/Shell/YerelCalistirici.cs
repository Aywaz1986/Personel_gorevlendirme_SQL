using System.Diagnostics;

namespace Gorevlendirme;

/// <summary>
/// Çalışma yeri bilgisi (Dilim 46). Exe ağ klasöründen başlatılıp yerel kopyadan yeniden başlatıldıysa <see cref="KaynakKlasor"/>
/// ortak klasördür: bağlantı dosyaları ve sabit WebView2 klasörü oradan okunur.
/// </summary>
public static class CalismaYeri
{
    /// <summary>Yerel kopya başlatılırken verilen ortak klasör (<c>--kaynak</c>); yoksa null.</summary>
    public static string? KaynakKlasor { get; private set; }
    /// <summary>Bu süreç yerel kopya mı (<c>--yerel</c> ile başlatıldı)?</summary>
    public static bool Yerel { get; private set; }
    /// <summary>Yerel kopya hazırlanamadıysa ya da eski kopya kullanılıyorsa kısa neden; sistem sayfasında ve tanıda görünür.</summary>
    public static string? Not { get; private set; }

    public static string ExeKlasoru => Path.GetDirectoryName(Environment.ProcessPath) ?? AppContext.BaseDirectory;
    /// <summary>Bağlantı dosyalarının ve sabit WebView2 klasörünün okunduğu klasör.</summary>
    public static string Klasor => KaynakKlasor ?? ExeKlasoru;

    internal static void Ayarla(bool yerel, string? kaynak, string? not = null) { Yerel = yerel; KaynakKlasor = kaynak; Not = not; }

    /// <summary>Kısa durum metni: "Yerel kopya", "Ağdan (yerel kopya kapalı/kurulamadı)" ya da "Yerel disk".</summary>
    public static string Ozet()
    {
        if (Yerel) return "Yerel kopya" + (Not is null ? "" : " (" + Not + ")");
        if (YerelCalistirici.AgYolu(Environment.ProcessPath ?? "")) return "Ağ klasöründen" + (Not is null ? "" : " (" + Not + ")");
        return "Yerel disk";
    }
}

/// <summary>
/// Ağ klasöründen (UNC ya da eşlenmiş sürücü) başlatılan exe'yi kullanıcının yerel diskine kopyalayıp oradan yeniden başlatır.
/// Bazı bilgisayarlarda ağdan çalışan program SQL TLS el sıkışmasında zaman aşımına uğruyor, yerel kopyada sorun yok (Dilim 46).
/// Kopyalama başarısızsa sessizce ağdan çalışmaya devam edilir. Kapatmak: ortak <c>Gorevlendirme.baglanti.json</c> içinde <c>"yerelCalistir": false</c>.
/// </summary>
public static class YerelCalistirici
{
    public const string YerelBayrak = "--yerel";
    public const string KaynakBayrak = "--kaynak";
    public const string AyarAnahtari = "yerelCalistir";

    public static string HedefKlasor => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Gorevlendirme", "app");

    /// <summary>UNC (<c>\\sunucu\...</c>) ya da ağ sürücüsü mü?</summary>
    public static bool AgYolu(string path)
    {
        if (string.IsNullOrWhiteSpace(path)) return false;
        try
        {
            var full = Path.GetFullPath(path);
            if (full.StartsWith(@"\\", StringComparison.Ordinal)) return true;
            var root = Path.GetPathRoot(full);
            return !string.IsNullOrEmpty(root) && new DriveInfo(root).DriveType == DriveType.Network;
        }
        catch { return false; }
    }

    /// <summary>"--ad değer" biçimindeki parametrenin değeri; yoksa null.</summary>
    public static string? ArgDeger(string[] args, string ad)
    {
        for (var i = 0; i < args.Length - 1; i++)
            if (string.Equals(args[i], ad, StringComparison.OrdinalIgnoreCase)) return args[i + 1];
        return null;
    }

    public static bool ArgVar(string[] args, string ad) => args.Any(a => string.Equals(a, ad, StringComparison.OrdinalIgnoreCase));

    /// <summary>Ortak klasördeki ayar dosyasında <c>yerelCalistir</c> yoksa ya da true ise etkin.</summary>
    public static bool Etkin(string kaynakKlasor)
    {
        var o = SharedConnection.DosyaOku(Path.Combine(kaynakKlasor, SharedConnection.FileName));
        return !(o.TryGetPropertyValue(AyarAnahtari, out var n) && n is System.Text.Json.Nodes.JsonValue v && v.TryGetValue<bool>(out var b) && !b);
    }

    /// <summary>Hedef yoksa ya da boyut/son yazma zamanı kaynaktan farklıysa kopyalanmalı.</summary>
    public static bool KopyaGerekli(string kaynak, string hedef)
    {
        var k = new FileInfo(kaynak); var h = new FileInfo(hedef);
        if (!h.Exists) return true;
        return h.Length != k.Length || Math.Abs((h.LastWriteTimeUtc - k.LastWriteTimeUtc).TotalSeconds) > 2;
    }

    /// <summary>Önce .tmp'ye yazar, bitince asıl dosyanın yerine taşır; yarım dosya çalışmaz.</summary>
    public static void AtomikKopyala(string kaynak, string hedef)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(hedef)!);
        var tmp = hedef + ".tmp-" + Guid.NewGuid().ToString("N");
        try
        {
            File.Copy(kaynak, tmp, overwrite: true);
            File.SetLastWriteTimeUtc(tmp, File.GetLastWriteTimeUtc(kaynak));
            File.Move(tmp, hedef, overwrite: true);
        }
        finally { try { if (File.Exists(tmp)) File.Delete(tmp); } catch { /* geçici dosya silinemezse sorun değil */ } }
    }

    /// <summary>Başlatma parametreleri: özgün parametreler + <c>--yerel</c> + <c>--kaynak</c>.</summary>
    public static List<string> YeniArgumanlar(string[] args, string kaynakKlasor)
    {
        var l = args.Where(a => !string.Equals(a, YerelBayrak, StringComparison.OrdinalIgnoreCase)).ToList();
        l.Add(YerelBayrak); l.Add(KaynakBayrak); l.Add(kaynakKlasor);
        return l;
    }

    /// <summary>
    /// true: yerel kopya başlatıldı, bu süreç kapanmalı. false: bu süreç çalışmaya devam eder (yerel kopya zaten, ağ yolunda değil,
    /// ayar kapalı ya da kopyalama başarısız).
    /// </summary>
    public static bool Dene(string[] args)
    {
        if (ArgVar(args, YerelBayrak))
        {
            var not = args.FirstOrDefault(a => a.StartsWith("--not=", StringComparison.OrdinalIgnoreCase));
            CalismaYeri.Ayarla(true, ArgDeger(args, KaynakBayrak), not?.Substring(6));
            return false;
        }
        var exe = Environment.ProcessPath;
        if (string.IsNullOrEmpty(exe) || !AgYolu(exe)) return false;
        var kaynakKlasor = Path.GetDirectoryName(exe)!;
        try
        {
            if (!Etkin(kaynakKlasor)) { CalismaYeri.Ayarla(false, null, "yerel kopya kapalı"); return false; }
            var hedef = Path.Combine(HedefKlasor, Path.GetFileName(exe));
            string? not = null;
            using (var kilit = new Mutex(false, @"Local\Gorevlendirme.YerelKopya"))
            {
                var alindi = false;
                try { alindi = kilit.WaitOne(TimeSpan.FromSeconds(20)); } catch (AbandonedMutexException) { alindi = true; }
                try
                {
                    if (KopyaGerekli(exe, hedef))
                    {
                        try { AtomikKopyala(exe, hedef); }
                        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                        {
                            // Açık başka pencere yerel exe'yi kilitliyorsa eski kopya kullanılır; hiç kopya yoksa ağdan devam.
                            if (!File.Exists(hedef)) throw;
                            not = "yerel kopya güncellenemedi, önceki sürüm kullanılıyor";
                        }
                    }
                }
                finally { if (alindi) { try { kilit.ReleaseMutex(); } catch (ApplicationException) { } } }
            }
            var psi = new ProcessStartInfo(hedef) { UseShellExecute = false, WorkingDirectory = HedefKlasor };
            foreach (var a in YeniArgumanlar(args, kaynakKlasor)) psi.ArgumentList.Add(a);
            if (not is not null) psi.ArgumentList.Add("--not=" + not);
            Process.Start(psi);
            return true;
        }
        catch (Exception ex)
        {
            CalismaYeri.Ayarla(false, null, "yerel kopya kurulamadı: " + ex.Message);
            return false;
        }
    }
}
