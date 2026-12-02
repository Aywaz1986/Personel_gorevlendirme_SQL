-- 030: Talep yönetimi yetkisi (Dilim 47). Talepte tanımlı Proje Sorumlusu (sorumlu_sicil_no) VE talebi fiilen açan hesap (acan_hesap,
-- vekâleten açan) aynı yönetim yetkisine sahiptir: geri çekme, iptal, erken bitiş, revize isteme/geri çekme/uygunluk, devir listesi,
-- iletişim bilgisi, revize listesi ve analiz görünümleri. Yönetici her zaman yetkilidir. Bu betik 006/010/011/013/014/026/029 yordamlarının
-- son tanımlarını yalnız yetki ifadesi değişmiş olarak yeniden yazar. Sınanmadı (gerçek sunucu yok); sql-test: TalepYetkiTests.
CREATE OR ALTER FUNCTION gorev.fn_talep_yetkili (@talep_id INT)
RETURNS BIT
AS
BEGIN
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM gorev.talepler t
        WHERE t.id = @talep_id AND (t.sorumlu_sicil_no = ISNULL(gorev.fn_ben_sicil(), N'?') OR t.acan_hesap = ORIGINAL_LOGIN())
    ) THEN 1 ELSE 0 END;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_talep_geri_cek
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    BEGIN TRANSACTION;
    DECLARE @sahip NVARCHAR(50), @durum VARCHAR(20), @kod NVARCHAR(20);
    SELECT @sahip = sorumlu_sicil_no, @durum = durum, @kod = kod FROM gorev.talepler WITH (UPDLOCK) WHERE id = @id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @yon = 0 AND gorev.fn_talep_yetkili(@id) = 0 THROW 50023, N'Yalnızca kendi talebinizi geri çekebilirsiniz.', 1;
    IF @durum NOT IN ('TASLAK','ONAY_BEKLIYOR') THROW 50024, N'Bu durumdaki talep geri çekilemez (atama başladıysa iptal Dilim 8''dedir).', 1;
    UPDATE gorev.talepler SET durum = 'GERI_CEKILDI', guncelleme = SYSDATETIME() WHERE id = @id;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'TALEP_GERI_CEK', N'talepler', CAST(@id AS NVARCHAR(60)), @kod);
    COMMIT TRANSACTION;
END;
GO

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
    UPDATE gorev.talepler SET durum = 'IPTAL', guncelleme = SYSDATETIME() WHERE id = @id;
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

