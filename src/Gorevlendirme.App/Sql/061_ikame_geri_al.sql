-- Dilim 82: ikameyi geri alma. İkamede eski kişinin atamaları 'İkame: <yeni ad>…' nedeniyle CIKARILDI olur ve yeni kişiye AKTIF atama açılır.
-- Geri alma: bugün ve sonrası için bu iki işlemi tersine çevirir (yalnız Yönetici). Bildirim/e-posta üretilmez. Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_ikame_geri_al
    @talep_id INT,
    @sicil    NVARCHAR(50),      -- ikame ile çıkarılan (eski) kişi
    @zaman    DATETIME2(0)       -- denetim günlüğündeki çıkarma zamanı
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'İkameyi yalnız Merkez Yönetici geri alabilir.', 1;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(30);
    SELECT @durum = durum, @kod = kod FROM gorev.talepler WHERE id = @talep_id;
    IF @durum IS NULL THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR', 'KISMEN_ATANDI', 'TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki görevde ikame geri alınamaz.', 1;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    BEGIN TRANSACTION;
    CREATE TABLE #g (id INT PRIMARY KEY, tarih DATE, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT, cik DATETIME2(0), yeni_id INT NULL, yeni_sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #g (id, tarih, zaman, cik)
    SELECT a.id, a.tarih, a.zaman_dilimi, a.cikarma_tarihi FROM gorev.atamalar a
    WHERE a.talep_id = @talep_id AND a.sicil_no = @sicil AND a.durum = 'CIKARILDI' AND a.tarih >= @bugun
      AND a.cikarma_nedeni LIKE N'İkame:%' AND DATEDIFF(MINUTE, 0, a.cikarma_tarihi) = DATEDIFF(MINUTE, 0, @zaman);
    IF NOT EXISTS (SELECT 1 FROM #g) THROW 50024, N'Geri alınacak (bugün ve sonrası) ikame kaydı yok.', 1;
    -- Yerine atanan kişi: aynı gün/dilimde, ikameyle aynı anda açılmış AKTIF atama; adı çıkarma nedeninde yazar.
    UPDATE x SET yeni_id = y.id, yeni_sicil = y.sicil_no
    FROM #g x
    JOIN gorev.atamalar e ON e.id = x.id
    CROSS APPLY (SELECT TOP (1) b.id, b.sicil_no FROM gorev.atamalar b JOIN gorev.personel p ON p.sicil_no = b.sicil_no
                 WHERE b.talep_id = @talep_id AND b.tarih = x.tarih AND b.zaman_dilimi = x.zaman AND b.durum = 'AKTIF' AND b.sicil_no <> @sicil
                   AND b.olusturma >= DATEADD(MINUTE, -1, x.cik) AND b.olusturma <= DATEADD(MINUTE, 5, x.cik)
                   AND e.cikarma_nedeni LIKE N'İkame: ' + p.adi_soyadi + N'%'
                 ORDER BY b.id) y;
    IF EXISTS (SELECT 1 FROM #g WHERE yeni_id IS NULL) THROW 50024, N'Yerine atanan kişi belirlenemedi (sonradan çıkarılmış ya da değiştirilmiş olabilir); ikame elle düzeltilmeli.', 1;
    -- Eski kişi o günlerde başka bir yerde olmamalı (yerine atanan kişinin satırları kalkacağı için hariç tutulmaz: eski kişinin kendi atamaları denetlenir).
    IF EXISTS (SELECT 1 FROM #g x JOIN gorev.atamalar b ON b.sicil_no = @sicil AND b.tarih = x.tarih AND b.durum = 'AKTIF' AND (b.zaman_dilimi = 'TAM' OR x.zaman = 'TAM' OR b.zaman_dilimi = x.zaman))
        THROW 50024, N'Kişi bu günlerden birinde başka bir görevde; önce çakışan atamayı kaldırın.', 1;
    IF EXISTS (SELECT 1 FROM #g x JOIN gorev.izin_gunleri ig ON ig.tarih = x.tarih AND ig.durum = 'ONAYLI' AND (ig.zaman_dilimi = 'TAM' OR x.zaman = 'TAM' OR ig.zaman_dilimi = x.zaman)
               JOIN gorev.izin_talepleri it ON it.id = ig.izin_id AND it.sicil_no = @sicil AND it.durum = 'ONAYLANDI')
       OR EXISTS (SELECT 1 FROM #g x JOIN gorev.raporlar r ON r.sicil_no = @sicil AND r.durum = 'AKTIF' AND x.tarih BETWEEN r.ilk_tarih AND r.son_tarih)
        THROW 50024, N'Kişi bu günlerden birinde izinli ya da raporlu; ikame geri alınamaz.', 1;
    -- Önce yerine atananı çıkar (kontenjan boşalır), sonra eskiyi geri getir.
    UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = N'İkame geri alındı'
    FROM gorev.atamalar a JOIN #g x ON x.yeni_id = a.id;
    UPDATE a SET durum = 'AKTIF', cikaran_hesap = NULL, cikarma_tarihi = NULL, cikarma_nedeni = NULL, cikaran_talep_id = NULL
    FROM gorev.atamalar a JOIN #g x ON x.id = a.id;
    DECLARE @n INT = (SELECT COUNT(*) FROM #g);
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id), guncelleme = SYSDATETIME() WHERE id = @talep_id AND durum IN ('KISMEN_ATANDI', 'TAMAMEN_ATANDI', 'ONAY_BEKLIYOR');
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'IKAME_GERI_AL', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @sicil, N' · ', @n, N' gün ikame geri alındı'), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, @n AS geri_alinan;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'61', N'Dilim 82: ikameyi geri alma');
GO
