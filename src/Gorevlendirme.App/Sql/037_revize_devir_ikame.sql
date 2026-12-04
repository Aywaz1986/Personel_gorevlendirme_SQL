-- 037: Revizede sorumlu devri + başka göreve atanan kişinin eski görevinin ikame listesine düşmesi (Dilim 54).
-- 1) revize_talepleri.yeni_sorumlu_sicil: Sorumlu revize isterken görevi başka bir Proje Sorumlusuna devretmeyi de isteyebilir; Yönetici onayında (ya da kendi isteğinde) uygulanır.
-- 2) fn_ikame_bekleyenler: 'BASKA_GOREV' nedeni — çakışmada "çıkar ve yeni göreve ata" ile çıkarılan atama, o gün/dilim hâlâ eksikse ikame bekler; sp_atama_ikame bu satırları da çözer.
-- Sınanmadı (SQL Server gerekir): RevizeTests, EpostaTaslakTests dışında Dilim54Tests.
IF COL_LENGTH(N'gorev.revize_talepleri', N'yeni_sorumlu_sicil') IS NULL
    ALTER TABLE gorev.revize_talepleri ADD yeni_sorumlu_sicil NVARCHAR(50) NULL CONSTRAINT FK_revize_yeni_sorumlu REFERENCES gorev.personel (sicil_no);
GO

