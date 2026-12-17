-- 071 (Dilim 94): iptal edilen görevin iptal nedeni talepler.ret_nedeni'ne de yazılır (Kapalı listesinde görünür); eski iptaller islem_log kaydından tamamlanır.
-- Yalnız gorev nesneleri; islem_log yalnız okunur. Sunucuda sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_talep_iptal
    @id    INT,
    @neden NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @neden = LTRIM(RTRIM(ISNULL(@neden, N'')));
    IF LEN(@neden) < 3 THROW 50024, N'İptal nedeni en az 3 karakter olmalı.', 1;
    BEGIN TRANSACTION;
    DECLARE @sahip NVARCHAR(50), @durum VARCHAR(20), @kod NVARCHAR(20), @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SELECT @sahip = sorumlu_sicil_no, @durum = durum, @kod = kod FROM gorev.talepler WITH (UPDLOCK) WHERE id = @id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @yon = 0 AND gorev.fn_talep_yetkili(@id) = 0 THROW 50023, N'Yalnızca kendi talebinizi iptal edebilirsiniz.', 1;
    IF @durum NOT IN ('KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talep iptal edilir (bekleyen talep geri çekilir ya da reddedilir).', 1;
    IF EXISTS (SELECT 1 FROM gorev.atamalar WHERE talep_id = @id AND durum = 'AKTIF' AND tarih < @bugun)
        THROW 50024, N'Görev başlamış; iptal yerine "Erken bitir" kullanın.', 1;
    DECLARE @k TABLE (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL);
    UPDATE gorev.atamalar SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'Görev iptal edildi: ' + @neden, 300)
    OUTPUT inserted.sicil_no INTO @k (sicil)
    WHERE talep_id = @id AND durum = 'AKTIF';
    UPDATE gorev.talepler SET durum = 'IPTAL', ret_nedeni = @neden, guncelleme = SYSDATETIME() WHERE id = @id;   -- Dilim 94: iptal nedeni Kapalı listesinde görünsün
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
    SELECT DISTINCT sicil, 'GOREV_IPTAL', LEFT(@kod + N' görevi iptal edildi: ' + @neden, 500), @id FROM @k;
    IF ISNULL(@ben, N'') <> @sahip
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'TALEP_IPTAL', LEFT(@kod + N' talebiniz Yönetici tarafından iptal edildi: ' + @neden, 500), @id);
    ELSE
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) SELECT sicil_no, 'TALEP_IPTAL', LEFT(@kod + N' talebi sorumlusu tarafından iptal edildi: ' + @neden, 500), @id FROM gorev.fn_yonetici_sicilleri();
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'TALEP_IPTAL', N'talepler', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @neden), 400));
    COMMIT TRANSACTION;
END;
GO
UPDATE t SET ret_nedeni = LEFT(LTRIM(SUBSTRING(l.ayrinti, LEN(t.kod) + 2, 400)), 300)
FROM gorev.talepler t
JOIN gorev.islem_log l ON l.islem = N'TALEP_IPTAL' AND l.nesne_id = CAST(t.id AS NVARCHAR(60))
 AND l.id = (SELECT MAX(l2.id) FROM gorev.islem_log l2 WHERE l2.islem = N'TALEP_IPTAL' AND l2.nesne_id = CAST(t.id AS NVARCHAR(60)))
WHERE t.durum = 'IPTAL' AND t.ret_nedeni IS NULL AND l.ayrinti LIKE t.kod + N' %';
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'71', N'Dilim 94: iptal nedeni kalıcı');
GO
