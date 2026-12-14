-- Dilim 80: atama ufku kesintisiz görev kuralında hafta sonu boşlukları görmezden gelinir (049 gövdesi + @hs). Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_atama_onayla
    @talep_id      INT,
    @atamalar_json NVARCHAR(MAX),
    @karar         VARCHAR(10) = 'REDDET'
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atama yalnız Merkez Yönetici tarafından yapılır.', 1;
    SET @karar = UPPER(LTRIM(RTRIM(ISNULL(@karar, 'REDDET'))));
    IF @karar NOT IN ('REDDET','CIKAR') THROW 50024, N'Karar REDDET ya da CIKAR olmalı.', 1;

    CREATE TABLE #n (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    DECLARE @gecersiz INT;
    SELECT @gecersiz = COUNT(*) FROM OPENJSON(@atamalar_json) WITH (tarih NVARCHAR(10) '$.tarih', sicil NVARCHAR(50) '$.sicil') j
    WHERE TRY_CONVERT(DATE, j.tarih, 23) IS NULL OR LEN(LTRIM(RTRIM(ISNULL(j.sicil, N'')))) = 0;
    IF @gecersiz > 0 THROW 50024, N'Atama listesinde geçersiz tarih ya da sicil var.', 1;
    INSERT INTO #n (sicil, tarih, zaman)
    SELECT LTRIM(RTRIM(j.sicil)), TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(ISNULL(j.zaman, ''))))
    FROM OPENJSON(@atamalar_json) WITH (sicil NVARCHAR(50) '$.sicil', tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman') j;
    IF NOT EXISTS (SELECT 1 FROM #n) THROW 50024, N'En az bir atama seçin.', 1;
    IF EXISTS (SELECT 1 FROM #n WHERE zaman NOT IN ('TAM','OO','OS')) THROW 50024, N'Zaman dilimi TAM, OO ya da OS olmalı.', 1;
    IF EXISTS (SELECT sicil, tarih, zaman FROM #n GROUP BY sicil, tarih, zaman HAVING COUNT(*) > 1) THROW 50024, N'Aynı kişi aynı gün ve dilime birden fazla kez seçilmiş.', 1;
    IF EXISTS (SELECT 1 FROM #n a JOIN #n b ON a.sicil = b.sicil AND a.tarih = b.tarih AND a.zaman = 'TAM' AND b.zaman <> 'TAM')
        THROW 50024, N'Aynı kişiye aynı güne tam gün ile yarım gün birlikte atanamaz.', 1;
    IF EXISTS (SELECT 1 FROM #n x WHERE NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = x.sicil AND p.aktif = 1))
        THROW 50024, N'Seçilen kişilerden biri kadroda yok ya da pasif.', 1;

    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sorumlu NVARCHAR(50);
    SELECT @durum = durum, @kod = kod, @sorumlu = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI') THROW 50024, N'Bu durumdaki talebe atama yapılamaz.', 1;
    IF EXISTS (SELECT 1 FROM #n x WHERE NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep_id AND g.tarih = x.tarih AND g.zaman_dilimi = x.zaman))
        THROW 50024, N'Seçilen gün/dilim talepte yok.', 1;
    -- İleriye dönük atama ufku: bugünden itibaren en fazla ATAMA_UFKU_GUN (14) gün (Dilim 16).
    -- Dilim 71 istisnası: başlangıcı bu pencerede olan ve ARA VERMEDEN (takvim günleri bitişik) devam eden görev bölünmesin diye
    -- pencereyi aşan günlerine de atama yapılabilir. Aralarında boşluk bulunan (parçalı) görevde pencere sonrası parçalara atama yine engellenir.
    DECLARE @ufuk INT = ISNULL((SELECT TRY_CAST(deger AS INT) FROM gorev.sistem_ayarlari WHERE anahtar = N'ATAMA_UFKU_GUN'), 14);
    DECLARE @sinir DATE = DATEADD(DAY, @ufuk, CAST(SYSDATETIME() AS DATE));
    IF EXISTS (SELECT 1 FROM #n WHERE tarih > @sinir)
    BEGIN
        DECLARE @ilk DATE, @son DATE, @gun_say INT;
        SELECT @ilk = MIN(tarih), @son = MAX(tarih), @gun_say = COUNT(DISTINCT tarih) FROM gorev.talep_gunleri WHERE talep_id = @talep_id;
        -- Dilim 80: yalnız hafta sonu (Cumartesi/Pazar) günleriyle bölünmüş görev de kesintisiz sayılır (Cuma + Pazartesi gibi).
        DECLARE @hs INT = (SELECT COUNT(*) FROM (SELECT TOP (DATEDIFF(DAY, @ilk, @son) + 1) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @ilk) AS gun FROM sys.all_objects a CROSS JOIN sys.all_objects b) t
                           WHERE DATEDIFF(DAY, '19000101', t.gun) % 7 IN (5, 6) AND NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep_id AND g.tarih = t.gun));
        IF @gun_say + @hs <> DATEDIFF(DAY, @ilk, @son) + 1
            THROW 50024, N'Atama ufku aşıldı: görev kesintisiz değil (günler arasında boşluk var); sınırdan sonraki günlere atama yapılamaz. Sınır içindeki günlere atayın, kalanı sonra atayın.', 1;
        IF @ilk > @sinir
            THROW 50024, N'Atama ufku aşıldı: görevin başlangıcı atama sınırının (bugünden itibaren en fazla ileri gün) dışında; daha ileri tarihe atama yapılamaz.', 1;
    END;
    -- kapasite: dilim başına istenen kişi sayısı
    IF EXISTS (SELECT 1 FROM gorev.talep_gunleri g
               CROSS APPLY (SELECT COUNT(*) AS yeni FROM #n x WHERE x.tarih = g.tarih AND x.zaman = g.zaman_dilimi) y
               CROSS APPLY (SELECT COUNT(*) AS mevcut FROM gorev.atamalar a WITH (UPDLOCK) WHERE a.talep_id = g.talep_id AND a.tarih = g.tarih AND a.zaman_dilimi = g.zaman_dilimi AND a.durum = 'AKTIF') m
               WHERE g.talep_id = @talep_id AND y.yeni > 0 AND y.yeni + m.mevcut > g.kisi_sayisi)
        THROW 50024, N'Bir gün/dilimde istenen kişi sayısı aşılıyor.', 1;
    IF EXISTS (SELECT 1 FROM #n x JOIN gorev.atamalar a WITH (UPDLOCK) ON a.talep_id = @talep_id AND a.sicil_no = x.sicil AND a.tarih = x.tarih AND a.durum = 'AKTIF'
               AND (a.zaman_dilimi = 'TAM' OR x.zaman = 'TAM' OR a.zaman_dilimi = x.zaman))
        THROW 50024, N'Seçilen kişi bu talepte aynı gün zaten atanmış.', 1;

    -- çakışmalar (başka talepler)
    CREATE TABLE #cak (atama_id INT NOT NULL, sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, cakisan_talep_id INT NOT NULL);
    INSERT INTO #cak (atama_id, sicil, tarih, cakisan_talep_id)
    SELECT c.atama_id, MIN(c.sicil), MIN(c.tarih), MIN(c.cakisan_talep_id) FROM gorev.fn_atama_cakisma(@talep_id, @atamalar_json) c GROUP BY c.atama_id;
    UPDATE a SET a.durum = a.durum FROM gorev.atamalar a WITH (UPDLOCK) JOIN #cak c ON c.atama_id = a.id;
    IF EXISTS (SELECT 1 FROM #cak) AND @karar = 'REDDET'
    BEGIN
        DECLARE @mesaj NVARCHAR(500) = N'Çakışma var: ' + ISNULL(STUFF((SELECT TOP (5) N'; ' + p.adi_soyadi + N' ' + CONVERT(CHAR(10), c.tarih, 104) + N' (' + t.kod + N')'
            FROM #cak c JOIN gorev.personel p ON p.sicil_no = c.sicil JOIN gorev.talepler t ON t.id = c.cakisan_talep_id ORDER BY c.tarih
            FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'');
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50030, @mesaj, 1;
    END;

    DECLARE @cikarilan INT = (SELECT COUNT(*) FROM #cak);
    IF @cikarilan > 0
    BEGIN
        UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(),
                     cikarma_nedeni = LEFT(N'Yönetici başka göreve atadı: ' + @kod, 300), cikaran_talep_id = @talep_id
        FROM gorev.atamalar a JOIN #cak c ON c.atama_id = a.id;
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        SELECT t.sorumlu_sicil_no, 'CIKARILDI',
               LEFT(t.kod + N': ' + STUFF((SELECT N', ' + p.adi_soyadi + N' ' + CONVERT(CHAR(10), c2.tarih, 104) FROM #cak c2 JOIN gorev.atamalar a2 ON a2.id = c2.atama_id
                    JOIN gorev.personel p ON p.sicil_no = c2.sicil WHERE a2.talep_id = t.id ORDER BY c2.tarih FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N'')
                    + N' görevden çıkarıldı (Yönetici başka göreve atadı: ' + @kod + N').', 500), t.id
        FROM gorev.talepler t WHERE t.id IN (SELECT cakisan_talep_id FROM #cak);
        UPDATE t SET durum = gorev.fn_talep_durum(t.id), guncelleme = SYSDATETIME()
        FROM gorev.talepler t WHERE t.id IN (SELECT cakisan_talep_id FROM #cak) AND t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI');
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        SELECT N'ATAMA_CIKAR', N'atamalar', CAST(c.atama_id AS NVARCHAR(60)), LEFT(CONCAT(c.sicil, N' ', CONVERT(CHAR(10), c.tarih, 23), N' talep ', c.cakisan_talep_id, N' -> ', @kod), 400) FROM #cak c;
    END;

    INSERT INTO gorev.atamalar (talep_id, sicil_no, tarih, zaman_dilimi) SELECT @talep_id, sicil, tarih, zaman FROM #n;
    DECLARE @eklenen INT = @@ROWCOUNT;
    DECLARE @yeni_durum VARCHAR(20) = gorev.fn_talep_durum(@talep_id);
    UPDATE gorev.talepler SET durum = @yeni_durum, guncelleme = SYSDATETIME() WHERE id = @talep_id;
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
    VALUES (@sorumlu, 'ATANDI', LEFT(CONCAT(@kod, N': ', @eklenen, N' kişi-gün ataması yapıldı (', CASE WHEN @yeni_durum = 'TAMAMEN_ATANDI' THEN N'tamamen atandı' ELSE N'kısmen atandı' END, N').'), 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'TALEP_ATAMA', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' atama ', @eklenen, N', çıkarılan ', @cikarilan, N', durum ', @yeni_durum), 400));

    DECLARE @tatil INT = (SELECT COUNT(DISTINCT x.tarih) FROM #n x JOIN gorev.takvim_tatil t ON x.tarih BETWEEN t.baslangic AND t.bitis
                          AND NOT (t.zaman_dilimi <> 'TAM' AND x.zaman <> 'TAM' AND t.zaman_dilimi <> x.zaman));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, @yeni_durum AS durum, @eklenen AS atanan, @cikarilan AS cikarilan,
           CASE WHEN @tatil > 0 THEN CONCAT(@tatil, N' gün tatil/kapalı gün kaydıyla çakışıyor.') ELSE NULL END AS uyari;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'55', N'Dilim 80: ufuk kuralında hafta sonu');
GO
