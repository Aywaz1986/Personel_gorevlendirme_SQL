-- Dilim 77: sp_atama_ikame (039 gövdesi) + @sadece_gun; sp_talep_denetim. Sınanmadı (sunucu yok; CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_atama_ikame
    @talep_id INT,
    @eski     NVARCHAR(50),
    @yeni     NVARCHAR(50),
    @bastan   DATE = NULL,
    @karar    VARCHAR(10) = 'REDDET',
    @neden    NVARCHAR(300) = NULL,
    @sadece_gun DATE = NULL        -- Dilim 77: verilirse yalnız bu günün atamaları değişir (@bastan yok sayılır)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'İkame yalnız Merkez Yönetici tarafından yapılır.', 1;
    SET @eski = LTRIM(RTRIM(ISNULL(@eski, N''))); SET @yeni = LTRIM(RTRIM(ISNULL(@yeni, N'')));
    SET @karar = UPPER(LTRIM(RTRIM(ISNULL(@karar, 'REDDET'))));
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @karar NOT IN ('REDDET','CIKAR') THROW 50024, N'Karar REDDET ya da CIKAR olmalı.', 1;
    IF @eski = @yeni THROW 50024, N'Eski ve yeni kişi aynı olamaz.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @yeni AND aktif = 1) THROW 50024, N'Yeni kişi kadroda yok ya da pasif.', 1;
    SET @bastan = ISNULL(@sadece_gun, ISNULL(@bastan, CAST(SYSDATETIME() AS DATE)));
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50), @eski_ad NVARCHAR(200), @yeni_ad NVARCHAR(200);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talepte ikame yapılır.', 1;
    SELECT @eski_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @eski;
    SELECT @yeni_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @yeni;
    CREATE TABLE #m (atama_id INT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #m (atama_id, tarih, zaman)
    SELECT id, tarih, zaman_dilimi FROM gorev.atamalar WITH (UPDLOCK) WHERE talep_id = @talep_id AND sicil_no = @eski AND durum = 'AKTIF' AND tarih >= @bastan AND (@sadece_gun IS NULL OR tarih = @sadece_gun);
    -- Başka göreve atanıp çıkarılmış kişinin eksik kalan günleri (Dilim 54): eski kişi zaten çıkarılmıştır, yalnız yeni kişi atanır.
    DECLARE @baska BIT = 0;
    IF NOT EXISTS (SELECT 1 FROM #m)
    BEGIN
        INSERT INTO #m (atama_id, tarih, zaman)
        SELECT a.id, a.tarih, a.zaman_dilimi FROM gorev.atamalar a WITH (UPDLOCK)
        JOIN gorev.talep_gunleri g ON g.talep_id = a.talep_id AND g.tarih = a.tarih AND g.zaman_dilimi = a.zaman_dilimi
        WHERE a.talep_id = @talep_id AND a.sicil_no = @eski AND a.durum = 'CIKARILDI' AND (a.cikaran_talep_id IS NOT NULL OR a.cikarma_nedeni LIKE N'Yönetici çıkardı:%' OR a.cikarma_nedeni LIKE N'İzin onaylandı:%') AND a.tarih >= @bastan AND (@sadece_gun IS NULL OR a.tarih = @sadece_gun)
          AND (SELECT COUNT(*) FROM gorev.atamalar z WHERE z.talep_id = a.talep_id AND z.tarih = a.tarih AND z.zaman_dilimi = a.zaman_dilimi AND z.durum = 'AKTIF') < g.kisi_sayisi;
        IF EXISTS (SELECT 1 FROM #m) SET @baska = 1;
    END;
    IF @durum = 'ONAY_BEKLIYOR' AND @baska = 0 THROW 50024, N'Yalnız atama yapılmış talepte ikame yapılır.', 1;
    IF NOT EXISTS (SELECT 1 FROM #m) THROW 50024, N'Eski kişinin bu talepte değiştirilecek aktif ataması yok.', 1;
    DECLARE @json NVARCHAR(MAX) = (SELECT @yeni AS sicil, CONVERT(CHAR(10), tarih, 23) AS tarih, zaman FROM #m ORDER BY tarih FOR JSON PATH);
    IF @karar = 'REDDET' AND EXISTS (SELECT 1 FROM gorev.fn_atama_cakisma(@talep_id, @json))
    BEGIN
        DECLARE @mesaj NVARCHAR(500) = N'Çakışma var: ' + ISNULL(STUFF((SELECT TOP (5) N'; ' + @yeni_ad + N' ' + CONVERT(CHAR(10), c.tarih, 104) + N' (' + t.kod + N')'
            FROM gorev.fn_atama_cakisma(@talep_id, @json) c JOIN gorev.talepler t ON t.id = c.cakisan_talep_id ORDER BY c.tarih
            FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'');
        THROW 50030, @mesaj, 1;
    END;
    IF @baska = 0
    UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'İkame: ' + @yeni_ad + ISNULL(N' (' + @neden + N')', N''), 300)
    FROM gorev.atamalar a JOIN #m m ON m.atama_id = a.id;
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id) WHERE id = @talep_id;
    CREATE TABLE #r (talep_id INT, durum VARCHAR(20), atanan INT, cikarilan INT, uyari NVARCHAR(200) NULL);
    INSERT INTO #r EXEC gorev.sp_atama_onayla @talep_id, @json, @karar;
    DECLARE @n INT = (SELECT COUNT(*) FROM #m);
    IF @baska = 0
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@eski, 'IKAME_CIKTI', LEFT(@kod + N' görevinden ikame ile çıkarıldınız (' + @yeni_ad + N' atandı).', 500), @talep_id);
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@yeni, 'IKAME_ATANDI', LEFT(@kod + N' görevine ikame olarak atandınız (' + @eski_ad + N' yerine, ' + CAST(@n AS NVARCHAR(10)) + N' kişi-gün).', 500), @talep_id);
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'IKAME', LEFT(@kod + N': ' + @eski_ad + N' yerine ' + @yeni_ad + N' atandı (' + CAST(@n AS NVARCHAR(10)) + N' kişi-gün).', 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ATAMA_IKAME', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @eski, N' -> ', @yeni, N' ', @n, N' kişi-gün', CASE WHEN @sadece_gun IS NULL THEN N'' ELSE N' (yalnız ' + CONVERT(CHAR(10), @sadece_gun, 104) + N')' END), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, @n AS degisen, (SELECT TOP (1) cikarilan FROM #r) AS cikarilan, (SELECT TOP (1) uyari FROM #r) AS uyari FROM gorev.talepler WHERE id = @talep_id;
END;
GO

-- Dilim 77: Görev bazlı tam denetim günlüğü (yalnız Yönetici). Talebin kendi, revize, atama ve çıkarma kayıtlarını tek zaman çizelgesinde birleştirir.
CREATE OR ALTER PROCEDURE gorev.sp_talep_denetim
    @talep_id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Görev denetim günlüğünü yalnız Merkez Yönetici görür.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @talep_id) THROW 50024, N'Talep bulunamadı.', 1;
    SELECT TOP (500) z.zaman, z.kullanici, z.olay, z.ayrinti FROM (
        SELECT l.zaman, l.kullanici, l.islem AS olay, l.ayrinti
        FROM gorev.islem_log l WHERE l.nesne = N'talepler' AND l.nesne_id = CAST(@talep_id AS NVARCHAR(60))
        UNION ALL
        SELECT l.zaman, l.kullanici, l.islem, l.ayrinti
        FROM gorev.islem_log l JOIN gorev.revize_talepleri r ON r.talep_id = @talep_id AND l.nesne = N'revize_talepleri' AND l.nesne_id = CAST(r.id AS NVARCHAR(60))
        UNION ALL
        SELECT MIN(a.olusturma), a.atayan_hesap, N'ATAMA',
               MAX(p.adi_soyadi) + N' · ' + CAST(COUNT(*) AS NVARCHAR(10)) + N' gün (' + CONVERT(CHAR(10), MIN(a.tarih), 104) + N' – ' + CONVERT(CHAR(10), MAX(a.tarih), 104) + N')'
        FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no
        WHERE a.talep_id = @talep_id GROUP BY a.sicil_no, a.atayan_hesap, DATEDIFF(MINUTE, 0, a.olusturma)
        UNION ALL
        SELECT MIN(a.cikarma_tarihi), a.cikaran_hesap, N'ATAMA_CIKARMA',
               MAX(p.adi_soyadi) + N' · ' + CAST(COUNT(*) AS NVARCHAR(10)) + N' gün (' + CONVERT(CHAR(10), MIN(a.tarih), 104) + N' – ' + CONVERT(CHAR(10), MAX(a.tarih), 104) + N')' + ISNULL(N' · ' + MAX(a.cikarma_nedeni), N'')
        FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no
        WHERE a.talep_id = @talep_id AND a.durum = 'CIKARILDI' AND a.cikarma_tarihi IS NOT NULL
        GROUP BY a.sicil_no, a.cikaran_hesap, DATEDIFF(MINUTE, 0, a.cikarma_tarihi)
    ) z ORDER BY z.zaman DESC;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'52', N'Dilim 77: tek günlük ikame, görev denetim günlüğü');
GO
