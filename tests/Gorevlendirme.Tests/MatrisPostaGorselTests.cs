using System.Net;
using Gorevlendirme;
using Xunit;

namespace Gorevlendirme.Tests;

/// <summary>Dilim 96: e-posta tablosu Haftalık Özet ekranına benzer görsel biçimde (renkli kartlar, 7 gün sütunu).</summary>
public class MatrisPostaGorselTests
{
    private static readonly DateTime Pzt = new(2026, 11, 23);
    private const string Gorev = "[{\"tarih\":\"2026-11-23\",\"zaman\":\"TAM\",\"kod\":\"TLP-0001\",\"ana\":\"Ana Proje A\",\"faaliyet\":\"Saha ölçümü\",\"konum\":\"Ankara Gölbaşı\",\"saat\":\"08:00 - 17:00\",\"sorumlu\":\"Ali Veli\",\"sorumluGsm\":\"0532 111 11 11\"},"
        + "{\"tarih\":\"2026-11-25\",\"zaman\":\"OO\",\"kod\":\"TLP-0002\",\"ana\":\"Ana Proje B\",\"faaliyet\":\"Kurulum\",\"konum\":\"Salon\",\"saat\":\"\",\"sorumlu\":\"Ayşe\"}]";
    private const string Izin = "[{\"tarih\":\"2026-11-24\",\"zaman\":\"TAM\",\"tur\":\"IZIN\",\"durum\":\"ONAYLI\",\"kod\":\"IZN-1\"},{\"tarih\":\"2026-11-26\",\"zaman\":\"TAM\",\"tur\":\"RAPOR\",\"durum\":\"ONAYLI\",\"kod\":\"RPR-1\"}]";

    private static string Ham(IReadOnlyList<MatrisPosta.Tatil>? t = null, string? gorev = Gorev, string? izin = Izin) =>
        MatrisPosta.Gorsel(Pzt, new[] { new MatrisPosta.Kisi("Örnek Personel", "Teknik", gorev, izin) }, t ?? Array.Empty<MatrisPosta.Tatil>(), "Not <b>x</b>");
    // HtmlEncode Türkçe harfleri sayısal varlığa çevirir (Outlook doğru gösterir); testte okunur hâle getirilir.
    private static string Uret(IReadOnlyList<MatrisPosta.Tatil>? t = null, string? gorev = Gorev, string? izin = Izin) => WebUtility.HtmlDecode(Ham(t, gorev, izin));

    [Fact]
    public void Baslik_gun_sutunlari_ve_personel_gorunur()
    {
        var h = Uret();
        Assert.Contains("23.11.2026 – 29.11.2026", h);
        foreach (var g in new[] { "PZT", "SAL", "ÇAR", "PER", "CUM", "CMT", "PAZ" }) Assert.Contains(g, h);
        Assert.Contains("Örnek Personel", h); Assert.Contains("Teknik", h);
        Assert.Contains("&lt;b&gt;x", Ham());   // not kaçışlanır (ham çıktıda)
    }

    [Fact]
    public void Gorev_karti_ana_proje_yerleske_talep_no_ve_sorumluyu_gosterir()
    {
        var h = Uret();
        Assert.Contains("Ana Proje A", h); Assert.Contains("📍 Ankara Gölbaşı", h); Assert.Contains("TLP-0001", h);
        Assert.Contains("👤 Ali Veli • 0532 111 11 11", h); Assert.Contains("#2563eb", h);
    }

    [Fact]
    public void Yarim_gun_gorev_onekli_diger_yarisi_musait_olur()
    {
        var h = Uret();
        Assert.Contains("ÖÖ ·", h); Assert.Contains("ÖS ·", h); Assert.Contains("● Müsait", h);
    }

    [Fact]
    public void Izin_ve_rapor_renkli_kart_olur_hafta_sonu_bos_cizgi()
    {
        var h = Uret();
        Assert.Contains("#d97706", h); Assert.Contains(">İzin<", h);
        Assert.Contains("#dc2626", h); Assert.Contains(">Rapor<", h);
        Assert.Contains("—", h);
    }

    [Fact]
    public void Tatil_musait_yerine_tatil_karti_gosterir()
    {
        var h = Uret(new[] { new MatrisPosta.Tatil(new DateTime(2026, 11, 27), new DateTime(2026, 11, 27), "TAM", "Örnek Tatil") }, gorev: null, izin: null);
        Assert.Contains("Örnek Tatil", h); Assert.Contains("#7c3aed", h);
    }

    [Fact]
    public void Personel_yoksa_bilgi_metni_verir() =>
        Assert.Contains("gösterilecek personel yok", MatrisPosta.Gorsel(Pzt, Array.Empty<MatrisPosta.Kisi>(), Array.Empty<MatrisPosta.Tatil>()));

    [Fact]
    public void Gorev_listesi_talep_basina_tek_satir_gun_ve_personeli_birlestirir()
    {
        var kisiler = new[]
        {
            new MatrisPosta.Kisi("Ali Veli", "Teknik", Gorev, null),
            new MatrisPosta.Kisi("Ayşe Kaya", "Teknik", "[{\"tarih\":\"2026-11-23\",\"zaman\":\"TAM\",\"kod\":\"TLP-0001\",\"ana\":\"Ana Proje A\",\"faaliyet\":\"Saha ölçümü\",\"konum\":\"Ankara Gölbaşı\",\"saat\":\"08:00 - 17:00\",\"sorumlu\":\"Ali Veli\"},{\"tarih\":\"2026-11-24\",\"zaman\":\"TAM\",\"kod\":\"TLP-0001\",\"ana\":\"Ana Proje A\"}]", null)
        };
        var (html, n) = MatrisPosta.GorevListesi(Pzt, kisiler);
        var h = WebUtility.HtmlDecode(html);
        Assert.Equal(2, n);   // TLP-0001 (iki kişi) ve TLP-0002
        Assert.Contains("Haftanın Görev Listesi (2 görev)", h);
        Assert.Contains("Pzt 23.11", h); Assert.Contains("Sal 24.11", h); Assert.Contains("Çar 25.11 (ÖÖ)", h);
        Assert.Contains("Ali Veli", h); Assert.Contains("Ayşe Kaya", h);
        Assert.Equal(1, System.Text.RegularExpressions.Regex.Matches(h, "TLP-0001").Count);
    }

    [Fact]
    public void Gorev_listesi_baslikli_kullanimda_hafta_basligi_ve_not_yazar()
    {
        var (html, _) = MatrisPosta.GorevListesi(Pzt, new[] { new MatrisPosta.Kisi("A", "", Gorev, null) }, "Merhaba", baslik: true);
        var h = WebUtility.HtmlDecode(html);
        Assert.Contains("Haftalık Görev Listesi — 23.11.2026 – 29.11.2026", h); Assert.Contains("Merhaba", h);
    }

    [Fact]
    public void Gorev_yoksa_bilgi_metni_verir()
    {
        var (html, n) = MatrisPosta.GorevListesi(Pzt, new[] { new MatrisPosta.Kisi("A", "", null, null) });
        Assert.Equal(0, n); Assert.Contains("görev yok", html);
    }
}
