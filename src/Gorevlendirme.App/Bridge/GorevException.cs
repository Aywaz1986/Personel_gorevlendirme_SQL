namespace Gorevlendirme;

/// <summary>Arayüze kodlu hata döndürmek için. Kodlar: komut, baglanti, yetki, cakisma, surum, dogrulama, hata.</summary>
public class GorevException : Exception
{
    public string Code { get; }
    /// <summary>Sunucunun özel hata numarası (50023, 50024, 50030, 50031 …); yoksa 0. Denetim olayı bundan türetilir.</summary>
    public int Numara { get; }
    public GorevException(string code, string message, int numara = 0) : base(message) { Code = code; Numara = numara; }
}
