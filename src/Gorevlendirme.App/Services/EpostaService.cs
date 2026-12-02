namespace Gorevlendirme;

/// <summary>
/// Otomatik e-posta (Dilim 48): bildirimlerden üretilen kuyruk, işlemi yapan kişinin bilgisayarında Outlook ile gönderilir.
/// Sunucu tarafı: gorev.eposta_kuyrugu (tetik tr_bildirim_eposta), sp_eposta_al / sp_eposta_sonuc. Yetki ve adres çözümü sunucudadır.
/// </summary>
public static class EpostaService
{
    public sealed record GonderimOzeti(int Gonderilen, int Hatali, bool Durduruldu, string? SonHata);

    public static async Task<object> OzetAsync(SqlService sql, bool yoneticiOlarakCalisiyor = false)
    {
        var r = (await sql.ProcAsync("gorev.sp_eposta_ozet")).First();
        return new
        {
            benimBekleyen = r["benim_bekleyen"], toplamBekleyen = r["toplam_bekleyen"], toplamHata = r["toplam_hata"],
            toplamAtlanan = r["toplam_atlanan"], toplamGonderilen = r["toplam_gonderilen"],
            genelAcik = r["genel_acik"], adresimVar = r["adresim_var"], yonetici = yoneticiOlarakCalisiyor,
        };
    }

    public static async Task<object> ListeAsync(SqlService sql, string? durum) =>
        (await sql.ProcAsync("gorev.sp_eposta_liste", ("@durum", string.IsNullOrWhiteSpace(durum) ? null : durum))).Select(r => new
        {
            id = r["id"], durum = r["durum"], deneme = r["deneme"], hata = r["hata"], alici = r["alici"], adres = r["alici_adres"],
            konu = r["konu"], olusturma = r["olusturma"], gonderim = r["gonderim"], gonderen = r["gonderen"],
        }).ToList();

    public static async Task<object> TurListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_eposta_tur_listele")).Select(r => new { tur = r["tur"], ad = r["ad"], acik = r["acik"] }).ToList();

    public static Task TurKaydetAsync(SqlService sql, string tur, bool acik) =>
        sql.ProcAsync("gorev.sp_eposta_tur_kaydet", ("@tur", tur), ("@acik", acik));

    public static Task GenelKaydetAsync(SqlService sql, bool acik) => sql.ProcAsync("gorev.sp_eposta_genel_kaydet", ("@acik", acik));

    public static async Task<int> UstlenAsync(SqlService sql) =>
        Convert.ToInt32((await sql.ProcAsync("gorev.sp_eposta_ustlen")).First()["adet"]);

    /// <summary>Bu bilgisayarın bekleyen postalarını gönderir (en çok 100). Outlook yok / yetki uyuşmazlığında kalanı denemeden durur.</summary>
    public static async Task<GonderimOzeti> BekleyenleriGonderAsync(SqlService sql, IPostaGonderici gonderici)
    {
        int ok = 0, hata = 0, turlar = 0;
        string? son = null;
        while (turlar++ < 5)
        {
            var kayitlar = await sql.ProcAsync("gorev.sp_eposta_al", ("@adet", 20));
            if (kayitlar.Count == 0) break;
            for (var i = 0; i < kayitlar.Count; i++)
            {
                var k = kayitlar[i];
                var id = Convert.ToInt32(k["id"]);
                var adres = Convert.ToString(k["alici_adres"]);
                PostaSonucu s;
                if (string.IsNullOrWhiteSpace(adres)) s = new PostaSonucu("E-posta adresi yok.");
                else s = await gonderici.GonderAsync(adres, Convert.ToString(k["konu"]) ?? "", Convert.ToString(k["govde"]) ?? "");
                await sql.ProcAsync("gorev.sp_eposta_sonuc", ("@id", id), ("@ok", s.Basarili), ("@hata", s.Hata));
                if (s.Basarili) { ok++; continue; }
                hata++; son = s.Hata;
                if (s.Kalici)
                {
                    for (var j = i + 1; j < kayitlar.Count; j++)
                        await sql.ProcAsync("gorev.sp_eposta_sonuc", ("@id", Convert.ToInt32(kayitlar[j]["id"])), ("@ok", false), ("@hata", s.Hata));
                    return new GonderimOzeti(ok, hata + (kayitlar.Count - i - 1), true, son);
                }
            }
            if (hata > 0) break;   // hatalı satırlar aynı turda yeniden denenmez (sonraki zamanlayıcı turunda)
        }
        return new GonderimOzeti(ok, hata, false, son);
    }
}
