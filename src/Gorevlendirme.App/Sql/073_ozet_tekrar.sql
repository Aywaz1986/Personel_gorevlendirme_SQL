-- 073 (Dilim 98): sp_haftalik_ozet_plan'a @tekrar — değişiklik yapıldıktan sonra aynı hafta özetini daha önce gönderilenlere de TEKRAR göndermek için.
-- @tekrar=1 yalnız elle gönderimde (@zorla=1) anlamlıdır; otomatik Pazartesi gönderimi eskisi gibi her kişiye bir kez gider. Yalnız gorev nesneleri; sunucuda sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_plan
    @bas DATE = NULL, @zorla BIT = 0, @yaz BIT = 1, @tekrar BIT = 0
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özeti yalnız Merkez Yönetici gönderir.', 1;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SET @bas = gorev.fn_hafta_basi(ISNULL(@bas, @bugun));
    DECLARE @bit DATE = DATEADD(DAY, 6, @bas);
    DECLARE @acik NVARCHAR(10), @saat NVARCHAR(10), @sorumlu NVARCHAR(10), @saha NVARCHAR(10), @ek NVARCHAR(10), @telafi NVARCHAR(10);
    SELECT @acik = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_ACIK' THEN deger END), @saat = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAAT' THEN deger END),
           @sorumlu = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SORUMLU' THEN deger END), @saha = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAHA' THEN deger END),
           @ek = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_EK' THEN deger END), @telafi = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_TELAFI' THEN deger END)
    FROM gorev.sistem_ayarlari WHERE anahtar LIKE N'HAFTALIK_OZET_%';
    IF @zorla = 0
    BEGIN
        DECLARE @gun INT = DATEDIFF(DAY, @bas, @bugun);   -- 0 = Pazartesi
        IF ISNULL(@acik, N'0') <> N'1' OR @bugun < @bas OR @bugun > @bit OR @gun > CASE WHEN ISNULL(@telafi, N'1') = N'1' THEN 2 ELSE 0 END
           OR (@gun = 0 AND CAST(SYSDATETIME() AS TIME) < ISNULL(TRY_CONVERT(TIME, @saat), CAST('08:00' AS TIME)))
        BEGIN
            SELECT CAST(NULL AS DATE) AS hafta_bas, CAST(NULL AS NVARCHAR(50)) AS sicil_no, CAST(NULL AS NVARCHAR(200)) AS ad, CAST(NULL AS NVARCHAR(320)) AS eposta, CAST(NULL AS VARCHAR(10)) AS tur WHERE 1 = 0;
            RETURN;
        END;
    END;
    CREATE TABLE #a (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL, oncelik INT NOT NULL);
    IF ISNULL(@ek, N'1') = N'1' INSERT INTO #a SELECT sicil_no, 'EK', 1 FROM gorev.haftalik_ozet_ek_alici;
    IF ISNULL(@sorumlu, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT t.sorumlu_sicil_no, 'SORUMLU', 2 FROM gorev.talepler t
        WHERE t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') AND EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = t.id AND g.tarih BETWEEN @bas AND @bit);
    IF ISNULL(@saha, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT a.sicil_no, 'SAHA', 3 FROM gorev.atamalar a WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit;
    CREATE TABLE #s (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT PRIMARY KEY, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #s SELECT sicil, tur FROM (SELECT sicil, tur, ROW_NUMBER() OVER (PARTITION BY sicil ORDER BY oncelik) AS sira FROM #a) z WHERE sira = 1;
    -- Dilim 84: e-posta almayacak kişiler
    DELETE s FROM #s s WHERE EXISTS (SELECT 1 FROM gorev.eposta_muaf m WHERE m.sicil_no = s.sicil);
    -- Zaten kaydı olanlar
    DELETE s FROM #s s JOIN gorev.haftalik_ozet_gonderim g ON g.hafta_bas = @bas AND g.sicil_no = s.sicil AND (g.durum IN ('GONDERILDI','ATLANDI') OR @zorla = 0) AND NOT (@zorla = 1 AND @tekrar = 1);   -- Dilim 98: @tekrar=1 (yalnız elle gönderimde) daha önce gönderilenler de plana girer
    IF @yaz = 1
        INSERT INTO gorev.haftalik_ozet_gonderim (hafta_bas, sicil_no, tur, durum, hata)
        SELECT @bas, s.sicil, s.tur, 'ATLANDI', CASE WHEN p.aktif = 0 THEN N'Personel pasif' WHEN p.sicil_no IS NULL THEN N'Kadroda yok' ELSE N'E-posta adresi yok (Özlük''te tanımlı değil)' END
        FROM #s s LEFT JOIN gorev.personel p ON p.sicil_no = s.sicil
        WHERE (p.sicil_no IS NULL OR p.aktif = 0 OR NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NULL)
          AND NOT EXISTS (SELECT 1 FROM gorev.haftalik_ozet_gonderim g WHERE g.hafta_bas = @bas AND g.sicil_no = s.sicil);
    DECLARE @atl INT = @@ROWCOUNT;
    IF @yaz = 1 AND @atl > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'HAFTALIK_OZET_ATLANDI', N'haftalik_ozet_gonderim', CONVERT(NVARCHAR(10), @bas, 23), CONCAT(@atl, N' alıcı atlandı (adres yok/pasif)'));
    SELECT @bas AS hafta_bas, s.sicil AS sicil_no, p.adi_soyadi AS ad, p.eposta, s.tur
    FROM #s s JOIN gorev.personel p ON p.sicil_no = s.sicil
    WHERE p.aktif = 1 AND NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NOT NULL
    ORDER BY CASE s.tur WHEN 'EK' THEN 1 WHEN 'SORUMLU' THEN 2 ELSE 3 END, p.adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'73', N'Dilim 98: haftalık özet tekrar gönderim');
GO
