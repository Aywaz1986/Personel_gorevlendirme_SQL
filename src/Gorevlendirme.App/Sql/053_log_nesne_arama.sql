-- Dilim 78: sp_log_listele (014 gövdesi) arama kutusu artık nesne adında da arar (Proje havuzu günlük paneli q='proje_havuzu' ile boş geliyordu). Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_log_listele
    @bas    DATE = NULL,
    @bit    DATE = NULL,
    @islem  NVARCHAR(60) = NULL,
    @q      NVARCHAR(100) = NULL,
    @ust    INT = 500
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'İşlem günlüğünü yalnız Merkez Yönetici görebilir.', 1;
    SET @islem = NULLIF(LTRIM(RTRIM(ISNULL(@islem, N''))), N'');
    SET @q = LTRIM(RTRIM(ISNULL(@q, N'')));
    IF @ust IS NULL OR @ust < 1 SET @ust = 500;
    IF @ust > 2000 SET @ust = 2000;
    SELECT TOP (@ust) l.id, CONVERT(CHAR(19), l.zaman, 120) AS zaman, l.kullanici, ISNULL(k.adi_soyadi, N'') AS ad_soyad, l.islem, l.nesne, l.nesne_id, l.ayrinti
    FROM gorev.islem_log l
    OUTER APPLY (SELECT TOP (1) p.adi_soyadi FROM gorev.personel p
                 WHERE gorev.fn_hesap_eslesir(p.kullanici_adi, l.kullanici) = 1 ORDER BY p.aktif DESC, p.id) k
    WHERE (@bas IS NULL OR l.zaman >= @bas) AND (@bit IS NULL OR l.zaman < DATEADD(DAY, 1, @bit))
      AND (@islem IS NULL OR l.islem = @islem)
      AND (LEN(@q) = 0 OR CHARINDEX(@q, l.kullanici) > 0 OR CHARINDEX(@q, ISNULL(l.ayrinti, N'')) > 0 OR CHARINDEX(@q, ISNULL(l.nesne, N'')) > 0 OR CHARINDEX(@q, ISNULL(l.nesne_id, N'')) > 0 OR CHARINDEX(@q, ISNULL(k.adi_soyadi, N'')) > 0)
    ORDER BY l.id DESC;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'53', N'Dilim 78: günlük aramasında nesne adı');
GO
