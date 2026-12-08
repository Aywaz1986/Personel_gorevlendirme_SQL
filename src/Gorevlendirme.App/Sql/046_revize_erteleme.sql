-- Dilim 67 (046): revize ile erteleme. Sorumlu da "yeni ilk gün" ile görevi başka tarihe taşıma revizesi isteyebilir; onayda günler ve atamalar birlikte kayar.
-- Sunucuda SINANMADI (CI sql-test sınar).
-- Dilim 67 (046): revize gün listesi, talebin mevcut günlerinin saf kaydırması mı? Evet ise gün farkını (≠0), değilse NULL döndürür.
CREATE OR ALTER FUNCTION gorev.fn_revize_tasima_farki (@talep INT, @gj NVARCHAR(MAX))
RETURNS INT
AS
BEGIN
    IF @gj IS NULL OR ISJSON(@gj) = 0 RETURN NULL;
    DECLARE @fark INT;
    WITH y AS (SELECT ROW_NUMBER() OVER (ORDER BY TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman)))) AS rn, TRY_CONVERT(DATE, j.tarih, 23) AS tarih, UPPER(LTRIM(RTRIM(j.zaman))) AS zaman, j.kisi
               FROM OPENJSON(@gj) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman', kisi INT '$.kisi') j),
         g AS (SELECT ROW_NUMBER() OVER (ORDER BY tarih, zaman_dilimi) AS rn, tarih, zaman_dilimi AS zaman, kisi_sayisi AS kisi FROM gorev.talep_gunleri WHERE talep_id = @talep)
    SELECT @fark = CASE WHEN COUNT(*) = 0 OR SUM(CASE WHEN g.rn IS NULL OR y.rn IS NULL OR y.tarih IS NULL OR g.zaman <> y.zaman COLLATE DATABASE_DEFAULT OR g.kisi <> y.kisi THEN 1 ELSE 0 END) > 0 THEN NULL
                        WHEN MIN(DATEDIFF(DAY, g.tarih, y.tarih)) = MAX(DATEDIFF(DAY, g.tarih, y.tarih)) AND MIN(DATEDIFF(DAY, g.tarih, y.tarih)) <> 0 THEN MIN(DATEDIFF(DAY, g.tarih, y.tarih)) END
    FROM g FULL JOIN y ON y.rn = g.rn;
    RETURN @fark;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_revize_fazlalik
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    DECLARE @talep INT, @gj NVARCHAR(MAX);
    SELECT @talep = talep_id, @gj = gunler_json FROM gorev.revize_talepleri WHERE id = @id;
    IF @talep IS NULL THROW 50024, N'Revize bulunamadı.', 1;
    CREATE TABLE #y (tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL, kisi INT NOT NULL);
    IF @gj IS NOT NULL
        INSERT INTO #y (tarih, zaman, kisi)
        SELECT TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman))), j.kisi FROM OPENJSON(@gj) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman', kisi INT '$.kisi') j;
    IF @gj IS NULL BEGIN SELECT TOP (0) CAST(0 AS INT) AS atama_id, CAST(NULL AS CHAR(10)) AS tarih, CAST(NULL AS VARCHAR(3)) AS zaman, CAST(NULL AS NVARCHAR(50)) AS sicil_no, CAST(NULL AS NVARCHAR(200)) AS adi_soyadi, CAST(0 AS INT) AS atanmis, CAST(0 AS INT) AS yeni, CAST(0 AS INT) AS fazla; RETURN; END;
    SELECT a.id AS atama_id, CONVERT(CHAR(10), a.tarih, 23) AS tarih, a.zaman_dilimi AS zaman, a.sicil_no, p.adi_soyadi, m.n AS atanmis, ISNULL(y.kisi, 0) AS yeni, m.n - ISNULL(y.kisi, 0) AS fazla
    FROM gorev.atamalar a
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    CROSS APPLY (SELECT COUNT(*) AS n FROM gorev.atamalar a2 WHERE a2.talep_id = a.talep_id AND a2.tarih = a.tarih AND a2.zaman_dilimi = a.zaman_dilimi AND a2.durum = 'AKTIF') m
    LEFT JOIN #y y ON y.tarih = a.tarih AND y.zaman = a.zaman_dilimi
    WHERE a.talep_id = @talep AND a.durum = 'AKTIF' AND m.n > ISNULL(y.kisi, 0)
      AND gorev.fn_revize_tasima_farki(@talep, @gj) IS NULL   -- saf tarih kaydırma (erteleme): kişiler kaldırılmaz, birlikte taşınır
    ORDER BY a.tarih, a.zaman_dilimi, p.adi_soyadi;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_revize_uygula
    @id INT,
    @ozet NVARCHAR(500) = NULL OUTPUT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @@NESTLEVEL < 2 THROW 50023, N'Bu yordam doğrudan çağrılamaz.', 1;
    DECLARE @talep INT, @gm NVARCHAR(1000), @nt NVARCHAR(1000), @sb TIME(0), @sbit TIME(0), @gj NVARCHAR(MAX), @durum VARCHAR(15), @kod NVARCHAR(20), @tkod NVARCHAR(20), @sahip NVARCHAR(50), @yeni_sor NVARCHAR(50), @rneden NVARCHAR(300);
    SELECT @talep = r.talep_id, @rneden = r.neden, @gm = r.gorev_metni, @nt = r.nitelik, @sb = r.saat_baslangic, @sbit = r.saat_bitis, @gj = r.gunler_json, @durum = r.durum, @kod = r.kod, @yeni_sor = r.yeni_sorumlu_sicil
    FROM gorev.revize_talepleri r WITH (UPDLOCK) WHERE r.id = @id;
    IF @talep IS NULL THROW 50024, N'Revize bulunamadı.', 1;
    IF @durum <> 'BEKLIYOR' THROW 50024, N'Bu revize artık beklemiyor.', 1;
    SELECT @tkod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep;
    IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @talep AND durum IN ('KISMEN_ATANDI','TAMAMEN_ATANDI')) THROW 50024, N'Talep artık revize edilebilir durumda değil.', 1;
    -- Dilim 67: gün listesi mevcut günlerin saf kaydırması ise (erteleme/öne alma) atamalar kişileriyle birlikte taşınır.
    DECLARE @fark INT = gorev.fn_revize_tasima_farki(@talep, @gj);
    IF @fark IS NOT NULL
    BEGIN
        DECLARE @yeni_ilk DATE = DATEADD(DAY, @fark, (SELECT ilk_tarih FROM gorev.talepler WHERE id = @talep)), @tneden NVARCHAR(300) = CASE WHEN LEN(ISNULL(@rneden, N'')) >= 3 THEN @rneden ELSE N'Revize ' + @kod END;
        CREATE TABLE #tasi (talep_id INT, durum VARCHAR(20), fark INT, cakisan INT);
        INSERT INTO #tasi EXEC gorev.sp_talep_tasi @talep, @yeni_ilk, @tneden;
        SET @ozet = CASE WHEN (SELECT TOP 1 cakisan FROM #tasi) > 0 THEN CONCAT(N'Görev taşındı; ', (SELECT TOP 1 cakisan FROM #tasi), N' atama yeni tarihte çakıştığı için çıkarıldı: Görevi yönet''ten elle atayın.') ELSE N'Görev yeni tarihe taşındı; atamalar birlikte kaydırıldı.' END;
        SET @gj = NULL;
    END;
    IF @gj IS NOT NULL
    BEGIN
        CREATE TABLE #y (tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL, kisi INT NOT NULL);
        INSERT INTO #y (tarih, zaman, kisi)
        SELECT TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman))), j.kisi FROM OPENJSON(@gj) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman', kisi INT '$.kisi') j;
        IF EXISTS (SELECT 1 FROM gorev.talep_gunleri g
                   LEFT JOIN #y y ON y.tarih = g.tarih AND y.zaman = g.zaman_dilimi
                   CROSS APPLY (SELECT COUNT(*) AS n FROM gorev.atamalar a WHERE a.talep_id = g.talep_id AND a.tarih = g.tarih AND a.zaman_dilimi = g.zaman_dilimi AND a.durum = 'AKTIF') m
                   WHERE g.talep_id = @talep AND m.n > ISNULL(y.kisi, 0))
            THROW 50024, N'Bir gün/dilimde atanmış kişi sayısı yeni kişi sayısından fazla (ya da gün kaldırılıyor); önce kişileri görevden çıkarın.', 1;
        DELETE g FROM gorev.talep_gunleri g WHERE g.talep_id = @talep AND NOT EXISTS (SELECT 1 FROM #y y WHERE y.tarih = g.tarih AND y.zaman = g.zaman_dilimi);
        UPDATE g SET kisi_sayisi = y.kisi FROM gorev.talep_gunleri g JOIN #y y ON y.tarih = g.tarih AND y.zaman = g.zaman_dilimi WHERE g.talep_id = @talep;
        CREATE TABLE #yeni (tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
        INSERT INTO #yeni (tarih, zaman)
        SELECT y.tarih, y.zaman FROM #y y WHERE NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep AND g.tarih = y.tarih AND g.zaman_dilimi = y.zaman);
        INSERT INTO gorev.talep_gunleri (talep_id, tarih, zaman_dilimi, kisi_sayisi)
        SELECT @talep, y.tarih, y.zaman, y.kisi FROM #y y WHERE NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep AND g.tarih = y.tarih AND g.zaman_dilimi = y.zaman);
        UPDATE gorev.talepler SET ilk_tarih = (SELECT MIN(tarih) FROM #y), son_tarih = (SELECT MAX(tarih) FROM #y) WHERE id = @talep;

        -- Süre uzatma: görevde zaten aktif atamalı kişiler eklenen günlere otomatik atanır (atlananlar özette bildirilir).
        -- Atlama nedenleri: onaylı izin / aktif rapor, başka görevde aktif atama (kimse görevinden çıkarılmaz), gün kapasitesi.
        IF EXISTS (SELECT 1 FROM #yeni)
        BEGIN
            CREATE TABLE #kisi (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY);
            INSERT INTO #kisi (sicil)
            SELECT DISTINCT a.sicil_no FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no AND p.aktif = 1
            WHERE a.talep_id = @talep AND a.durum = 'AKTIF';
            CREATE TABLE #adayuz (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL, sira INT NULL);
            INSERT INTO #adayuz (sicil, tarih, zaman)
            SELECT k.sicil, n.tarih, n.zaman FROM #kisi k CROSS JOIN #yeni n;
            DECLARE @aday INT = (SELECT COUNT(*) FROM #adayuz), @eklenen INT = 0;
            DELETE d FROM #adayuz d WHERE EXISTS (
                SELECT 1 FROM gorev.izin_talepleri it
                JOIN gorev.izin_gunleri ig ON ig.izin_id = it.id AND ig.tarih = d.tarih AND ig.durum = 'ONAYLI'
                     AND (ig.zaman_dilimi = 'TAM' OR d.zaman = 'TAM' OR ig.zaman_dilimi = d.zaman)
                WHERE it.sicil_no = d.sicil AND it.durum = 'ONAYLANDI')
              OR EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = d.sicil AND r.durum = 'AKTIF' AND d.tarih BETWEEN r.ilk_tarih AND r.son_tarih)
              OR EXISTS (SELECT 1 FROM gorev.atamalar a2 WHERE a2.sicil_no = d.sicil AND a2.tarih = d.tarih AND a2.durum = 'AKTIF' AND a2.talep_id <> @talep
                         AND (a2.zaman_dilimi = 'TAM' OR d.zaman = 'TAM' OR a2.zaman_dilimi = d.zaman));
            UPDATE d SET sira = s.rn FROM #adayuz d
            JOIN (SELECT sicil, tarih, zaman, ROW_NUMBER() OVER (PARTITION BY tarih, zaman ORDER BY sicil) AS rn FROM #adayuz) s
              ON s.sicil = d.sicil AND s.tarih = d.tarih AND s.zaman = d.zaman;
            INSERT INTO gorev.atamalar (talep_id, sicil_no, tarih, zaman_dilimi)
            SELECT @talep, d.sicil, d.tarih, d.zaman FROM #adayuz d
            JOIN gorev.talep_gunleri g ON g.talep_id = @talep AND g.tarih = d.tarih AND g.zaman_dilimi = d.zaman
            WHERE d.sira <= g.kisi_sayisi;
            SET @eklenen = @@ROWCOUNT;
            IF @eklenen > 0
                INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
                SELECT DISTINCT a.sicil_no, 'GOREV_UZATILDI', LEFT(@tkod + N' görevi uzatıldı; yeni günlere atandınız.', 500), @talep
                FROM gorev.atamalar a JOIN #yeni n ON n.tarih = a.tarih AND n.zaman = a.zaman_dilimi
                WHERE a.talep_id = @talep AND a.durum = 'AKTIF';
            SET @ozet = CASE WHEN @aday = 0 THEN NULL
                             ELSE CONCAT(@eklenen, N' atama yeni günlere otomatik yapıldı',
                                         CASE WHEN @aday > @eklenen THEN CONCAT(N'; ', @aday - @eklenen, N' atama yapılamadı (izin/rapor, başka görev ya da kapasite): Görevi yönet''ten elle atayın') ELSE N'' END, N'.') END;
            INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
            VALUES (N'REVIZE_OTO_ATAMA', N'talepler', CAST(@talep AS NVARCHAR(60)), LEFT(CONCAT(@tkod, N' aday=', @aday, N' atanan=', @eklenen), 400));
        END;
    END;
    UPDATE gorev.talepler SET gorev_metni = ISNULL(@gm, gorev_metni), nitelik = ISNULL(@nt, nitelik),
           saat_baslangic = ISNULL(@sb, saat_baslangic), saat_bitis = ISNULL(@sbit, saat_bitis),
           durum = gorev.fn_talep_durum(@talep), guncelleme = SYSDATETIME()
    WHERE id = @talep;
    IF @yeni_sor IS NOT NULL AND @yeni_sor <> @sahip
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @yeni_sor AND aktif = 1) THROW 50024, N'Yeni sorumlu kadroda yok ya da pasif.', 1;
        DECLARE @eski_ad NVARCHAR(200) = (SELECT adi_soyadi FROM gorev.personel WHERE sicil_no = @sahip), @yeni_ad NVARCHAR(200) = (SELECT adi_soyadi FROM gorev.personel WHERE sicil_no = @yeni_sor);
        UPDATE gorev.talepler SET sorumlu_sicil_no = @yeni_sor, guncelleme = SYSDATETIME() WHERE id = @talep;
        INSERT INTO gorev.sorumlu_devir (talep_id, eski_sicil, yeni_sicil, neden) VALUES (@talep, @sahip, @yeni_sor, LEFT(N'Revize ' + @kod, 300));
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@yeni_sor, 'SORUMLU_DEVIR', LEFT(@tkod + N' talebinin sorumluluğu size devredildi (önceki: ' + ISNULL(@eski_ad, @sahip) + N').', 500), @talep);
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'SORUMLU_DEVIR', LEFT(@tkod + N' talebinin sorumluluğu ' + ISNULL(@yeni_ad, @yeni_sor) + N' kişisine devredildi.', 500), @talep);
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SORUMLU_DEVIR', N'talepler', CAST(@talep AS NVARCHAR(60)), LEFT(CONCAT(@tkod, N' ', @sahip, N' -> ', @yeni_sor, N' (revize ', @kod, N')'), 400));
        SET @sahip = @yeni_sor;   -- sonraki 'revize uygulandı' bildirimi yeni sorumluya gider
    END;
    UPDATE gorev.revize_talepleri SET durum = 'ONAYLANDI', karar_hesap = ORIGINAL_LOGIN(), karar_tarihi = SYSDATETIME() WHERE id = @id;
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'REVIZE_ONAY', LEFT(@tkod + N' revizesi (' + @kod + N') uygulandı.', 500), @talep);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'REVIZE_UYGULA', N'revize_talepleri', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @tkod), 400));
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'46', N'Dilim 67: revize ile erteleme (fn_revize_tasima_farki)');
GO
