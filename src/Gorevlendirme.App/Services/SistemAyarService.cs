namespace Gorevlendirme;

/// <summary>Sistem ayarları (Dilim 79; yalnız Yönetici): asgari uygulama sürümü ve atama ufku.</summary>
public static class SistemAyarService
{
    public static async Task<object> ListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_sistem_ayar_listele")).Select(r => new
        { anahtar = r["anahtar"], deger = r["deger"], aciklama = r["aciklama"], guncelleme = r["guncelleme"] }).ToList();

    /// <summary>Asgari sürüm, çalışan exe sürümünden büyük olamaz (kendi kendini kilitleme koruması).</summary>
    public static bool KendiniKilitler(string anahtar, string? deger, string uygulamaSurumu) =>
        anahtar == "MIN_UYGULAMA_SURUMU" && Version.TryParse(deger?.Trim(), out var min) && Version.TryParse(uygulamaSurumu.Split('-', '+')[0], out var uyg) && min > uyg;

    public static async Task<object> KaydetAsync(SqlService sql, string anahtar, string? deger)
    {
        if (KendiniKilitler(anahtar, deger, AppInfo.Version))
            throw new GorevException("dogrulama", $"Asgari sürüm bu uygulamanın sürümünden ({AppInfo.Version}) büyük olamaz; yoksa siz de bağlanamazsınız.");
        await sql.ProcAsync("gorev.sp_sistem_ayar_kaydet", ("@anahtar", anahtar), ("@deger", deger ?? ""));
        return new { tamam = true };
    }
}
