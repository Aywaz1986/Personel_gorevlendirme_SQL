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
            id = r["id"], durum = r["durum"], deneme = r["deneme"], hata = r["hata"], alici = r["alici"], adres = r["alici_adres"], cc = r["cc"], olay = r["olay_no"],
            konu = r["konu"], olusturma = r["olusturma"], gonderim = r["gonderim"], gonderen = r["gonderen"],
        }).ToList();

    public static async Task<object> TurListeAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_eposta_tur_listele")).Select(r => new { tur = r["tur"], ad = r["ad"], acik = r["acik"], olay = r["olay_no"] }).ToList();

    public static Task TurKaydetAsync(SqlService sql, string tur, bool acik) =>
        sql.ProcAsync("gorev.sp_eposta_tur_kaydet", ("@tur", tur), ("@acik", acik));

    /// <summary>Kişinin kendi gönderdiği postalar (son 48 saat): Gönderim takibi ekranı.</summary>
    public static async Task<object> BenimAsync(SqlService sql) =>
        (await sql.ProcAsync("gorev.sp_eposta_benim")).Select(r => new
        {
            id = r["id"], durum = r["durum"], deneme = r["deneme"], hata = r["hata"], alici = r["alici"], adres = r["adres"], cc = r["cc"],
            olay = r["olay_no"], konu = r["konu"], olusturma = r["olusturma"], gonderim = r["gonderim"], bekleSn = r["bekle_sn"],
        }).ToList();

    /// <summary>Kişinin hatalı postalarını yeniden sıraya alır (id yoksa hepsi). Yalnız kendi satırları.</summary>
    public static Task TekrarAsync(SqlService sql, int? id) => sql.ProcAsync("gorev.sp_eposta_tekrar", ("@id", id));

    public static async Task<object> OlayListeAsync(SqlService sql)
    {
        var cc = (await sql.ProcAsync("gorev.sp_eposta_cc_listele")).ToList();
        var ek = (await sql.ProcAsync("gorev.sp_eposta_alici_listele")).ToList();
        return (await sql.ProcAsync("gorev.sp_eposta_olay_listele")).Select(r => new
        {
            olay = r["olay_no"], baslik = r["baslik"], alici = r["alici_kurali"], konu = r["konu_sablon"], govde = r["govde_sablon"],
            konuVarsayilan = r["konu_varsayilan"], govdeVarsayilan = r["govde_varsayilan"], acik = r["acik"], zorunlu = r["zorunlu"],
            degistirilmis = r["degistirilmis"], turler = r["turler"], standartAlici = Convert.ToBoolean(r["standart_alici"]),
            ekAlici = ek.Where(c => Convert.ToInt32(c["olay_no"]) == Convert.ToInt32(r["olay_no"]))
                   .Select(c => new { tip = c["tip"], sicilNo = c["sicil_no"], ad = c["adi_soyadi"], eposta = c["eposta"] }).ToList(),
            cc = cc.Where(c => Convert.ToInt32(c["olay_no"]) == Convert.ToInt32(r["olay_no"]))
                   .Select(c => new { tip = c["tip"], sicilNo = c["sicil_no"], ad = c["adi_soyadi"], eposta = c["eposta"] }).ToList(),
        }).ToList();
    }

    public static Task OlayKaydetAsync(SqlService sql, int olay, string konu, string govde) =>
        sql.ProcAsync("gorev.sp_eposta_olay_kaydet", ("@olay_no", olay), ("@konu", konu), ("@govde", govde));

    public static Task OlaySifirlaAsync(SqlService sql, int olay) => sql.ProcAsync("gorev.sp_eposta_olay_sifirla", ("@olay_no", olay));

    public static Task OlayAcAsync(SqlService sql, int? olay, bool acik) => sql.ProcAsync("gorev.sp_eposta_olay_ac", ("@olay_no", olay), ("@acik", acik));

    /// <summary>CC listesi: [{tip, sicilNo}] JSON metni.</summary>
    public static Task CcKaydetAsync(SqlService sql, int olay, string listeJson) =>
        sql.ProcAsync("gorev.sp_eposta_cc_kaydet", ("@olay_no", olay), ("@liste", listeJson));

    /// <summary>Ek alıcı (Kime) listesi: [{tip, sicilNo}] JSON metni; standart=false ise standart alıcı kapatılır (Dilim 72).</summary>
    public static Task AliciKaydetAsync(SqlService sql, int olay, string listeJson, bool standart) =>
        sql.ProcAsync("gorev.sp_eposta_alici_kaydet", ("@olay_no", olay), ("@liste", listeJson), ("@standart", standart));

    public static Task GenelKaydetAsync(SqlService sql, bool acik) => sql.ProcAsync("gorev.sp_eposta_genel_kaydet", ("@acik", acik));

    /// <summary>Tüm postaların "Uygulama Bağlantısı" satırında kullanılan tek merkez bağlantı (Dilim 59). Yalnız Yönetici.</summary>
    public static async Task<string> KisayolOkuAsync(SqlService sql) =>
        Convert.ToString((await sql.ProcAsync("gorev.sp_eposta_kisayol_oku")).First()["deger"]) ?? "";

    public static Task KisayolKaydetAsync(SqlService sql, string? deger) => sql.ProcAsync("gorev.sp_eposta_kisayol_kaydet", ("@deger", PostaBicim.Temizle(deger)));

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
                else s = await gonderici.GonderAsync(adres, Convert.ToString(k["konu"]) ?? "", Convert.ToString(k["govde"]) ?? "", Convert.ToString(k["cc"]));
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
