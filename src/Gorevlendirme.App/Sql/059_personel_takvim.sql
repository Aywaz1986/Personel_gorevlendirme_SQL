-- Dilim 80: Kişi bazlı aylık takvim (yalnız Yönetici): görev, onaylı izin ve aktif rapor günleri. Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_personel_takvim
    @sicil NVARCHAR(50),
    @yil   INT,
    @ay    INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Personel takvimini yalnız Merkez Yönetici görür.', 1;
    IF @yil NOT BETWEEN 2020 AND 2100 OR @ay NOT BETWEEN 1 AND 12 THROW 50024, N'Yıl/ay geçersiz.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @sicil) THROW 50024, N'Personel bulunamadı.', 1;
    DECLARE @bas DATE = DATEFROMPARTS(@yil, @ay, 1), @bit DATE = EOMONTH(DATEFROMPARTS(@yil, @ay, 1));
    SELECT CONVERT(CHAR(10), a.tarih, 23) AS tarih, a.zaman_dilimi AS zaman, N'GOREV' AS tur, t.kod + N' · ' + LEFT(t.gorev_metni, 80) AS etiket, t.id AS talep_id
    FROM gorev.atamalar a JOIN gorev.talepler t ON t.id = a.talep_id
    WHERE a.sicil_no = @sicil AND a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit
    UNION ALL
    SELECT CONVERT(CHAR(10), ig.tarih, 23), ig.zaman_dilimi, N'IZIN', it.tur, NULL
    FROM gorev.izin_gunleri ig JOIN gorev.izin_talepleri it ON it.id = ig.izin_id
    WHERE it.sicil_no = @sicil AND it.durum = 'ONAYLANDI' AND ig.durum = 'ONAYLI' AND ig.tarih BETWEEN @bas AND @bit
    UNION ALL
    SELECT CONVERT(CHAR(10), d.gun, 23), 'TAM', N'RAPOR', N'Rapor', NULL
    FROM gorev.raporlar r
    CROSS APPLY (SELECT TOP (DATEDIFF(DAY, @bas, @bit) + 1) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @bas) AS gun FROM sys.all_objects) d
    WHERE r.sicil_no = @sicil AND r.durum = 'AKTIF' AND d.gun BETWEEN r.ilk_tarih AND r.son_tarih
    ORDER BY 1, 2;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'59', N'Dilim 80: personel takvimi');
GO
