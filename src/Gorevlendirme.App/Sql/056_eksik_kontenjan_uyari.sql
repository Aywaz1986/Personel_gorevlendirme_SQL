-- Dilim 80: Başlamasına az kalmış görevlerde eksik kontenjan uyarısı (yalnız Yönetici). Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_eksik_kontenjan_uyari
    @gun INT = 3
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Eksik kontenjan uyarısını yalnız Merkez Yönetici görür.', 1;
    IF @gun IS NULL OR @gun < 0 OR @gun > 30 SET @gun = 3;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SELECT t.id AS talep_id, t.kod, t.gorev_metni, p.adi_soyadi AS sorumlu,
           CONVERT(CHAR(10), MIN(e.tarih), 23) AS ilk_eksik_tarih,
           SUM(e.eksik) AS eksik_kisi_gun
    FROM gorev.talepler t
    JOIN gorev.personel p ON p.sicil_no = t.sorumlu_sicil_no
    CROSS APPLY (
        SELECT g.tarih, g.kisi_sayisi - (SELECT COUNT(*) FROM gorev.atamalar a WHERE a.talep_id = g.talep_id AND a.tarih = g.tarih AND a.zaman_dilimi = g.zaman_dilimi AND a.durum = 'AKTIF') AS eksik
        FROM gorev.talep_gunleri g
        WHERE g.talep_id = t.id AND g.tarih BETWEEN @bugun AND DATEADD(DAY, @gun, @bugun)
    ) e
    WHERE t.durum IN ('ONAY_BEKLIYOR', 'KISMEN_ATANDI') AND e.eksik > 0
    GROUP BY t.id, t.kod, t.gorev_metni, p.adi_soyadi
    ORDER BY MIN(e.tarih), t.id;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'56', N'Dilim 80: eksik kontenjan uyarısı');
GO
