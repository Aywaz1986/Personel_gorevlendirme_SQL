-- Dilim 67 (047): (1) Haftalık Özet'te Görevi Yönet düğmesi görevin güncel Proje Sorumlusuna (sorumlu devrinden sonra da) görünür: sp_matris_hafta hücrelerine yonetilebilir bayrağı;
-- (2) GOREV_ERTELENDI bildirimi merkezi e-posta şablonuna (olay 20, Ayarlar › E-posta'dan düzenlenir) bağlanır. dbo'ya dokunmaz. Sunucuda SINANMADI (CI sql-test sınar).
INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
 (20, N'Görev ertelendi (başka tarihe taşındı)', N'Talebin proje sorumlusu ve atanan personel', N'HASC Görevlendirme - Görev Ertelendi ({talep_no} - {proje_adi})',
  N'DURUM: GÖREV ERTELENDİ' + NCHAR(10) + N'' + NCHAR(10) + N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'{talep_no} numaralı görev başka bir tarihe taşınmıştır (ertelenmiştir). Görevin yeni tarihleri aşağıda yer almaktadır; atamalar yeni tarihe birlikte taşınmıştır. Yeni tarihte çakışması olan personelin ataması kaldırılmış olabilir.' + NCHAR(10) + N'' + NCHAR(10) + N'📇 Talep No: {talep_no}' + NCHAR(10) + N'📍 Konum: {konum}' + NCHAR(10) + N'🕣 Saat: {saat}' + NCHAR(10) + N'📅 Tarih: {tarih_araligi}' + NCHAR(10) + N'📑 Proje: {proje_adi}' + NCHAR(10) + N'📡 Faaliyet: {faaliyet}' + NCHAR(10) + N'🙋‍♀️ Saha Personeli: {saha_personeli}' + NCHAR(10) + N'👷 Proje Sorumlusu: {sorumlu}' + NCHAR(10) + N'📌 Erteleme Nedeni / Bilgi: {mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'🔗 [Görevi İncele]({uygulama_linki})',
  N'HASC Görevlendirme - Görev Ertelendi ({talep_no} - {proje_adi})',
  N'DURUM: GÖREV ERTELENDİ' + NCHAR(10) + N'' + NCHAR(10) + N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'{talep_no} numaralı görev başka bir tarihe taşınmıştır (ertelenmiştir). Görevin yeni tarihleri aşağıda yer almaktadır; atamalar yeni tarihe birlikte taşınmıştır. Yeni tarihte çakışması olan personelin ataması kaldırılmış olabilir.' + NCHAR(10) + N'' + NCHAR(10) + N'📇 Talep No: {talep_no}' + NCHAR(10) + N'📍 Konum: {konum}' + NCHAR(10) + N'🕣 Saat: {saat}' + NCHAR(10) + N'📅 Tarih: {tarih_araligi}' + NCHAR(10) + N'📑 Proje: {proje_adi}' + NCHAR(10) + N'📡 Faaliyet: {faaliyet}' + NCHAR(10) + N'🙋‍♀️ Saha Personeli: {saha_personeli}' + NCHAR(10) + N'👷 Proje Sorumlusu: {sorumlu}' + NCHAR(10) + N'📌 Erteleme Nedeni / Bilgi: {mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'🔗 [Görevi İncele]({uygulama_linki})', 1, 0);
INSERT INTO gorev.eposta_tur_ayar (tur, ad, acik, olay_no) VALUES ('GOREV_ERTELENDI', N'Görev ertelendi (başka tarihe taşındı)', 1, 20);
GO

CREATE OR ALTER PROCEDURE gorev.sp_matris_hafta
    @bas DATE,
    @bolum NVARCHAR(500) = NULL,
    @ana NVARCHAR(200) = NULL,
    @q NVARCHAR(100) = NULL,
    @sadece_gorevli BIT = 1,
    @konum NVARCHAR(200) = NULL,
    @sadece_musait BIT = 0,
    @sadece_saha BIT = 0
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bas IS NULL THROW 50024, N'Hafta başlangıcı gerekli.', 1;
    SET @bas = gorev.fn_hafta_basi(@bas);
    DECLARE @bit DATE = DATEADD(DAY, 6, @bas);
    SET @bolum = NULLIF(LTRIM(RTRIM(ISNULL(@bolum, N''))), N'');
    SET @ana = NULLIF(LTRIM(RTRIM(ISNULL(@ana, N''))), N'');
    SET @konum = NULLIF(LTRIM(RTRIM(ISNULL(@konum, N''))), N'');
    SET @q = LTRIM(RTRIM(ISNULL(@q, N'')));
    -- İletişim numaraları yalnız Yönetici ve Proje Sorumlusuna açılır.
    DECLARE @tel BIT = CASE WHEN gorev.fn_yonetici_mi() = 1 OR gorev.fn_sorumlu_mu() = 1 THEN 1 ELSE 0 END;

    CREATE TABLE #h (
        sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL,
        talep_id INT NOT NULL, kod NVARCHAR(20) COLLATE DATABASE_DEFAULT NULL, ana NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL, alt NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
        faaliyet NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL, konum NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
        saat NVARCHAR(20) COLLATE DATABASE_DEFAULT NULL, sorumlu NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL, sorumlu_gsm NVARCHAR(50) COLLATE DATABASE_DEFAULT NULL, vekil NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL, yonetilebilir BIT NOT NULL DEFAULT 0);
    INSERT #h (sicil_no, tarih, zaman, talep_id, kod, ana, alt, faaliyet, konum, saat, sorumlu, sorumlu_gsm, vekil, yonetilebilir)
    SELECT a.sicil_no, a.tarih, a.zaman_dilimi, t.id, t.kod, h1.ad, h2.ad, h3.ad, h4.ad,
           CONVERT(CHAR(5), t.saat_baslangic, 108) + N' - ' + CONVERT(CHAR(5), t.saat_bitis, 108), s.adi_soyadi, CASE WHEN @tel = 1 THEN s.gsm_no END,
           CASE WHEN @tel = 1 THEN gorev.fn_talep_vekil_adi(t.acan_hesap, t.sorumlu_sicil_no, t.kaynak) END,
           CASE WHEN gorev.fn_yonetici_mi() = 1 OR t.sorumlu_sicil_no = ISNULL(gorev.fn_ben_sicil(), N'?') OR t.acan_hesap = ORIGINAL_LOGIN() THEN 1 ELSE 0 END
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel s ON s.sicil_no = t.sorumlu_sicil_no
    JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND (@ana IS NULL OR h1.ad = @ana) AND (@konum IS NULL OR h4.ad = @konum);

    CREATE TABLE #i (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL,
                     tur VARCHAR(5) COLLATE DATABASE_DEFAULT NOT NULL, durum VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL, kod NVARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT #i (sicil_no, tarih, zaman, tur, durum, kod)
    SELECT t.sicil_no, g.tarih, g.zaman_dilimi, 'IZIN', g.durum, t.kod
    FROM gorev.izin_gunleri g JOIN gorev.izin_talepleri t ON t.id = g.izin_id WHERE g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @bas AND @bit;
    INSERT #i (sicil_no, tarih, zaman, tur, durum, kod)
    SELECT r.sicil_no, DATEADD(DAY, n.n, @bas), 'TAM', 'RAPOR', 'ONAYLI', r.kod
    FROM gorev.raporlar r CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6)) n(n)
    WHERE r.durum = 'AKTIF' AND DATEADD(DAY, n.n, @bas) BETWEEN r.ilk_tarih AND r.son_tarih;

    SELECT TOP (1000) p.sicil_no, p.adi_soyadi, p.bolum, CASE WHEN @tel = 1 THEN p.gsm_no END AS gsm,
        (SELECT CONVERT(CHAR(10), c.tarih, 23) AS tarih, c.zaman, c.talep_id AS talepId, c.kod, c.ana, c.alt, c.faaliyet, c.konum, c.saat, c.sorumlu, c.sorumlu_gsm AS sorumluGsm, c.vekil AS vekilAdi, c.yonetilebilir
         FROM #h c WHERE c.sicil_no = p.sicil_no ORDER BY c.tarih, c.zaman FOR JSON PATH) AS hucreler_json,
        (SELECT CONVERT(CHAR(10), c.tarih, 23) AS tarih, c.zaman, c.tur, c.durum, c.kod
         FROM #i c WHERE c.sicil_no = p.sicil_no ORDER BY c.tarih, c.zaman FOR JSON PATH) AS izinler_json
    FROM gorev.personel p
    WHERE (p.aktif = 1 OR EXISTS (SELECT 1 FROM #h c WHERE c.sicil_no = p.sicil_no) OR EXISTS (SELECT 1 FROM #i c WHERE c.sicil_no = p.sicil_no))
      AND (@bolum IS NULL OR p.bolum = @bolum)
      AND (LEN(@q) = 0 OR CHARINDEX(@q, p.adi_soyadi) > 0)
      AND (@sadece_saha = 0 OR p.sicil_no IN (SELECT k.sicil_no FROM gorev.fn_rol_kisileri(N'SAHA') k))
      AND (CASE WHEN @sadece_musait = 1 THEN
              CASE WHEN p.aktif = 1 AND @ana IS NULL AND @konum IS NULL AND EXISTS (
                  SELECT 1 FROM (VALUES (0),(1),(2),(3),(4)) g(n) CROSS JOIN (VALUES ('OO'),('OS')) z(zm)
                  WHERE NOT EXISTS (SELECT 1 FROM #h c WHERE c.sicil_no = p.sicil_no AND c.tarih = DATEADD(DAY, g.n, @bas) AND (c.zaman = 'TAM' OR c.zaman = z.zm))
                    AND NOT EXISTS (SELECT 1 FROM #i c WHERE c.sicil_no = p.sicil_no AND c.tarih = DATEADD(DAY, g.n, @bas) AND (c.zaman = 'TAM' OR c.zaman = z.zm))
              ) THEN 1 ELSE 0 END
            WHEN (@sadece_gorevli = 0 AND @ana IS NULL AND @konum IS NULL) OR EXISTS (SELECT 1 FROM #h c WHERE c.sicil_no = p.sicil_no)
                 OR (@ana IS NULL AND @konum IS NULL AND EXISTS (SELECT 1 FROM #i c WHERE c.sicil_no = p.sicil_no)) THEN 1 ELSE 0 END) = 1
    ORDER BY p.adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'47', N'Dilim 67: olay 20 Görev ertelendi, sp_matris_hafta yonetilebilir');
GO
