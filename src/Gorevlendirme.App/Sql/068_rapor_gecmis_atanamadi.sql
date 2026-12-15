-- Dilim 91: rapor geçmiş günlere düşüyorsa ikame beklenmez; o günlerdeki atama çıkarılır ve gün otomatik "Atanamadı"
-- (neden: Personel sağlık raporu iletildi) listesine yazılır. Gelecek günler eskisi gibi ikame uyarısı üretir. Sunucuda SINANMADI.
CREATE OR ALTER PROCEDURE gorev.sp_rapor_gecmis_isle
    @sicil NVARCHAR(50),
    @ilk   DATE,
    @son   DATE,
    @kod   NVARCHAR(20)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF @@NESTLEVEL < 2 THROW 50023, N'Bu yordam doğrudan çağrılamaz.', 1;
    -- Rapor aralığındaki GEÇMİŞ günlerde atanmış kişi göreve gelememiştir: atama çıkarılır, gün "Atanamadı" listesine yazılır (ikame beklemez).
    CREATE TABLE #g (atama_id INT NOT NULL, talep_id INT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) NOT NULL);
    INSERT INTO #g (atama_id, talep_id, tarih, zaman)
    SELECT a.id, a.talep_id, a.tarih, a.zaman_dilimi FROM gorev.atamalar a
    WHERE a.sicil_no = @sicil AND a.durum = 'AKTIF' AND a.tarih BETWEEN @ilk AND @son AND a.tarih < CAST(SYSDATETIME() AS DATE);
    IF NOT EXISTS (SELECT 1 FROM #g) RETURN;
    UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'Sağlık raporu iletildi: ' + @kod, 300)
    FROM gorev.atamalar a JOIN #g g ON g.atama_id = a.id;
    INSERT INTO gorev.talep_gun_atanamadi (talep_id, tarih, zaman_dilimi, eksik_kisi, neden)
    SELECT g.talep_id, g.tarih, g.zaman, COUNT(*), N'Personel sağlık raporu iletildi (' + @kod + N')' FROM #g g GROUP BY g.talep_id, g.tarih, g.zaman;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'RAPOR_GECMIS_ATANAMADI', N'raporlar', @kod, LEFT(CONCAT((SELECT COUNT(*) FROM #g), N' geçmiş gün ataması atanamadı olarak kaydedildi (', @sicil, N')'), 400));
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_rapor_kaydet
    @sicil     NVARCHAR(50) = NULL,
    @ilk_tarih DATE,
    @son_tarih DATE,
    @aciklama  NVARCHAR(300) = NULL,
    @evrak     VARBINARY(MAX),
    @evrak_adi NVARCHAR(260),
    @evrak_tur VARCHAR(100)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    SET @sicil = NULLIF(LTRIM(RTRIM(ISNULL(@sicil, N''))), N'');
    IF @sicil IS NULL SET @sicil = @ben;
    IF gorev.fn_kayitli_mi() = 0 OR @sicil IS NULL OR (@sicil <> ISNULL(@ben, N'') AND @yon = 0) THROW 50023, N'Raporu yalnız kişi kendisi ya da Merkez Yönetici girebilir.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @sicil AND aktif = 1) THROW 50024, N'Kişi kadroda yok ya da pasif.', 1;
    IF @ilk_tarih IS NULL OR @son_tarih IS NULL OR @son_tarih < @ilk_tarih THROW 50024, N'Rapor tarih aralığı geçersiz.', 1;
    IF DATEDIFF(DAY, @ilk_tarih, @son_tarih) > 365 THROW 50024, N'Tek raporda en fazla 366 gün olabilir.', 1;
    IF @evrak IS NULL OR DATALENGTH(@evrak) = 0 THROW 50024, N'Rapor evrakı zorunludur.', 1;
    IF DATALENGTH(@evrak) > 10485760 THROW 50024, N'Rapor evrakı en fazla 10 MB olabilir.', 1;
    IF @evrak_tur IS NULL OR @evrak_tur NOT IN ('application/pdf','image/jpeg','image/png') THROW 50024, N'Rapor evrakı PDF, JPG ya da PNG olmalı.', 1;

    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM gorev.raporlar WITH (UPDLOCK) WHERE sicil_no = @sicil AND durum IN ('AKTIF','ONAY_BEKLIYOR') AND ilk_tarih <= @son_tarih AND son_tarih >= @ilk_tarih)
        THROW 50024, N'Bu tarihlerde zaten aktif ya da onay bekleyen bir rapor kaydı var.', 1;
    DECLARE @onay BIT = CASE WHEN @yon = 1 THEN 0 ELSE 1 END;   -- Yönetici dışı: onay bekler
    INSERT INTO gorev.raporlar (sicil_no, ilk_tarih, son_tarih, aciklama, evrak, evrak_adi, evrak_tur, durum, vekaleten)
    VALUES (@sicil, @ilk_tarih, @son_tarih, NULLIF(LTRIM(RTRIM(ISNULL(@aciklama, N''))), N''), @evrak, LEFT(@evrak_adi, 260), @evrak_tur, CASE WHEN @onay = 1 THEN 'ONAY_BEKLIYOR' ELSE 'AKTIF' END, CASE WHEN @yon = 1 AND @sicil <> ISNULL(@ben, N'') THEN 1 ELSE 0 END);
    DECLARE @id INT = SCOPE_IDENTITY();
    DECLARE @kod NVARCHAR(20) = (SELECT kod FROM gorev.raporlar WHERE id = @id);
    DECLARE @ad NVARCHAR(200) = (SELECT adi_soyadi FROM gorev.personel WHERE sicil_no = @sicil);

    IF @onay = 1
    BEGIN
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT y.sicil_no, 'RAPOR_ONAY_BEKLIYOR', LEFT(@kod + N': ' + @ad + N' rapor yükledi (' + CONVERT(CHAR(10), @ilk_tarih, 104) + N' - ' + CONVERT(CHAR(10), @son_tarih, 104) + N'); onayınız bekleniyor.', 500), NULL FROM gorev.fn_yonetici_sicilleri() y;
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        VALUES (N'RAPOR_KAYDET', N'raporlar', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @ad, N' ', CONVERT(CHAR(10), @ilk_tarih, 23), N'..', CONVERT(CHAR(10), @son_tarih, 23), N' onaya gönderildi'), 400));
        COMMIT TRANSACTION;
        SELECT @id AS id, @kod AS kod, 0 AS izin_iptal, 0 AS cakisan_atama, 'ONAY_BEKLIYOR' AS durum;
        RETURN;
    END;

    -- rapor kazanır: aralığa düşen izin günleri iptal
    CREATE TABLE #iz (izin_id INT NOT NULL);
    INSERT INTO #iz (izin_id) SELECT DISTINCT g.izin_id FROM gorev.izin_gunleri g WITH (UPDLOCK) JOIN gorev.izin_talepleri t ON t.id = g.izin_id
    WHERE t.sicil_no = @sicil AND g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih;
    DECLARE @izin_iptal INT = (SELECT COUNT(*) FROM gorev.izin_gunleri g JOIN #iz i ON i.izin_id = g.izin_id WHERE g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih);
    UPDATE g SET durum = 'IPTAL' FROM gorev.izin_gunleri g JOIN #iz i ON i.izin_id = g.izin_id WHERE g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih;
    UPDATE t SET durum = 'RAPORLA_IPTAL', guncelleme = SYSDATETIME() FROM gorev.izin_talepleri t JOIN #iz i ON i.izin_id = t.id
    WHERE NOT EXISTS (SELECT 1 FROM gorev.izin_gunleri g WHERE g.izin_id = t.id AND g.durum <> 'IPTAL');

    -- çakışan atamalar durur; uyarı
    -- Dilim 91: geçmiş günlere düşen atamalar ikame beklemez; otomatik 'Atanamadı' (sağlık raporu iletildi) olarak kaydedilir
    EXEC gorev.sp_rapor_gecmis_isle @sicil = @sicil, @ilk = @ilk_tarih, @son = @son_tarih, @kod = @kod;
    CREATE TABLE #a (atama_id INT NOT NULL, tarih DATE NOT NULL, talep_id INT NOT NULL);
    INSERT INTO #a (atama_id, tarih, talep_id) SELECT a.id, a.tarih, a.talep_id FROM gorev.atamalar a WHERE a.sicil_no = @sicil AND a.durum = 'AKTIF' AND a.tarih BETWEEN @ilk_tarih AND @son_tarih AND a.tarih >= CAST(SYSDATETIME() AS DATE);
    DECLARE @cakisan INT = (SELECT COUNT(*) FROM #a);
    IF @cakisan > 0
    BEGIN
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT y.sicil_no, 'RAPOR_CAKISMA', LEFT(@kod + N': ' + @ad + N' raporlu; ' + CAST(@cakisan AS NVARCHAR(10)) + N' görev ataması etkileniyor. İkame gerekli.', 500), NULL FROM gorev.fn_yonetici_sicilleri() y;
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT t.sorumlu_sicil_no, 'RAPOR_CAKISMA',
               LEFT(t.kod + N': ' + @ad + N' raporlu (' + STUFF((SELECT N', ' + CONVERT(CHAR(10), a2.tarih, 104) FROM #a a2 WHERE a2.talep_id = t.id ORDER BY a2.tarih FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N'') + N'). İkame gerekebilir.', 500), t.id
        FROM gorev.talepler t WHERE t.id IN (SELECT talep_id FROM #a);
    END;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'RAPOR_KAYDET', N'raporlar', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @ad, N' ', CONVERT(CHAR(10), @ilk_tarih, 23), N'..', CONVERT(CHAR(10), @son_tarih, 23), N', iptal izin günü ', @izin_iptal, N', çakışan atama ', @cakisan), 400));
    COMMIT TRANSACTION;
    SELECT @id AS id, @kod AS kod, @izin_iptal AS izin_iptal, @cakisan AS cakisan_atama, 'AKTIF' AS durum;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_rapor_onayla
    @id        INT,
    @ilk_tarih DATE = NULL,
    @son_tarih DATE = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Raporu yalnız Merkez Yönetici onaylayabilir.', 1;
    BEGIN TRANSACTION;
    DECLARE @sicil NVARCHAR(50), @kod NVARCHAR(20), @durum VARCHAR(15), @ilk DATE, @son DATE;
    SELECT @sicil = sicil_no, @kod = kod, @durum = durum, @ilk = ilk_tarih, @son = son_tarih FROM gorev.raporlar WITH (UPDLOCK) WHERE id = @id;
    IF @sicil IS NULL THROW 50024, N'Rapor bulunamadı.', 1;
    IF @durum <> 'ONAY_BEKLIYOR' THROW 50024, N'Bu rapor artık onay beklemiyor.', 1;
    DECLARE @ilk_tarih_eski DATE = @ilk, @son_tarih_eski DATE = @son;
    SET @ilk_tarih = ISNULL(@ilk_tarih, @ilk); SET @son_tarih = ISNULL(@son_tarih, @son);
    IF @son_tarih < @ilk_tarih THROW 50024, N'Rapor tarih aralığı geçersiz.', 1;
    IF DATEDIFF(DAY, @ilk_tarih, @son_tarih) > 365 THROW 50024, N'Tek raporda en fazla 366 gün olabilir.', 1;
    IF EXISTS (SELECT 1 FROM gorev.raporlar WITH (UPDLOCK) WHERE sicil_no = @sicil AND durum = 'AKTIF' AND id <> @id AND ilk_tarih <= @son_tarih AND son_tarih >= @ilk_tarih)
        THROW 50024, N'Bu tarihlerde kişinin başka aktif raporu var.', 1;
    UPDATE gorev.raporlar SET ilk_tarih = @ilk_tarih, son_tarih = @son_tarih, durum = 'AKTIF', onay_hesap = ORIGINAL_LOGIN(), onay_tarihi = SYSDATETIME() WHERE id = @id;
    DECLARE @ad NVARCHAR(200) = (SELECT adi_soyadi FROM gorev.personel WHERE sicil_no = @sicil);

    CREATE TABLE #iz (izin_id INT NOT NULL);
    INSERT INTO #iz (izin_id) SELECT DISTINCT g.izin_id FROM gorev.izin_gunleri g WITH (UPDLOCK) JOIN gorev.izin_talepleri t ON t.id = g.izin_id
    WHERE t.sicil_no = @sicil AND g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih;
    DECLARE @izin_iptal INT = (SELECT COUNT(*) FROM gorev.izin_gunleri g JOIN #iz i ON i.izin_id = g.izin_id WHERE g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih);
    UPDATE g SET durum = 'IPTAL' FROM gorev.izin_gunleri g JOIN #iz i ON i.izin_id = g.izin_id WHERE g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih BETWEEN @ilk_tarih AND @son_tarih;
    UPDATE t SET durum = 'RAPORLA_IPTAL', guncelleme = SYSDATETIME() FROM gorev.izin_talepleri t JOIN #iz i ON i.izin_id = t.id
    WHERE NOT EXISTS (SELECT 1 FROM gorev.izin_gunleri g WHERE g.izin_id = t.id AND g.durum <> 'IPTAL');

    -- Dilim 91: geçmiş günlere düşen atamalar ikame beklemez; otomatik 'Atanamadı' (sağlık raporu iletildi) olarak kaydedilir
    EXEC gorev.sp_rapor_gecmis_isle @sicil = @sicil, @ilk = @ilk_tarih, @son = @son_tarih, @kod = @kod;
    CREATE TABLE #a (atama_id INT NOT NULL, tarih DATE NOT NULL, talep_id INT NOT NULL);
    INSERT INTO #a (atama_id, tarih, talep_id) SELECT a.id, a.tarih, a.talep_id FROM gorev.atamalar a WHERE a.sicil_no = @sicil AND a.durum = 'AKTIF' AND a.tarih BETWEEN @ilk_tarih AND @son_tarih AND a.tarih >= CAST(SYSDATETIME() AS DATE);
    DECLARE @cakisan INT = (SELECT COUNT(*) FROM #a);
    IF @cakisan > 0
    BEGIN
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT y.sicil_no, 'RAPOR_CAKISMA', LEFT(@kod + N': ' + @ad + N' raporu onaylandı; ' + CAST(@cakisan AS NVARCHAR(10)) + N' görev ataması etkileniyor. İkame gerekli.', 500), NULL FROM gorev.fn_yonetici_sicilleri() y;
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT t.sorumlu_sicil_no, 'RAPOR_CAKISMA',
               LEFT(t.kod + N': ' + @ad + N' raporlu (' + STUFF((SELECT N', ' + CONVERT(CHAR(10), a2.tarih, 104) FROM #a a2 WHERE a2.talep_id = t.id ORDER BY a2.tarih FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N'') + N'). İkame gerekebilir.', 500), t.id
        FROM gorev.talepler t WHERE t.id IN (SELECT talep_id FROM #a);
    END;
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
    VALUES (@sicil, 'RAPOR_ONAY', LEFT(@kod + N' raporunuz onaylandı (' + CONVERT(CHAR(10), @ilk_tarih, 104) + N' - ' + CONVERT(CHAR(10), @son_tarih, 104) + N').', 500), NULL);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'RAPOR_ONAY', N'raporlar', CAST(@id AS NVARCHAR(60)),
            LEFT(CONCAT(@kod, N' ', @ad, N' onaylandı ', CONVERT(CHAR(10), @ilk_tarih, 23), N'..', CONVERT(CHAR(10), @son_tarih, 23),
                 CASE WHEN @ilk_tarih <> @ilk_tarih_eski OR @son_tarih <> @son_tarih_eski THEN CONCAT(N' (tarih düzeltildi, girilen ', CONVERT(CHAR(10), @ilk_tarih_eski, 23), N'..', CONVERT(CHAR(10), @son_tarih_eski, 23), N')') ELSE N'' END,
                 N', iptal izin günü ', @izin_iptal, N', çakışan atama ', @cakisan), 400));
    COMMIT TRANSACTION;
    SELECT @id AS id, @kod AS kod, @izin_iptal AS izin_iptal, @cakisan AS cakisan_atama;
END;
GO
-- Geriye dönük: onaylı (AKTİF) raporların geçmiş günlerine düşen ve hâlâ AKTIF görünen atamalar aynı kurala göre işlenir.
CREATE TABLE #gb (atama_id INT NOT NULL, talep_id INT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) NOT NULL, kod NVARCHAR(20) NOT NULL);
INSERT INTO #gb (atama_id, talep_id, tarih, zaman, kod)
SELECT a.id, a.talep_id, a.tarih, a.zaman_dilimi, r.kod FROM gorev.atamalar a JOIN gorev.raporlar r ON r.sicil_no = a.sicil_no AND r.durum = 'AKTIF' AND a.tarih BETWEEN r.ilk_tarih AND r.son_tarih
WHERE a.durum = 'AKTIF' AND a.tarih < CAST(SYSDATETIME() AS DATE);
UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'Sağlık raporu iletildi: ' + g.kod, 300)
FROM gorev.atamalar a JOIN #gb g ON g.atama_id = a.id;
INSERT INTO gorev.talep_gun_atanamadi (talep_id, tarih, zaman_dilimi, eksik_kisi, neden)
SELECT g.talep_id, g.tarih, g.zaman, COUNT(*), N'Personel sağlık raporu iletildi (' + MIN(g.kod) + N')' FROM #gb g GROUP BY g.talep_id, g.tarih, g.zaman;
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'RAPOR_GECMIS_ATANAMADI', N'raporlar', N'-', CONCAT((SELECT COUNT(*) FROM #gb), N' geçmiş gün ataması geriye dönük işlendi'));
DROP TABLE #gb;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'68', N'Dilim 91: rapor geçmiş gün atanamadı');
GO