CREATE OR ALTER PROCEDURE gorev.sp_revize_iste
    @talep_id       INT,
    @gorev_metni    NVARCHAR(1000) = NULL,
    @nitelik        NVARCHAR(MAX) = NULL,
    @saat_baslangic VARCHAR(5) = NULL,
    @saat_bitis     VARCHAR(5) = NULL,
    @gunler_json    NVARCHAR(MAX) = NULL,
    @neden          NVARCHAR(300) = NULL,
    @yeni_sorumlu   NVARCHAR(50) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @gorev_metni = NULLIF(LTRIM(RTRIM(ISNULL(@gorev_metni, N''))), N'');
    SET @nitelik = NULLIF(LTRIM(RTRIM(ISNULL(@nitelik, N''))), N'');
    IF LEN(ISNULL(@nitelik, N'')) > 1000 THROW 50024, N'Saha / Operasyon Notu 1000 karakteri geçemez.', 1;
    SET @saat_baslangic = NULLIF(LTRIM(RTRIM(ISNULL(@saat_baslangic, ''))), '');
    SET @saat_bitis = NULLIF(LTRIM(RTRIM(ISNULL(@saat_bitis, ''))), '');
    SET @gunler_json = NULLIF(LTRIM(RTRIM(ISNULL(@gunler_json, N''))), N'');
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    SET @yeni_sorumlu = NULLIF(LTRIM(RTRIM(ISNULL(@yeni_sorumlu, N''))), N'');
    IF @gorev_metni IS NULL AND @nitelik IS NULL AND @saat_baslangic IS NULL AND @saat_bitis IS NULL AND @gunler_json IS NULL AND @yeni_sorumlu IS NULL THROW 50024, N'Değiştirilecek en az bir alan gerekli.', 1;
    DECLARE @sb TIME(0) = TRY_CONVERT(TIME(0), @saat_baslangic), @sbit TIME(0) = TRY_CONVERT(TIME(0), @saat_bitis);
    IF (@saat_baslangic IS NOT NULL AND @sb IS NULL) OR (@saat_bitis IS NOT NULL AND @sbit IS NULL) THROW 50024, N'Saat biçimi SS:DD olmalı.', 1;
    IF @gunler_json IS NOT NULL
    BEGIN
        IF ISJSON(@gunler_json) = 0 THROW 50024, N'Gün listesi geçersiz.', 1;
        DECLARE @gecersiz INT, @sayi INT, @aralik INT, @tekrar INT;
        SELECT @gecersiz = SUM(CASE WHEN TRY_CONVERT(DATE, j.tarih, 23) IS NULL OR UPPER(LTRIM(RTRIM(ISNULL(j.zaman, '')))) NOT IN ('TAM','OO','OS') OR j.kisi IS NULL OR j.kisi NOT BETWEEN 1 AND 500 THEN 1 ELSE 0 END), @sayi = COUNT(*)
        FROM OPENJSON(@gunler_json) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman', kisi INT '$.kisi') j;
        IF ISNULL(@sayi, 0) = 0 THROW 50024, N'En az bir gün gerekli.', 1;
        IF @gecersiz > 0 THROW 50024, N'Gün listesinde geçersiz tarih, dilim ya da kişi sayısı var.', 1;
        SELECT @aralik = DATEDIFF(DAY, MIN(TRY_CONVERT(DATE, j.tarih, 23)), MAX(TRY_CONVERT(DATE, j.tarih, 23)))
        FROM OPENJSON(@gunler_json) WITH (tarih NVARCHAR(10) '$.tarih') j;
        IF @aralik > 92 THROW 50024, N'Talep en fazla 93 günü kapsayabilir.', 1;
        SELECT @tekrar = COUNT(*) FROM (SELECT j.tarih, UPPER(LTRIM(RTRIM(j.zaman))) AS z FROM OPENJSON(@gunler_json) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman') j GROUP BY j.tarih, UPPER(LTRIM(RTRIM(j.zaman))) HAVING COUNT(*) > 1) d;
        IF @tekrar > 0 THROW 50024, N'Aynı gün/dilim birden fazla kez yazılmış.', 1;
    END;
    BEGIN TRANSACTION;
    DECLARE @sahip NVARCHAR(50), @durum VARCHAR(20), @kod NVARCHAR(20), @ts TIME(0), @tb TIME(0);
    SELECT @sahip = sorumlu_sicil_no, @durum = durum, @kod = kod, @ts = saat_baslangic, @tb = saat_bitis FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @yeni_sorumlu IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @yeni_sorumlu AND aktif = 1) THROW 50024, N'Yeni sorumlu kadroda yok ya da pasif.', 1;
        IF @yeni_sorumlu = @sahip THROW 50024, N'Yeni sorumlu mevcut sorumluyla aynı.', 1;
    END;
    IF @yon = 0 AND gorev.fn_talep_yetkili(@talep_id) = 0 THROW 50023, N'Yalnızca kendi talebiniz için revize isteyebilirsiniz.', 1;
    IF @durum NOT IN ('KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talep revize edilir (bekleyen talep doğrudan düzenlenir).', 1;
    IF ISNULL(@sb, @ts) >= ISNULL(@sbit, @tb) THROW 50024, N'Bitiş saati başlangıçtan sonra olmalı.', 1;
    IF EXISTS (SELECT 1 FROM gorev.revize_talepleri WHERE talep_id = @talep_id AND durum = 'BEKLIYOR') THROW 50024, N'Bu talepte bekleyen bir revize var; önce onu geri çekin ya da sonuçlandırın.', 1;
    INSERT INTO gorev.revize_talepleri (talep_id, isteyen_sicil, gorev_metni, nitelik, saat_baslangic, saat_bitis, gunler_json, neden, yeni_sorumlu_sicil)
    VALUES (@talep_id, @ben, @gorev_metni, @nitelik, @sb, @sbit, @gunler_json, @neden, @yeni_sorumlu);
    DECLARE @id INT = SCOPE_IDENTITY(), @rkod NVARCHAR(20) = (SELECT kod FROM gorev.revize_talepleri WHERE id = SCOPE_IDENTITY());
    DECLARE @ozet NVARCHAR(500) = NULL;
    IF @yon = 1
        EXEC gorev.sp_revize_uygula @id, @ozet OUTPUT;
    ELSE
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) SELECT sicil_no, 'REVIZE_TALEP', LEFT(@kod + N' için revize istendi (' + @rkod + N').', 500), @talep_id FROM gorev.fn_yonetici_sicilleri();
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'REVIZE_ISTE', N'revize_talepleri', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@rkod, N' ', @kod, CASE WHEN @yon = 1 THEN N' (Yönetici, uygulandı)' ELSE N'' END), 400));
    COMMIT TRANSACTION;
    SELECT @id AS id, @rkod AS kod, durum, @ozet AS uyari FROM gorev.revize_talepleri WHERE id = @id;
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
    DECLARE @talep INT, @gm NVARCHAR(1000), @nt NVARCHAR(1000), @sb TIME(0), @sbit TIME(0), @gj NVARCHAR(MAX), @durum VARCHAR(15), @kod NVARCHAR(20), @tkod NVARCHAR(20), @sahip NVARCHAR(50), @yeni_sor NVARCHAR(50);
    SELECT @talep = r.talep_id, @gm = r.gorev_metni, @nt = r.nitelik, @sb = r.saat_baslangic, @sbit = r.saat_bitis, @gj = r.gunler_json, @durum = r.durum, @kod = r.kod, @yeni_sor = r.yeni_sorumlu_sicil
    FROM gorev.revize_talepleri r WITH (UPDLOCK) WHERE r.id = @id;
    IF @talep IS NULL THROW 50024, N'Revize bulunamadı.', 1;
    IF @durum <> 'BEKLIYOR' THROW 50024, N'Bu revize artık beklemiyor.', 1;
    SELECT @tkod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep;
    IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @talep AND durum IN ('KISMEN_ATANDI','TAMAMEN_ATANDI')) THROW 50024, N'Talep artık revize edilebilir durumda değil.', 1;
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

