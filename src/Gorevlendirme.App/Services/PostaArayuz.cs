namespace Gorevlendirme;

/// <summary>Posta gönderen taraf (sınama için taklit edilebilir). Başarıda null, hatada kullanıcıya gösterilecek metin döner.</summary>
public interface IPostaGonderici
{
    Task<PostaSonucu> GonderAsync(string adres, string konu, string govde, string? cc = null);
}

/// <summary>Sonuç: Hata null ise gönderildi. Kalici=true ise (Outlook yok / yetki uyuşmazlığı) kalan postalar denenmez.</summary>
public sealed record PostaSonucu(string? Hata, bool Kalici = false)
{
    public bool Basarili => Hata is null;
    public static PostaSonucu Tamam { get; } = new PostaSonucu((string?)null);
}
