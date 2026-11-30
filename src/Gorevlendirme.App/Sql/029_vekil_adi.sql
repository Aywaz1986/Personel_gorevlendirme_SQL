-- 029: Vekâleten talepte "Talep Eden" bilgisi (Dilim 45). Talebi açan hesap (acan_hesap) talep sahibinden (Proje Sorumlusu) farklıysa,
-- sorumlunun telefonunun yanında açan kişinin adı gösterilsin diye sp_talep_iletisim ve sp_matris_hafta vekil_adi/vekilAdi döndürür.
-- Eski araçtan aktarılan talepler (kaynak ESKI_ARAC) vekâleten sayılmaz. Yalnız gorev nesneleri; dbo'ya dokunmaz. SINANMADI (CI'da SQL testi çalışır).
CREATE OR ALTER FUNCTION gorev.fn_hesap_sicil (@hesap NVARCHAR(256))
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @sicil NVARCHAR(50) = (
        SELECT TOP (1) i.sicil_no FROM gorev.kullanici_yetki_istisna i
        WHERE i.aktif = 1 AND gorev.fn_hesap_eslesir(i.hesap, @hesap) = 1 ORDER BY i.id);
    IF @sicil IS NOT NULL RETURN @sicil;
    RETURN (SELECT TOP (1) p.sicil_no FROM gorev.personel p
            WHERE p.aktif = 1 AND gorev.fn_hesap_eslesir(p.kullanici_adi, @hesap) = 1 ORDER BY p.id);
END;
GO

-- Açan kişi talep sahibi değilse (vekâleten) açanın adı; değilse NULL. Kadroda eşleşmeyen hesap (ör. yalnız yönetici istisnası) hesap adıyla gösterilir.
CREATE OR ALTER FUNCTION gorev.fn_talep_vekil_adi (@acan_hesap NVARCHAR(256), @sorumlu_sicil NVARCHAR(50), @kaynak NVARCHAR(20))
RETURNS NVARCHAR(200)
AS
BEGIN
    IF ISNULL(@kaynak, N'') = N'ESKI_ARAC' OR @acan_hesap IS NULL RETURN NULL;
    DECLARE @s NVARCHAR(50) = gorev.fn_hesap_sicil(@acan_hesap);
    IF @s IS NOT NULL AND @s = @sorumlu_sicil RETURN NULL;
    RETURN COALESCE((SELECT TOP (1) p.adi_soyadi FROM gorev.personel p WHERE p.sicil_no = @s), @acan_hesap);
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_talep_iletisim
    @talep_id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    DECLARE @ben NVARCHAR(50) = gorev.fn_ben_sicil(), @yon BIT = gorev.fn_yonetici_mi();
    DECLARE @sorumlu NVARCHAR(50) = (SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = @talep_id);
    IF @sorumlu IS NULL THROW 50024, N'Talep bulunamadı.', 1;
    DECLARE @sahip BIT = CASE WHEN @ben = @sorumlu THEN 1 ELSE 0 END;
    DECLARE @atanan BIT = CASE WHEN @ben IS NOT NULL AND EXISTS (SELECT 1 FROM gorev.atamalar WHERE talep_id = @talep_id AND sicil_no = @ben AND durum = 'AKTIF') THEN 1 ELSE 0 END;
    IF @yon = 0 AND @sahip = 0 AND @atanan = 0 THROW 50023, N'Bu talebin bilgilerini görme yetkiniz yok.', 1;
    DECLARE @atamali BIT = CASE WHEN EXISTS (SELECT 1 FROM gorev.atamalar WHERE talep_id = @talep_id AND durum = 'AKTIF') THEN 1 ELSE 0 END;
    SELECT t.id AS talep_id, t.kod, t.nitelik AS saha_notu, s.adi_soyadi AS sorumlu_adi, s.gsm_no AS sorumlu_gsm, gorev.fn_talep_vekil_adi(t.acan_hesap, t.sorumlu_sicil_no, t.kaynak) AS vekil_adi,
           CASE WHEN @atamali = 1 AND (@yon = 1 OR @sahip = 1) THEN
                (SELECT x.sicil_no AS sicil, x.adi_soyadi AS ad, x.gsm_no AS gsm, x.bolum
                 FROM gorev.personel x WHERE x.sicil_no IN (SELECT a.sicil_no FROM gorev.atamalar a WHERE a.talep_id = @talep_id AND a.durum = 'AKTIF')
                 ORDER BY x.adi_soyadi FOR JSON PATH) END AS atananlar_json
    FROM gorev.talepler t JOIN gorev.personel s ON s.sicil_no = t.sorumlu_sicil_no
    WHERE t.id = @talep_id;
END;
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
        saat NVARCHAR(20) COLLATE DATABASE_DEFAULT NULL, sorumlu NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL, sorumlu_gsm NVARCHAR(50) COLLATE DATABASE_DEFAULT NULL, vekil NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL);
    INSERT #h (sicil_no, tarih, zaman, talep_id, kod, ana, alt, faaliyet, konum, saat, sorumlu, sorumlu_gsm, vekil)
    SELECT a.sicil_no, a.tarih, a.zaman_dilimi, t.id, t.kod, h1.ad, h2.ad, h3.ad, h4.ad,
           CONVERT(CHAR(5), t.saat_baslangic, 108) + N' - ' + CONVERT(CHAR(5), t.saat_bitis, 108), s.adi_soyadi, CASE WHEN @tel = 1 THEN s.gsm_no END,
           CASE WHEN @tel = 1 THEN gorev.fn_talep_vekil_adi(t.acan_hesap, t.sorumlu_sicil_no, t.kaynak) END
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
        (SELECT CONVERT(CHAR(10), c.tarih, 23) AS tarih, c.zaman, c.talep_id AS talepId, c.kod, c.ana, c.alt, c.faaliyet, c.konum, c.saat, c.sorumlu, c.sorumlu_gsm AS sorumluGsm, c.vekil AS vekilAdi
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

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'29', N'Vekaleten talepte talep eden adı: fn_hesap_sicil, fn_talep_vekil_adi, sp_talep_iletisim/sp_matris_hafta vekil adı');
GO
