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

    public static async Task<object> IkameGeriAlAsync(SqlService sql, int talepId, string sicil, string zaman)
    {
        if (!DateTime.TryParse(zaman, System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var z))
            throw new GorevException("dogrulama", "İkame zamanı okunamadı.");
        var r = (await sql.ProcAsync("gorev.sp_ikame_geri_al", ("@talep_id", talepId), ("@sicil", sicil), ("@zaman", z))).FirstOrDefault();
        return new { tamam = true, geriAlinan = r?["geri_alinan"] };
    }

    // Kayıtlı adres listeleri (Dilim 82): kişiye özel.
    public static async Task<object> AdresListeleriAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_adres_listesi_listele")).Select(r => new { id = r["id"], ad = r["ad"], adresler = r["adresler"] }).ToList();

    public static async Task<object> AdresListeKaydetAsync(SqlService sql, string ad, string adresler)
    {
        MatrisPosta.Adresler(adresler, true);   // geçersiz adres kaydedilmez
        var r = (await sql.ProcAsync("gorev.sp_adres_listesi_kaydet", ("@ad", ad), ("@adresler", string.Join("; ", MatrisPosta.Adresler(adresler, true))))).First();
        return new { id = r["id"], ad = r["ad"], adresler = r["adresler"] };
    }

    public static async Task<object> AdresListeSilAsync(SqlService sql, int id)
    {
        await sql.ProcAsync("gorev.sp_adres_listesi_sil", ("@id", id));
        return new { tamam = true };
    }

    public static async Task<object> EpostaEksikListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_eposta_eksik_kisiler")).Select(r => new { sicil = r["sicil_no"], ad = r["ad"], bolum = r["bolum"], neden = r["neden"] }).ToList();

    public static async Task<object> EpostaMuafListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_eposta_muaf_listele")).Select(r => new { sicil = r["sicil_no"], ad = r["ad"], bolum = r["bolum"] }).ToList();

    public static async Task<object> EpostaMuafKaydetAsync(SqlService sql, IEnumerable<string> sicilListesi)
    {
        await sql.ProcAsync("gorev.sp_eposta_muaf_kaydet", ("@liste", System.Text.Json.JsonSerializer.Serialize(sicilListesi.Select(x => x.Trim()).Where(x => x.Length > 0).Distinct())));
        return new { tamam = true };
    }

    public static async Task<object> TemizlikAsync(SqlService sql, int ay, bool sadeceSay)
    {
        var r = (await sql.ProcAsync("gorev.sp_eski_kayit_temizle", ("@ay", ay), ("@sadece_say", sadeceSay))).First();
        return new { ay = r["ay"], sinirTarih = r["sinir_tarih"], epostaSilinecek = r["eposta_silinecek"], epostaSilinen = r["eposta_silinen"], epostaToplam = r["eposta_toplam"], gunlukToplam = r["gunluk_toplam"] };
    }
}