CREATE OR ALTER PROCEDURE gorev.sp_revize_listele
    @talep_id INT = NULL,
    @durum    VARCHAR(15) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @durum = NULLIF(LTRIM(RTRIM(ISNULL(@durum, ''))), '');
    SELECT TOP (300) r.id, r.kod, r.talep_id, t.kod AS talep_kod, r.durum, ISNULL(p.adi_soyadi, r.isteyen_hesap) AS isteyen, r.neden, r.gorev_metni, r.nitelik,
           CONVERT(CHAR(5), r.saat_baslangic, 108) AS saat_baslangic, CONVERT(CHAR(5), r.saat_bitis, 108) AS saat_bitis, r.gunler_json, r.olusturma, r.ret_nedeni, ys.adi_soyadi AS yeni_sorumlu
    FROM gorev.revize_talepleri r
    JOIN gorev.talepler t ON t.id = r.talep_id
    LEFT JOIN gorev.personel p ON p.sicil_no = r.isteyen_sicil
    LEFT JOIN gorev.personel ys ON ys.sicil_no = r.yeni_sorumlu_sicil
    WHERE (@talep_id IS NULL OR r.talep_id = @talep_id) AND (@durum IS NULL OR r.durum = @durum)
      AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()))
    ORDER BY CASE r.durum WHEN 'BEKLIYOR' THEN 0 ELSE 1 END, r.id DESC;
END;
GO

CREATE OR ALTER FUNCTION gorev.fn_ikame_bekleyenler ()
RETURNS TABLE
AS
RETURN
    SELECT d.talep_id, d.kod, d.sorumlu_sicil_no, d.sicil_no, d.adi_soyadi, d.neden, MIN(d.tarih) AS ilk_tarih, MAX(d.tarih) AS son_tarih, COUNT(*) AS gun
    FROM (
    SELECT a.talep_id, t.kod, t.sorumlu_sicil_no, a.sicil_no, p.adi_soyadi, x.neden, a.tarih
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    CROSS APPLY (SELECT CASE
            WHEN EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = a.sicil_no AND r.durum = 'AKTIF' AND a.tarih BETWEEN r.ilk_tarih AND r.son_tarih) THEN 'RAPOR'
            WHEN p.aktif = 0 OR (p.ayrilis_tarihi IS NOT NULL AND p.ayrilis_tarihi <= a.tarih) THEN 'AYRILDI'
            WHEN NOT EXISTS (SELECT 1 FROM gorev.rol_bolum_eslestirme e WHERE e.bolum = p.bolum)
                 AND NOT EXISTS (SELECT 1 FROM gorev.kullanici_yetki_istisna i WHERE i.sicil_no = p.sicil_no AND i.aktif = 1) THEN 'BIRIM'
            END AS neden) x
    WHERE a.durum = 'AKTIF' AND a.tarih >= CAST(SYSDATETIME() AS DATE) AND t.durum IN ('KISMEN_ATANDI', 'TAMAMEN_ATANDI') AND x.neden IS NOT NULL
    UNION ALL
    -- Başka göreve atanan kişi: çakışmada çıkarılan atama, o gün/dilimde kadro hâlâ eksikse ikame bekler.
    SELECT a.talep_id, t.kod, t.sorumlu_sicil_no, a.sicil_no, p.adi_soyadi, 'BASKA_GOREV', a.tarih
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    JOIN gorev.talep_gunleri g ON g.talep_id = a.talep_id AND g.tarih = a.tarih AND g.zaman_dilimi = a.zaman_dilimi
    WHERE a.durum = 'CIKARILDI' AND a.cikaran_talep_id IS NOT NULL AND a.cikaran_talep_id <> a.talep_id
      AND a.tarih >= CAST(SYSDATETIME() AS DATE) AND t.durum IN ('KISMEN_ATANDI', 'TAMAMEN_ATANDI')
      AND (SELECT COUNT(*) FROM gorev.atamalar z WHERE z.talep_id = a.talep_id AND z.tarih = a.tarih AND z.zaman_dilimi = a.zaman_dilimi AND z.durum = 'AKTIF') < g.kisi_sayisi
    ) d
    GROUP BY d.talep_id, d.kod, d.sorumlu_sicil_no, d.sicil_no, d.adi_soyadi, d.neden;