CREATE OR ALTER PROCEDURE gorev.sp_talep_erken_bitir
    @id       INT,
    @yeni_son DATE,
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @neden = LTRIM(RTRIM(ISNULL(@neden, N'')));
    IF LEN(@neden) < 3 THROW 50024, N'Erken bitiş nedeni en az 3 karakter olmalı.', 1;
    BEGIN TRANSACTION;
    DECLARE @sahip NVARCHAR(50), @durum VARCHAR(20), @kod NVARCHAR(20), @ilk DATE, @son DATE;
    SELECT @sahip = sorumlu_sicil_no, @durum = durum, @kod = kod, @ilk = ilk_tarih, @son = son_tarih FROM gorev.talepler WITH (UPDLOCK) WHERE id = @id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @yon = 0 AND gorev.fn_talep_yetkili(@id) = 0 THROW 50023, N'Yalnızca kendi talebinizde işlem yapabilirsiniz.', 1;
    IF @durum NOT IN ('KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talepte erken bitiş yapılır.', 1;
    IF @yeni_son < @ilk THROW 50024, N'Yeni son gün talebin ilk gününden önce olamaz (tamamını kaldırmak için iptal edin).', 1;
    IF @yeni_son >= @son THROW 50024, N'Yeni son gün mevcut son günden önce olmalı.', 1;
    DECLARE @k TABLE (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL);
    UPDATE gorev.atamalar SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'Erken bitiş: ' + @neden, 300)
    OUTPUT inserted.sicil_no INTO @k (sicil)
    WHERE talep_id = @id AND durum = 'AKTIF' AND tarih > @yeni_son;
    DELETE FROM gorev.talep_gunleri WHERE talep_id = @id AND tarih > @yeni_son;
    UPDATE gorev.talepler SET son_tarih = @yeni_son, durum = gorev.fn_talep_durum(@id), guncelleme = SYSDATETIME() WHERE id = @id;
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
    SELECT DISTINCT sicil, 'ERKEN_BITIS', LEFT(@kod + N' görevi ' + CONVERT(CHAR(10), @yeni_son, 104) + N' tarihinde bitiyor: ' + @neden, 500), @id FROM @k;
    IF ISNULL(@ben, N'') <> @sahip
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'ERKEN_BITIS', LEFT(@kod + N' talebiniz ' + CONVERT(CHAR(10), @yeni_son, 104) + N' tarihinde bitirildi: ' + @neden, 500), @id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'TALEP_ERKEN_BITIS', N'talepler', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', CONVERT(CHAR(10), @yeni_son, 23), N' ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @id AS talep_id, durum FROM gorev.talepler WHERE id = @id;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_revize_iste
    @talep_id       INT,
    @gorev_metni    NVARCHAR(1000) = NULL,
    @nitelik        NVARCHAR(MAX) = NULL,
    @saat_baslangic VARCHAR(5) = NULL,
    @saat_bitis     VARCHAR(5) = NULL,
    @gunler_json    NVARCHAR(MAX) = NULL,
    @neden          NVARCHAR(300) = NULL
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
    IF @gorev_metni IS NULL AND @nitelik IS NULL AND @saat_baslangic IS NULL AND @saat_bitis IS NULL AND @gunler_json IS NULL THROW 50024, N'Değiştirilecek en az bir alan gerekli.', 1;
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
    IF @yon = 0 AND gorev.fn_talep_yetkili(@talep_id) = 0 THROW 50023, N'Yalnızca kendi talebiniz için revize isteyebilirsiniz.', 1;
    IF @durum NOT IN ('KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talep revize edilir (bekleyen talep doğrudan düzenlenir).', 1;
    IF ISNULL(@sb, @ts) >= ISNULL(@sbit, @tb) THROW 50024, N'Bitiş saati başlangıçtan sonra olmalı.', 1;
    IF EXISTS (SELECT 1 FROM gorev.revize_talepleri WHERE talep_id = @talep_id AND durum = 'BEKLIYOR') THROW 50024, N'Bu talepte bekleyen bir revize var; önce onu geri çekin ya da sonuçlandırın.', 1;
    INSERT INTO gorev.revize_talepleri (talep_id, isteyen_sicil, gorev_metni, nitelik, saat_baslangic, saat_bitis, gunler_json, neden)
    VALUES (@talep_id, @ben, @gorev_metni, @nitelik, @sb, @sbit, @gunler_json, @neden);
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

CREATE OR ALTER PROCEDURE gorev.sp_revize_geri_cek
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    BEGIN TRANSACTION;
    DECLARE @talep INT, @kod NVARCHAR(20), @sahip NVARCHAR(50);
    SELECT @talep = r.talep_id, @kod = r.kod FROM gorev.revize_talepleri r WITH (UPDLOCK) WHERE r.id = @id AND r.durum = 'BEKLIYOR';
    IF @talep IS NULL THROW 50024, N'Bekleyen revize bulunamadı.', 1;
    SELECT @sahip = sorumlu_sicil_no FROM gorev.talepler WHERE id = @talep;
    IF @yon = 0 AND gorev.fn_talep_yetkili(@talep) = 0 THROW 50023, N'Yalnızca kendi revizenizi geri çekebilirsiniz.', 1;
    UPDATE gorev.revize_talepleri SET durum = 'GERI_CEKILDI', karar_hesap = ORIGINAL_LOGIN(), karar_tarihi = SYSDATETIME() WHERE id = @id;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'REVIZE_GERI_CEK', N'revize_talepleri', CAST(@id AS NVARCHAR(60)), @kod);
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_revize_musaitlik
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    DECLARE @talep INT, @gj NVARCHAR(MAX), @sahip NVARCHAR(50);
    SELECT @talep = r.talep_id, @gj = r.gunler_json, @sahip = t.sorumlu_sicil_no FROM gorev.revize_talepleri r JOIN gorev.talepler t ON t.id = r.talep_id WHERE r.id = @id;
    IF @talep IS NULL THROW 50024, N'Revize bulunamadı.', 1;
    IF @yon = 0 AND (gorev.fn_sorumlu_mu() = 0 OR gorev.fn_talep_yetkili(@talep) = 0) THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    CREATE TABLE #y (tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    IF @gj IS NOT NULL
        INSERT INTO #y (tarih, zaman)
        SELECT TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman))) FROM OPENJSON(@gj) WITH (tarih NVARCHAR(10) '$.tarih', zaman VARCHAR(3) '$.zaman') j
        WHERE NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = @talep AND g.tarih = TRY_CONVERT(DATE, j.tarih, 23) AND g.zaman_dilimi = UPPER(LTRIM(RTRIM(j.zaman))));
    SELECT CONVERT(CHAR(10), y.tarih, 23) AS tarih, y.zaman, k.sicil_no, k.adi_soyadi,
           CASE WHEN EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = k.sicil_no AND r.durum = 'AKTIF' AND y.tarih BETWEEN r.ilk_tarih AND r.son_tarih) THEN 'RAPOR'
                WHEN EXISTS (SELECT 1 FROM gorev.izin_gunleri g JOIN gorev.izin_talepleri t ON t.id = g.izin_id WHERE t.sicil_no = k.sicil_no AND g.durum IN ('BEKLIYOR','ONAYLI') AND g.tarih = y.tarih AND (g.zaman_dilimi = 'TAM' OR y.zaman = 'TAM' OR g.zaman_dilimi = y.zaman)) THEN 'IZIN'
                WHEN EXISTS (SELECT 1 FROM gorev.atamalar a WHERE a.sicil_no = k.sicil_no AND a.durum = 'AKTIF' AND a.talep_id <> @talep AND a.tarih = y.tarih AND (a.zaman_dilimi = 'TAM' OR y.zaman = 'TAM' OR a.zaman_dilimi = y.zaman)) THEN 'GOREV'
                ELSE 'MUSAIT' END AS durum
    FROM #y y
    CROSS JOIN (SELECT DISTINCT a.sicil_no, p.adi_soyadi FROM gorev.atamalar a JOIN gorev.personel p ON p.sicil_no = a.sicil_no WHERE a.talep_id = @talep AND a.durum = 'AKTIF') k
    ORDER BY y.tarih, y.zaman, k.adi_soyadi;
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
           CONVERT(CHAR(5), r.saat_baslangic, 108) AS saat_baslangic, CONVERT(CHAR(5), r.saat_bitis, 108) AS saat_bitis, r.gunler_json, r.olusturma, r.ret_nedeni
    FROM gorev.revize_talepleri r
    JOIN gorev.talepler t ON t.id = r.talep_id
    LEFT JOIN gorev.personel p ON p.sicil_no = r.isteyen_sicil
    WHERE (@talep_id IS NULL OR r.talep_id = @talep_id) AND (@durum IS NULL OR r.durum = @durum)
      AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()))
    ORDER BY CASE r.durum WHEN 'BEKLIYOR' THEN 0 ELSE 1 END, r.id DESC;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_sorumlu_devir_listele
    @talep_id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @yon = 0 AND NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @talep_id AND (sorumlu_sicil_no = ISNULL(@ben, N'?') OR acan_hesap = ORIGINAL_LOGIN())) THROW 50023, N'Yalnızca kendi talebinizi görebilirsiniz.', 1;
    SELECT d.id, e.adi_soyadi AS eski, y.adi_soyadi AS yeni, d.neden, d.devreden_hesap, d.tarih
    FROM gorev.sorumlu_devir d JOIN gorev.personel e ON e.sicil_no = d.eski_sicil JOIN gorev.personel y ON y.sicil_no = d.yeni_sicil
    WHERE d.talep_id = @talep_id ORDER BY d.id DESC;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_analiz_proje
    @bas DATE,
    @bit DATE,
    @ana NVARCHAR(200) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 1100 THROW 50024, N'Tarih aralığı en fazla 3 yıl olabilir.', 1;
    SET @ana = NULLIF(LTRIM(RTRIM(ISNULL(@ana, N''))), N'');
    SELECT h1.ad AS ana, h2.ad AS alt, h3.ad AS faaliyet,
           CAST(SUM(CASE a.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END) AS DECIMAL(9,1)) AS adam_gun,
           COUNT(DISTINCT a.sicil_no) AS kisi,
           COUNT(DISTINCT a.tarih) AS gun,
           COUNT(DISTINCT t.id) AS talep,
           CONVERT(CHAR(10), MIN(a.tarih), 23) AS ilk, CONVERT(CHAR(10), MAX(a.tarih), 23) AS son
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND (@ana IS NULL OR h1.ad = @ana)
      AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()))
    GROUP BY h1.ad, h2.ad, h3.ad
    ORDER BY h1.ad, h2.ad, h3.ad;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_analiz_personel
    @bas   DATE,
    @bit   DATE,
    @bolum NVARCHAR(200) = NULL,
    @q     NVARCHAR(100) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 1100 THROW 50024, N'Tarih aralığı en fazla 3 yıl olabilir.', 1;
    SET @bolum = NULLIF(LTRIM(RTRIM(ISNULL(@bolum, N''))), N'');
    SET @q = NULLIF(LTRIM(RTRIM(ISNULL(@q, N''))), N'');
    CREATE TABLE #g (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL, agirlik DECIMAL(3,1) NOT NULL, ana NVARCHAR(200) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #g (sicil_no, tarih, zaman, agirlik, ana)
    SELECT a.sicil_no, a.tarih, a.zaman_dilimi, CASE a.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END, h1.ad
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()));

    -- dönemin günleri, tatil dilimleri, izin/rapor günleri
    CREATE TABLE #d (tarih DATE NOT NULL PRIMARY KEY, hafta_sonu BIT NOT NULL);
    INSERT INTO #d (tarih, hafta_sonu)
    SELECT x.t, CASE WHEN DATEDIFF(DAY, '19000101', x.t) % 7 >= 5 THEN 1 ELSE 0 END
    FROM (SELECT TOP (DATEDIFF(DAY, @bas, @bit) + 1) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @bas) AS t FROM sys.all_objects a CROSS JOIN sys.all_objects b) x;
    CREATE TABLE #t (tarih DATE NOT NULL, zaman VARCHAR(2) COLLATE DATABASE_DEFAULT NOT NULL, PRIMARY KEY (tarih, zaman));
    INSERT INTO #t (tarih, zaman)
    SELECT DISTINCT d.tarih, z.zaman FROM gorev.takvim_tatil k JOIN #d d ON d.tarih BETWEEN k.baslangic AND k.bitis
    JOIN (VALUES ('OO'), ('OS')) z (zaman) ON k.zaman_dilimi = 'TAM' OR k.zaman_dilimi = z.zaman;
    CREATE TABLE #p (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY);
    INSERT INTO #p (sicil_no)
    SELECT p.sicil_no FROM gorev.personel p
    WHERE (@bolum IS NULL OR p.bolum = @bolum) AND (@q IS NULL OR p.adi_soyadi LIKE N'%' + @q + N'%' OR p.sicil_no LIKE @q + N'%')
      AND (EXISTS (SELECT 1 FROM #g g WHERE g.sicil_no = p.sicil_no)
           OR (@yon = 1 AND (EXISTS (SELECT 1 FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri i ON i.id = d.izin_id WHERE i.sicil_no = p.sicil_no AND d.durum = 'ONAYLI' AND d.tarih BETWEEN @bas AND @bit)
                             OR EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = p.sicil_no AND r.durum = 'AKTIF' AND r.ilk_tarih <= @bit AND r.son_tarih >= @bas))));
    CREATE TABLE #ig (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #ig (sicil_no, tarih, zaman)
    SELECT i.sicil_no, d.tarih, d.zaman_dilimi FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri i ON i.id = d.izin_id
    WHERE d.durum = 'ONAYLI' AND d.tarih BETWEEN @bas AND @bit AND i.sicil_no IN (SELECT sicil_no FROM #p);
    CREATE TABLE #rg (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, PRIMARY KEY (sicil_no, tarih));
    INSERT INTO #rg (sicil_no, tarih)
    SELECT DISTINCT r.sicil_no, d.tarih FROM gorev.raporlar r JOIN #d d ON d.tarih BETWEEN r.ilk_tarih AND r.son_tarih
    WHERE r.durum = 'AKTIF' AND r.sicil_no IN (SELECT sicil_no FROM #p);

    CREATE TABLE #s (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY, musait DECIMAL(9,1) NOT NULL, tatil DECIMAL(9,1) NOT NULL, tatil_calisma DECIMAL(9,1) NOT NULL);
    INSERT INTO #s (sicil_no, musait, tatil, tatil_calisma)
    SELECT p.sicil_no,
           CAST(0.5 * SUM(CASE WHEN k.rapor = 0 AND k.izin = 0 AND k.gorev = 0 AND k.tatil = 0 AND d.hafta_sonu = 0 THEN 1 ELSE 0 END) AS DECIMAL(9,1)),
           CAST(0.5 * SUM(CASE WHEN k.tatil = 1 AND k.rapor = 0 AND k.izin = 0 THEN 1 ELSE 0 END) AS DECIMAL(9,1)),
           CAST(0.5 * SUM(CASE WHEN k.tatil = 1 AND k.gorev = 1 AND k.rapor = 0 AND k.izin = 0 THEN 1 ELSE 0 END) AS DECIMAL(9,1))
    FROM #p p CROSS JOIN #d d CROSS JOIN (VALUES ('OO'), ('OS')) z (zaman)
    CROSS APPLY (SELECT
        CASE WHEN EXISTS (SELECT 1 FROM #rg r WHERE r.sicil_no = p.sicil_no AND r.tarih = d.tarih) THEN 1 ELSE 0 END AS rapor,
        CASE WHEN EXISTS (SELECT 1 FROM #ig i WHERE i.sicil_no = p.sicil_no AND i.tarih = d.tarih AND (i.zaman = 'TAM' OR i.zaman = z.zaman)) THEN 1 ELSE 0 END AS izin,
        CASE WHEN EXISTS (SELECT 1 FROM #g g WHERE g.sicil_no = p.sicil_no AND g.tarih = d.tarih AND (g.zaman = 'TAM' OR g.zaman = z.zaman)) THEN 1 ELSE 0 END AS gorev,
        CASE WHEN EXISTS (SELECT 1 FROM #t t WHERE t.tarih = d.tarih AND t.zaman = z.zaman) THEN 1 ELSE 0 END AS tatil) k
    GROUP BY p.sicil_no;

    SELECT p.sicil_no, p.adi_soyadi, p.bolum,
           CAST(ISNULL(g.adam_gun, 0) AS DECIMAL(9,1)) AS adam_gun, ISNULL(g.gun, 0) AS gun, ISNULL(g.proje, 0) AS proje,
           CASE WHEN @yon = 1 THEN CAST(ISNULL(iz.n, 0) AS DECIMAL(9,1)) END AS izin_gun,
           CASE WHEN @yon = 1 THEN ISNULL(rp.n, 0) END AS rapor_gun,
           (SELECT x.ana, CAST(SUM(x.agirlik) AS DECIMAL(9,1)) AS adam_gun FROM #g x WHERE x.sicil_no = p.sicil_no GROUP BY x.ana ORDER BY SUM(x.agirlik) DESC FOR JSON PATH) AS projeler_json,
           CASE WHEN @yon = 1 THEN s.musait END AS musait_gun, s.tatil AS tatil_gun, s.tatil_calisma AS tatil_calisma_gun
    FROM gorev.personel p
    JOIN #p pp ON pp.sicil_no = p.sicil_no
    LEFT JOIN #s s ON s.sicil_no = p.sicil_no
    OUTER APPLY (SELECT SUM(agirlik) AS adam_gun, COUNT(DISTINCT tarih) AS gun, COUNT(DISTINCT ana) AS proje FROM #g WHERE sicil_no = p.sicil_no) g
    OUTER APPLY (SELECT SUM(CASE d.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END) AS n FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri i ON i.id = d.izin_id
                 WHERE i.sicil_no = p.sicil_no AND d.durum = 'ONAYLI' AND d.tarih BETWEEN @bas AND @bit) iz
    OUTER APPLY (SELECT SUM(DATEDIFF(DAY, CASE WHEN r.ilk_tarih > @bas THEN r.ilk_tarih ELSE @bas END, CASE WHEN r.son_tarih < @bit THEN r.son_tarih ELSE @bit END) + 1) AS n
                 FROM gorev.raporlar r WHERE r.sicil_no = p.sicil_no AND r.durum = 'AKTIF' AND r.ilk_tarih <= @bit AND r.son_tarih >= @bas) rp
    ORDER BY ISNULL(g.adam_gun, 0) DESC, p.adi_soyadi;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_analiz_personel_detay
    @sicil NVARCHAR(50),
    @bas   DATE,
    @bit   DATE
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 1100 THROW 50024, N'Tarih aralığı en fazla 3 yıl olabilir.', 1;
    SELECT CONVERT(CHAR(10), x.tarih, 23) AS tarih, x.zaman, x.tur, x.ana, x.alt, x.faaliyet, x.konum, x.kod, x.sorumlu
    FROM (
        SELECT a.tarih, a.zaman_dilimi AS zaman, 'GOREV' AS tur, h1.ad AS ana, h2.ad AS alt, h3.ad AS faaliyet, h4.ad AS konum, t.kod, s.adi_soyadi AS sorumlu
        FROM gorev.atamalar a
        JOIN gorev.talepler t ON t.id = a.talep_id
        JOIN gorev.personel s ON s.sicil_no = t.sorumlu_sicil_no
        JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
        JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
        JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
        JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
        WHERE a.sicil_no = @sicil AND a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()))
        UNION ALL
        SELECT d.tarih, d.zaman_dilimi, 'IZIN', NULL, NULL, i.tur, NULL, i.kod, NULL
        FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri i ON i.id = d.izin_id
        WHERE @yon = 1 AND i.sicil_no = @sicil AND d.durum = 'ONAYLI' AND d.tarih BETWEEN @bas AND @bit
        UNION ALL
        SELECT DATEADD(DAY, n.n, r.ilk_tarih), 'TAM', 'RAPOR', NULL, NULL, NULL, NULL, r.kod, NULL
        FROM gorev.raporlar r
        CROSS APPLY (SELECT TOP (DATEDIFF(DAY, r.ilk_tarih, r.son_tarih) + 1) ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1 AS n FROM sys.all_objects) n
        WHERE @yon = 1 AND r.sicil_no = @sicil AND r.durum = 'AKTIF' AND DATEADD(DAY, n.n, r.ilk_tarih) BETWEEN @bas AND @bit
    ) x
    ORDER BY x.tarih, x.zaman, x.tur;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_analiz_kirilim
    @bas DATE,
    @bit DATE,
    @ana NVARCHAR(200) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 1100 THROW 50024, N'Tarih aralığı en fazla 3 yıl olabilir.', 1;
    SET @ana = NULLIF(LTRIM(RTRIM(ISNULL(@ana, N''))), N'');
    SELECT TOP (5000) h1.ad AS ana, h2.ad AS alt, h4.ad AS yerleske, a.sicil_no, p.adi_soyadi AS ad,
           CAST(SUM(CASE a.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END) AS DECIMAL(9,1)) AS adam_gun,
           COUNT(DISTINCT a.tarih) AS gun
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND (@ana IS NULL OR h1.ad = @ana)
      AND (@yon = 1 OR (t.sorumlu_sicil_no = ISNULL(@ben, N'?') OR t.acan_hesap = ORIGINAL_LOGIN()))
    GROUP BY h1.ad, h2.ad, h4.ad, a.sicil_no, p.adi_soyadi
    ORDER BY h1.ad, h2.ad, h4.ad, p.adi_soyadi;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_talep_iletisim
    @talep_id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    DECLARE @ben NVARCHAR(50) = gorev.fn_ben_sicil(), @yon BIT = gorev.fn_yonetici_mi();
    DECLARE @sorumlu NVARCHAR(50) = (SELECT sorumlu_sicil_no FROM gorev.talepler WHERE id = @talep_id);
    IF @sorumlu IS NULL THROW 50024, N'Talep bulunamadı.', 1;
    DECLARE @sahip BIT = CASE WHEN @ben = @sorumlu OR gorev.fn_talep_yetkili(@talep_id) = 1 THEN 1 ELSE 0 END;
    DECLARE @atanan BIT = CASE WHEN @ben IS NOT NULL AND EXISTS (SELECT 1 FROM gorev.atamalar WHERE talep_id = @talep_id AND sicil_no = @ben AND durum = 'AKTIF') THEN 1 ELSE 0 END;
    IF @yon = 0 AND @sahip = 0 AND @atanan = 0 THROW 50023, N'Bu talebin bilgilerini görme yetkiniz yok.', 1;
    DECLARE @atamali BIT = CASE WHEN EXISTS (SELECT 1 FROM gorev.atamalar WHERE talep_id = @talep_id AND durum = 'AKTIF') THEN 1 ELSE 0 END;
    SELECT t.id AS talep_id, t.kod, t.nitelik AS saha_notu, s.adi_soyadi AS sorumlu_adi, s.gsm_no AS sorumlu_gsm, gorev.fn_talep_vekil_adi(t.acan_hesap, t.sorumlu_sicil_no, t.kaynak) AS vekil_adi,
           CASE WHEN @atamali = 1 AND (@yon = 1 OR @sahip = 1) THEN
                (SELECT x.sicil_no AS sicil, x.adi_soyadi AS ad, x.gsm_no AS gsm, x.bolum
                 FROM gorev.personel x WHERE x.sicil_no IN (SELECT a.sicil_no FROM gorev.atamalar a WHERE a.talep_id = @talep_id AND a.durum = 'AKTIF')
                 ORDER BY x.adi_soyadi FOR JSON PATH) END AS atananlar_json
    FROM gorev.talepler t JOIN gorev.personel s ON s.sicil_no = t.sorumlu_sicil_no
    WHERE t.id = @talep_id;
END;
GO

GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'30', N'Vekaleten talepte Proje Sorumlusu yetkisi: fn_talep_yetkili');
GO
