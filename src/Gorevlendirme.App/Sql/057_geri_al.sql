-- Dilim 80: Görevden çıkarmayı geri alma (yalnız Yönetici) + denetim günlüğü satırlarına geri alma bilgisi. Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_talep_denetim
    @talep_id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Görev denetim günlüğünü yalnız Merkez Yönetici görür.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @talep_id) THROW 50024, N'Talep bulunamadı.', 1;
    SELECT TOP (500) z.zaman, z.kullanici, z.olay, z.ayrinti, z.sicil, CONVERT(CHAR(19), z.zaman_ham, 126) AS zaman_ham FROM (
        SELECT l.zaman, l.kullanici, l.islem AS olay, l.ayrinti, CAST(NULL AS NVARCHAR(50)) AS sicil, CAST(NULL AS DATETIME2(0)) AS zaman_ham
        FROM gorev.islem_log l WHERE l.nesne = N'talepler' AND l.nesne_id = CAST(@talep_id AS NVARCHAR(60))
        UNION ALL
        SELECT l.zaman, l.kullanici, l.islem, l.ayrinti, NULL, NULL
        FROM gorev.islem_log l JOIN gorev.revize_talepleri r ON r.talep_id = @talep_id AND l.nesne = N'revize_talepleri' AND l.nesne_id = CAST(r.id AS NVARCHAR(60))
        UNION ALL
        SELECT MIN(a.olusturma), a.atayan_hesap, N'ATAMA',
               MAX(p.adi_soyadi) + N' · ' + CAST(COUNT(*) AS NVARCHAR(10)) + N' gün (' + CONVERT(CHAR(10), MIN(a.tarih), 104) + N' – ' + CONVERT(CHAR(10), MAX(a.tarih), 104) + N')', NULL, NULL
        FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no
        WHERE a.talep_id = @talep_id GROUP BY a.sicil_no, a.atayan_hesap, DATEDIFF(MINUTE, 0, a.olusturma)
        UNION ALL
        SELECT MIN(a.cikarma_tarihi), a.cikaran_hesap, N'ATAMA_CIKARMA',
               MAX(p.adi_soyadi) + N' · ' + CAST(COUNT(*) AS NVARCHAR(10)) + N' gün (' + CONVERT(CHAR(10), MIN(a.tarih), 104) + N' – ' + CONVERT(CHAR(10), MAX(a.tarih), 104) + N')' + ISNULL(N' · ' + MAX(a.cikarma_nedeni), N''),
               a.sicil_no, MIN(a.cikarma_tarihi)
        FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no
        WHERE a.talep_id = @talep_id AND a.durum = 'CIKARILDI' AND a.cikarma_tarihi IS NOT NULL
        GROUP BY a.sicil_no, a.cikaran_hesap, DATEDIFF(MINUTE, 0, a.cikarma_tarihi)
    ) z ORDER BY z.zaman DESC;
END;
GO

-- Aynı dakikada, aynı kişi için yapılan çıkarmayı geri alır: kayıtlar yeniden AKTIF olur. Bugünden önceki günler geri alınmaz.
-- Reddedilir: talep kapalıysa; kişi aynı gün/dilimde başka görevde ya da izinde/raporda ise; kontenjan dolmuşsa (örn. yerine ikame atandıysa önce o kişi çıkarılmalıdır).
CREATE OR ALTER PROCEDURE gorev.sp_atama_cikarma_geri_al
    @talep_id INT,
    @sicil    NVARCHAR(50),
    @zaman    DATETIME2(0)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Çıkarmayı yalnız Merkez Yönetici geri alabilir.', 1;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(30);
    SELECT @durum = durum, @kod = kod FROM gorev.talepler WHERE id = @talep_id;
    IF @durum IS NULL THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR', 'KISMEN_ATANDI', 'TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki görevde çıkarma geri alınamaz.', 1;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    CREATE TABLE #g (id INT PRIMARY KEY, tarih DATE, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT);
    INSERT INTO #g
    SELECT a.id, a.tarih, a.zaman_dilimi FROM gorev.atamalar a
    WHERE a.talep_id = @talep_id AND a.sicil_no = @sicil AND a.durum = 'CIKARILDI' AND a.tarih >= @bugun
      AND DATEDIFF(MINUTE, 0, a.cikarma_tarihi) = DATEDIFF(MINUTE, 0, @zaman);
    IF NOT EXISTS (SELECT 1 FROM #g) THROW 50024, N'Geri alınacak (bugün ve sonrası) kayıt yok.', 1;
    IF EXISTS (SELECT 1 FROM #g x JOIN gorev.atamalar b ON b.sicil_no = @sicil AND b.tarih = x.tarih AND b.durum = 'AKTIF'
               AND (b.zaman_dilimi = 'TAM' OR x.zaman = 'TAM' OR b.zaman_dilimi = x.zaman))
        THROW 50024, N'Kişi bu günlerden birinde zaten başka bir görevde (ya da aynı görevde); önce çakışan atamayı kaldırın.', 1;
    IF EXISTS (SELECT 1 FROM #g x JOIN gorev.izin_gunleri ig ON ig.tarih = x.tarih AND ig.durum = 'ONAYLI' AND (ig.zaman_dilimi = 'TAM' OR x.zaman = 'TAM' OR ig.zaman_dilimi = x.zaman)
               JOIN gorev.izin_talepleri it ON it.id = ig.izin_id AND it.sicil_no = @sicil AND it.durum = 'ONAYLANDI')
       OR EXISTS (SELECT 1 FROM #g x JOIN gorev.raporlar r ON r.sicil_no = @sicil AND r.durum = 'AKTIF' AND x.tarih BETWEEN r.ilk_tarih AND r.son_tarih)
        THROW 50024, N'Kişi bu günlerden birinde izinli ya da raporlu; çıkarma geri alınamaz.', 1;
    IF EXISTS (SELECT 1 FROM #g x JOIN gorev.talep_gunleri g ON g.talep_id = @talep_id AND g.tarih = x.tarih AND g.zaman_dilimi = x.zaman
               WHERE (SELECT COUNT(*) FROM gorev.atamalar c WHERE c.talep_id = g.talep_id AND c.tarih = g.tarih AND c.zaman_dilimi = g.zaman_dilimi AND c.durum = 'AKTIF') + 1 > g.kisi_sayisi)
        THROW 50024, N'Bu günlerden birinde kontenjan dolu (yerine başka kişi atanmış); önce yeni kişiyi çıkarın.', 1;
    UPDATE a SET durum = 'AKTIF', cikaran_hesap = NULL, cikarma_tarihi = NULL, cikarma_nedeni = NULL, cikaran_talep_id = NULL
    FROM gorev.atamalar a JOIN #g x ON x.id = a.id;
    DECLARE @n INT = @@ROWCOUNT;
    UPDATE gorev.talepler SET guncelleme = SYSDATETIME(),
        durum = CASE WHEN NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep_id AND g.kisi_sayisi > (SELECT COUNT(*) FROM gorev.atamalar c WHERE c.talep_id = g.talep_id AND c.tarih = g.tarih AND c.zaman_dilimi = g.zaman_dilimi AND c.durum = 'AKTIF')) THEN 'TAMAMEN_ATANDI' ELSE 'KISMEN_ATANDI' END
    WHERE id = @talep_id AND durum IN ('KISMEN_ATANDI', 'TAMAMEN_ATANDI');
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'ATAMA_CIKARMA_GERI_AL', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @sicil, N' · ', @n, N' gün geri alındı'), 400));
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'57', N'Dilim 80: çıkarmayı geri alma');
GO