GO

CREATE OR ALTER PROCEDURE gorev.sp_atama_ikame
    @talep_id INT,
    @eski     NVARCHAR(50),
    @yeni     NVARCHAR(50),
    @bastan   DATE = NULL,
    @karar    VARCHAR(10) = 'REDDET',
    @neden    NVARCHAR(300) = NULL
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
    SET @bastan = ISNULL(@bastan, CAST(SYSDATETIME() AS DATE));
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50), @eski_ad NVARCHAR(200), @yeni_ad NVARCHAR(200);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talepte ikame yapılır.', 1;
    SELECT @eski_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @eski;
    SELECT @yeni_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @yeni;
    CREATE TABLE #m (atama_id INT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #m (atama_id, tarih, zaman)
    SELECT id, tarih, zaman_dilimi FROM gorev.atamalar WITH (UPDLOCK) WHERE talep_id = @talep_id AND sicil_no = @eski AND durum = 'AKTIF' AND tarih >= @bastan;
    -- Başka göreve atanıp çıkarılmış kişinin eksik kalan günleri (Dilim 54): eski kişi zaten çıkarılmıştır, yalnız yeni kişi atanır.
    DECLARE @baska BIT = 0;
    IF NOT EXISTS (SELECT 1 FROM #m)
    BEGIN
        INSERT INTO #m (atama_id, tarih, zaman)
        SELECT a.id, a.tarih, a.zaman_dilimi FROM gorev.atamalar a WITH (UPDLOCK)
        JOIN gorev.talep_gunleri g ON g.talep_id = a.talep_id AND g.tarih = a.tarih AND g.zaman_dilimi = a.zaman_dilimi
        WHERE a.talep_id = @talep_id AND a.sicil_no = @eski AND a.durum = 'CIKARILDI' AND a.cikaran_talep_id IS NOT NULL AND a.tarih >= @bastan
          AND (SELECT COUNT(*) FROM gorev.atamalar z WHERE z.talep_id = a.talep_id AND z.tarih = a.tarih AND z.zaman_dilimi = a.zaman_dilimi AND z.durum = 'AKTIF') < g.kisi_sayisi;
        IF EXISTS (SELECT 1 FROM #m) SET @baska = 1;
    END;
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
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ATAMA_IKAME', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @eski, N' -> ', @yeni, N' ', @n, N' kişi-gün'), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, @n AS degisen, (SELECT TOP (1) cikarilan FROM #r) AS cikarilan, (SELECT TOP (1) uyari FROM #r) AS uyari FROM gorev.talepler WHERE id = @talep_id;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'37', N'Revizede sorumlu devri (yeni_sorumlu_sicil), ikame nedeni BASKA_GOREV');
GO
