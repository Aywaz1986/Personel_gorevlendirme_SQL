namespace Gorevlendirme;

/// <summary>Oturum boyunca komutların paylaştığı durum.</summary>
public class AppState
{
    public WebViewLocator.Result Runtime { get; }
    private SqlService? _sql;
    public SqlService? Sql { get => _sql; set { if (!ReferenceEquals(_sql, value)) { OturumAcildi = false; OturumKapandi = false; } _sql = value; } }
    /// <summary>Bu bağlantıda OTURUM_AC / kapanış olayı yazıldı mı (Denetim Merkezi, olay_log). Bağlantı değişince sıfırlanır.</summary>
    public bool OturumAcildi { get; set; }
    public bool OturumKapandi { get; set; }
    /// <summary>Sürüm kapısı engeli (eski exe / yeni şema). Doluysa kapı gerektiren komutlar çalışmaz.</summary>
    public string? Engel { get; set; }
    /// <summary>Son başarısız bağlantı denemesinin tanı metni (Dilim 46); "Tanı bilgisini kopyala" için.</summary>
    public string? SonTani { get; set; }

    public AppState(WebViewLocator.Result runtime) { Runtime = runtime; }

    public SqlService RequireSql =>
        Sql ?? throw new GorevException("baglanti", "Önce SQL Server'a bağlanın.");
}
