namespace Gorevlendirme;

/// <summary>Yönetici araçları (Dilim 80): eksik kontenjan uyarısı, çıkarmayı geri alma, eski kayıt temizliği.</summary>
public static class YonetimService
{
    public static async Task<object> EksikKontenjanAsync(SqlService sql, int gun) =>
        (await sql.ProcAsync("gorev.sp_eksik_kontenjan_uyari", ("@gun", gun))).Select(r => new
        { talepId = r["talep_id"], kod = r["kod"], gorev = r["gorev_metni"], sorumlu = r["sorumlu"], ilkEksikTarih = r["ilk_eksik_tarih"], eksikKisiGun = r["eksik_kisi_gun"] }).ToList();

    public static async Task<object> PersonelTakvimAsync(SqlService sql, string sicil, int yil, int ay) =>
        (await sql.ProcAsync("gorev.sp_personel_takvim", ("@sicil", sicil), ("@yil", yil), ("@ay", ay))).Select(r => new
        { tarih = r["tarih"], zaman = r["zaman"], tur = r["tur"], etiket = r["etiket"], talepId = r["talep_id"] }).ToList();

    public static async Task<object> CikarmaGeriAlAsync(SqlService sql, int talepId, string sicil, string zaman)
    {
        if (!DateTime.TryParse(zaman, System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var z))
            throw new GorevException("dogrulama", "Çıkarma zamanı okunamadı.");
        await sql.ProcAsync("gorev.sp_atama_cikarma_geri_al", ("@talep_id", talepId), ("@sicil", sicil), ("@zaman", z));
        return new { tamam = true };
    }

    public static async Task<object> TemizlikAsync(SqlService sql, int ay, bool sadeceSay)
    {
        var r = (await sql.ProcAsync("gorev.sp_eski_kayit_temizle", ("@ay", ay), ("@sadece_say", sadeceSay))).First();
        return new { ay = r["ay"], sinirTarih = r["sinir_tarih"], epostaSilinecek = r["eposta_silinecek"], epostaSilinen = r["eposta_silinen"], epostaToplam = r["eposta_toplam"], gunlukToplam = r["gunluk_toplam"] };
    }
}
