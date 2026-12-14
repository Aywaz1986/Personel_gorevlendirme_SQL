-- Dilim 88: talebin TÜM günleri için personel bulunamazsa "Atanamadı" sonucu: talep yeni ATANAMADI durumuyla kapanır (Reddet/Geri çek'ten ayrı).
-- Günler talep_gun_atanamadi'ya yazılır; talep sahibine GUN_ATANAMADI bildirimi/e-postası gider. Kapalı listede kalıcı silinebilir (sp_talep_sil).
-- sp_gun_atanamadi (tek gün) artık sp_gun_atanamadi_coklu'ya devreder. Sunucuda SINANMADI (CI sql-test sınar).
DECLARE @ck NVARCHAR(200) = (SELECT TOP 1 name FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'gorev.talepler') AND name = N'CK_talepler_durum');
IF @ck IS NOT NULL EXEC (N'ALTER TABLE gorev.talepler DROP CONSTRAINT CK_talepler_durum');
ALTER TABLE gorev.talepler ADD CONSTRAINT CK_talepler_durum CHECK (durum IN ('TASLAK','ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI','REDDEDILDI','GERI_CEKILDI','IPTAL','ATANAMADI'));
GO
CREATE OR ALTER PROCEDURE gorev.sp_gun_atanamadi_coklu
    @talep_id INT,
    @gunler   NVARCHAR(MAX),
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atanamayan günü yalnız Merkez Yönetici bildirir.', 1;
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @neden IS NULL THROW 50024, N'Nedeni yazın (ör. uygun personel bulunamadı).', 1;
    IF @gunler IS NULL OR ISJSON(@gunler) = 0 THROW 50024, N'Gün listesi geçersiz.', 1;
    CREATE TABLE #g (tarih DATE NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #g (tarih, zaman)
    SELECT DISTINCT TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman)))
    FROM OPENJSON(@gunler) WITH (tarih NVARCHAR(30) '$.tarih', zaman NVARCHAR(10) '$.zaman') j;
    IF NOT EXISTS (SELECT 1 FROM #g) THROW 50024, N'En az bir gün seçin.', 1;
    IF EXISTS (SELECT 1 FROM #g WHERE tarih IS NULL OR zaman IS NULL OR zaman NOT IN ('TAM','OO','OS')) THROW 50024, N'Gün ve zaman dilimi geçersiz.', 1;
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki talepte gün bildirilemez.', 1;
    SELECT x.tarih, x.zaman, g.kisi_sayisi AS istenen,
           (SELECT COUNT(*) FROM gorev.atamalar a WHERE a.talep_id = @talep_id AND a.tarih = x.tarih AND a.zaman_dilimi = x.zaman AND a.durum = 'AKTIF') AS aktif
    INTO #h
    FROM #g x LEFT JOIN gorev.talep_gunleri g WITH (UPDLOCK) ON g.talep_id = @talep_id AND g.tarih = x.tarih AND g.zaman_dilimi = x.zaman;
    IF EXISTS (SELECT 1 FROM #h WHERE istenen IS NULL) THROW 50024, N'Seçilen günlerden biri bu talepte yok.', 1;
    IF EXISTS (SELECT 1 FROM #h WHERE aktif >= istenen) THROW 50024, N'Seçilen günlerden birinde eksik personel yok.', 1;
    -- Dilim 88: talebin tüm günleri için personel bulunamıyorsa talep reddedilmez/iptal edilmez; 'ATANAMADI' durumuyla kapanır (günler kayıtta kalır).
    DECLARE @tumu BIT = CASE WHEN NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri t WHERE t.talep_id = @talep_id
                   AND NOT EXISTS (SELECT 1 FROM #h h WHERE h.aktif = 0 AND h.tarih = t.tarih AND h.zaman = t.zaman_dilimi)) THEN 1 ELSE 0 END;
    INSERT INTO gorev.talep_gun_atanamadi (talep_id, tarih, zaman_dilimi, eksik_kisi, neden)
    SELECT @talep_id, tarih, zaman, istenen - aktif, @neden FROM #h;
    IF @tumu = 1 UPDATE gorev.talepler SET durum = 'ATANAMADI' WHERE id = @talep_id;
    ELSE BEGIN
        DELETE t FROM gorev.talep_gunleri t JOIN #h h ON h.tarih = t.tarih AND h.zaman = t.zaman_dilimi AND h.aktif = 0 WHERE t.talep_id = @talep_id;
        UPDATE t SET kisi_sayisi = h.aktif FROM gorev.talep_gunleri t JOIN #h h ON h.tarih = t.tarih AND h.zaman = t.zaman_dilimi AND h.aktif > 0 WHERE t.talep_id = @talep_id;
        UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id) WHERE id = @talep_id;
    END;
    DECLARE @eksik INT = (SELECT SUM(istenen - aktif) FROM #h);
    DECLARE @tarihler NVARCHAR(300) = ISNULL(STUFF((SELECT N', ' + CONVERT(CHAR(10), tarih, 104) + CASE zaman WHEN 'TAM' THEN N'' WHEN 'OO' THEN N' (ÖÖ)' ELSE N' (ÖS)' END
                                            FROM #h ORDER BY tarih, zaman FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'');
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        VALUES (@sahip, 'GUN_ATANAMADI', LEFT(@kod + N': ' + @tarihler + N' için toplam ' + CAST(@eksik AS NVARCHAR(10)) + N' kişilik personel atanamadı (' + @neden + N').', 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'GUN_ATANAMADI', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @tarihler, N' eksik ', @eksik, N': ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, @eksik AS eksik, (SELECT COUNT(*) FROM #h) AS gun FROM gorev.talepler WHERE id = @talep_id;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_gun_atanamadi
    @talep_id INT,
    @tarih    DATE,
    @zaman    VARCHAR(3),
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atanamayan günü yalnız Merkez Yönetici bildirir.', 1;
    IF @tarih IS NULL THROW 50024, N'Gün ve zaman dilimi geçersiz.', 1;
    DECLARE @j NVARCHAR(MAX) = (SELECT CONVERT(CHAR(10), @tarih, 23) AS tarih, @zaman AS zaman FOR JSON PATH);
    EXEC gorev.sp_gun_atanamadi_coklu @talep_id = @talep_id, @gunler = @j, @neden = @neden;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_talep_sil
    @id INT = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Kapalı görevi yalnız Merkez Yönetici siler.', 1;
    BEGIN TRANSACTION;
    CREATE TABLE #s (id INT NOT NULL PRIMARY KEY, kod NVARCHAR(20) COLLATE DATABASE_DEFAULT NULL, durum VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #s (id, kod, durum)
    SELECT t.id, t.kod, t.durum FROM gorev.talepler t WITH (UPDLOCK)
    WHERE t.durum IN ('REDDEDILDI','GERI_CEKILDI','IPTAL','ATANAMADI') AND (@id IS NULL OR t.id = @id);
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM #s)
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @id) THROW 50024, N'Talep bulunamadı.', 1;
        THROW 50024, N'Yalnız kapalı (reddedilen, geri çekilen, iptal edilen, atanamayan) görev silinir.', 1;
    END;
    DELETE k FROM gorev.eposta_kuyrugu k WHERE k.talep_id IN (SELECT id FROM #s) OR k.bildirim_id IN (SELECT b.id FROM gorev.bildirimler b WHERE b.talep_id IN (SELECT id FROM #s));
    DELETE FROM gorev.bildirimler WHERE talep_id IN (SELECT id FROM #s);
    UPDATE gorev.atamalar SET cikaran_talep_id = NULL WHERE cikaran_talep_id IN (SELECT id FROM #s) AND talep_id NOT IN (SELECT id FROM #s);
    DELETE FROM gorev.atamalar WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.revize_talepleri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.sorumlu_devir WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_gun_atanamadi WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_oneri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_gunleri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talepler WHERE id IN (SELECT id FROM #s);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    SELECT N'TALEP_SIL', N'talepler', CAST(id AS NVARCHAR(50)), LEFT(kod + N' (' + durum + N') kalıcı silindi', 400) FROM #s;
    COMMIT TRANSACTION;
    SELECT COUNT(*) AS silinen FROM #s;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'65', N'Dilim 88: ATANAMADI durumu');
GO
