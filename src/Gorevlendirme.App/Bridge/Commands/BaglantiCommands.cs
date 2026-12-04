namespace Gorevlendirme;

public static class BaglantiCommands
{
    public static void Register(CommandRegistry r)
    {
        // Kayıtlı bağlantı (ortak dosya, yoksa kullanıcıya özel) varsa bağlanır; yoksa arayüz formu gösterir.
        r.Register("baglantiDene", async (st, a) =>
        {
            var (c, kaynak) = SharedConnection.LoadKaynakli();
            if (c is null) { c = ConnectionStore.Load(); kaynak = c is null ? null : "yerel"; }
            if (c is null) return new { kayit = false };
            return (object?)await BaglanAsync(st, c, kaydet: false, kaynak);
        });

        // Son başarısız bağlantının tanı metni (Dilim 46): bağlantı yokken de çağrılır; parola içermez.
        r.Register("baglantiTani", (st, a) =>
            Task.FromResult<object?>(new { metin = st.SonTani ?? "", calismaYeri = CalismaYeri.Ozet() }));

        // Bağlantı yokken de çağrılır: kayıt var mı, hangi kaynaktan, yüzen pencerenin kurum varsayılan konumu. Sunucu adı DÖNMEZ.
        r.Register("baglantiBilgi", (st, a) =>
        {
            var (c, kaynak) = SharedConnection.LoadKaynakli();
            if (c is null) { c = ConnectionStore.Load(); kaynak = c is null ? null : "yerel"; }
            return Task.FromResult<object?>(new { kayit = c is not null, kaynak });
        });

        // Yönetici: bu bilgisayarın (exe klasörünün) varsayılan bağlantısı. Yalnızca etkin Yönetici yazabilir.
        r.Register("varsayilanBaglantiYaz", async (st, a) =>
        {
            await YoneticiAsync(st);
            var server = Args.S(a, "server").Trim(); var db = Args.S(a, "database").Trim();
            var hata = SharedConnection.Dogrula(server, db);
            if (hata is not null) throw new GorevException("dogrulama", hata);
            try { SharedConnection.Write(SharedConnection.DefaultPath, server, db, Args.B(a, "encrypt", true), Args.B(a, "trust")); }
            catch (Exception ex) when (ex is UnauthorizedAccessException or IOException)
            { throw new GorevException("dosya", "Varsayılan bağlantı dosyası yazılamadı (" + SharedConnection.DefaultPath + "): " + ex.Message); }
            return (object?)new { tamam = true, yol = SharedConnection.DefaultPath };
        }, kapiGerekli: true);

        r.Register("varsayilanBaglantiSil", async (st, a) =>
        {
            await YoneticiAsync(st);
            try { return (object?)new { tamam = true, silindi = SharedConnection.Delete(SharedConnection.DefaultPath) }; }
            catch (Exception ex) when (ex is UnauthorizedAccessException or IOException)
            { throw new GorevException("dosya", "Varsayılan bağlantı dosyası silinemedi: " + ex.Message); }
        }, kapiGerekli: true);

        r.Register("varsayilanBaglantiDurum", async (st, a) =>
        {
            await YoneticiAsync(st);
            var o = SharedConnection.Read(SharedConnection.DefaultPath);
            return (object?)new { mevcut = o is not null, yol = SharedConnection.DefaultPath, sunucu = o?.Server, veritabani = o?.Database,
                ozlukDosyasi = SharedConnection.Read(SharedConnection.OzlukPath) is not null };
        }, kapiGerekli: true);

        // Arayüz ayarları veritabanında (Dilim 56): bağlantı kutusu konumu ve logo/filigran tüm kullanıcılar için ortak.
        r.Register("arayuzAyar", async (st, a) => await ArayuzAyarService.OkuAsync(st.RequireSql), kapiGerekli: true);
        r.Register("pencereKonumYaz", async (st, a) =>
        {
            await YoneticiAsync(st);
            if (Args.B(a, "sil")) { await ArayuzAyarService.YazAsync(st.RequireSql, "pencere", null); return (object?)new { tamam = true }; }
            var json = ArayuzAyarService.KonumJson(Args.I(a, "x"), Args.I(a, "y"), Args.I(a, "w"), Args.I(a, "h"));
            await ArayuzAyarService.YazAsync(st.RequireSql, "pencere", json);
            return (object?)new { tamam = true };
        }, kapiGerekli: true);
        r.Register("logoYaz", async (st, a) =>
        {
            await YoneticiAsync(st);
            if (Args.B(a, "sil")) { await ArayuzAyarService.YazAsync(st.RequireSql, "logo", null); return (object?)new { tamam = true }; }
            var json = ArayuzAyarService.LogoJson(Args.S(a, "img"), Args.B(a, "ust", true), Args.B(a, "filigran", true), Args.I(a, "opak"), Args.I(a, "boyut"));
            await ArayuzAyarService.YazAsync(st.RequireSql, "logo", json);
            return (object?)new { tamam = true };
        }, kapiGerekli: true);

        r.Register("baglan", async (st, a) =>
        {
            var server = Args.S(a, "server").Trim();
            var db = Args.S(a, "database").Trim();
            var dh = SharedConnection.Dogrula(server, db);
            if (dh is not null) throw new GorevException("dogrulama", dh);
            var c = new ConnInfo(server, db, true, "", "", Args.B(a, "encrypt", true), Args.B(a, "trust"));
            return (object?)await BaglanAsync(st, c, Args.B(a, "kaydet", true), "form");
        });

        r.Register("baglantiKapat", (st, a) =>
        {
            st.Sql = null; st.Engel = null;
            return Task.FromResult<object?>(new { tamam = true });
        });

        r.Register("baglantiUnut", (st, a) =>
        {
            ConnectionStore.Clear();
            st.Sql = null; st.Engel = null;
            return Task.FromResult<object?>(new { tamam = true });
        });
    }

    private static async Task YoneticiAsync(AppState st)
    {
        var k = await KimlikService.BenAsync(st.RequireSql);
        if (!k.Kayitli || !k.Yonetici) throw new GorevException("yetki", "Bu işlem yalnızca Merkez Yönetici içindir.");
    }

    private static async Task<object> BaglanAsync(AppState st, ConnInfo c, bool kaydet, string? kaynak)
    {
        var sql = new SqlService(c);
        object info;
        var sw = System.Diagnostics.Stopwatch.StartNew();
        try { info = await sql.InfoAsync(); }
        catch (Exception ex)
        {
            st.SonTani = BaglantiTani.Olustur(ex, c, kaynak, sw.Elapsed);
            throw new GorevException("baglanti", "Bağlanılamadı: " + ex.Message);
        }
        st.SonTani = null;
        st.Sql = sql;
        if (kaydet) ConnectionStore.Save(c);
        return new { kayit = true, bagli = true, kaynak, info, sunucu = c.Server, veritabani = c.Database };
    }
}
