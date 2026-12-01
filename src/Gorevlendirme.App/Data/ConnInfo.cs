namespace Gorevlendirme;

/// <summary>Bağlantı bilgisi. Yalnızca Windows kimliği kullanılır; parola/kullanıcı adı tutulmaz.
/// <c>ZamanAsimi</c>: SQL bağlantı (el sıkışma dahil) süresi, saniye; ortak dosyada <c>zamanAsimi</c> (Dilim 46).</summary>
public record ConnInfo(
    string Server, string Database, bool WindowsAuth,
    string User, string Password, bool Encrypt, bool Trust, int ZamanAsimi = ConnInfo.VarsayilanZamanAsimi)
{
    public const int VarsayilanZamanAsimi = 30;
    public const int EnAz = 5, EnCok = 300;

    /// <summary>0 ya da geçersiz → varsayılan; aksi hâlde 5–300 sn aralığına çekilir.</summary>
    public static int ZamanAsimiAyarla(int saniye) => saniye <= 0 ? VarsayilanZamanAsimi : Math.Clamp(saniye, EnAz, EnCok);
}
