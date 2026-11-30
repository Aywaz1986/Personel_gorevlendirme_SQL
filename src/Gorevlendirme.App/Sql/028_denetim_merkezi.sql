-- 028: Denetim Merkezi (Dilim 43). Çift katmanlı denetim: gorev.islem_log (veri değişiklikleri, süresiz) + gorev.olay_log (okuma, dışa aktarım,
-- oturum, 50023/50024 engelleri, arayüz hareketleri; saklama süresi OLAY_SAKLAMA_AY, varsayılan 12 ay). İşlemi yapanı sunucu yazar (ORIGINAL_LOGIN()).
-- Sınanmadı (SQL Server gerekir); CI SQL testleri (DenetimTests) doğrular.

-- 1) Saklama ayarı (olay_log için ay sayısı; islem_log süresizdir).
IF NOT EXISTS (SELECT 1 FROM gorev.sistem_ayarlari WHERE anahtar = N'OLAY_SAKLAMA_AY')
    INSERT INTO gorev.sistem_ayarlari (anahtar, deger, aciklama)
    VALUES (N'OLAY_SAKLAMA_AY', N'12', N'olay_log kayıtları bu kadar ay saklanır (KVKK); islem_log süresiz saklanır. Temizleme yalnız Yönetici elinden (sp_olay_temizle).');
GO

-- 2) Olay günlüğü. Alan = 8 uygulama modülü; tip = olay sınıfı.
CREATE TABLE gorev.olay_log (
    id       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_olay_log PRIMARY KEY,
    zaman    DATETIME2(0) NOT NULL CONSTRAINT DF_olay_log_zaman DEFAULT SYSDATETIME(),
    kullanici NVARCHAR(256) NOT NULL CONSTRAINT DF_olay_log_kullanici DEFAULT ORIGINAL_LOGIN(),
    surum    NVARCHAR(30) NULL,
    alan     VARCHAR(20) NOT NULL,
    tip      VARCHAR(20) NOT NULL,
    islem    NVARCHAR(60) NOT NULL,
    yordam   NVARCHAR(100) NULL,
    nesne    NVARCHAR(60) NULL,
    nesne_no NVARCHAR(100) NULL,
    ayrinti  NVARCHAR(MAX) NULL,
    CONSTRAINT CK_olay_log_alan CHECK (alan IN ('TALEP','ATAMA','IZIN_RAPOR','HAFTALIK','ANALIZ','HAVUZ_TAKVIM','YETKI_KADRO','SISTEM_OTURUM')),
    CONSTRAINT CK_olay_log_tip  CHECK (tip IN ('OKUMA','DISA_AKTARIM','OTURUM','YETKI_HATASI','DOGRULAMA','ARAYUZ'))
);
GO
CREATE INDEX IX_olay_log_zaman ON gorev.olay_log (zaman);
CREATE INDEX IX_olay_log_kullanici ON gorev.olay_log (kullanici, zaman);
GO

-- Değiştirilemez: UPDATE reddedilir; DELETE yalnız sp_olay_temizle'nin oturum bayrağıyla (saklama süresi dolan kayıtlar) yapılabilir.
CREATE TRIGGER gorev.tr_olay_log_degismez ON gorev.olay_log INSTEAD OF UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted) OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N'olay_temizle')), 0) <> 1
        THROW 50010, N'gorev.olay_log değiştirilemez.', 1;
    DELETE o FROM gorev.olay_log o JOIN deleted d ON d.id = o.id;
END;
GO

-- 3) islem_log kaydının uygulama alanı (islem kodundan türetilir; yeni kod eklenirse buraya da eklenir).
CREATE FUNCTION gorev.fn_denetim_alan (@islem NVARCHAR(60))
RETURNS VARCHAR(20)
AS
BEGIN
    RETURN CASE
        WHEN @islem IN (N'TALEP_ATAMA', N'REVIZE_UYGULA', N'REVIZE_OTO_ATAMA', N'REVIZE_KISI_CIKAR') OR LEFT(@islem, 6) = N'ATAMA_' THEN 'ATAMA'
        WHEN LEFT(@islem, 6) = N'TALEP_' OR LEFT(@islem, 7) = N'REVIZE_' OR @islem IN (N'SORUMLU_DEVIR', N'BILDIRIM_OKUNDU') THEN 'TALEP'
        WHEN LEFT(@islem, 5) = N'IZIN_' OR LEFT(@islem, 6) = N'RAPOR_' THEN 'IZIN_RAPOR'
        WHEN LEFT(@islem, 6) = N'HAVUZ_' OR LEFT(@islem, 6) = N'TAKVIM' THEN 'HAVUZ_TAKVIM'
        WHEN LEFT(@islem, 7) = N'ISTISNA' OR @islem IN (N'ESLESTIRME', N'KADRO_ESITLE') THEN 'YETKI_KADRO'
        WHEN LEFT(@islem, 5) = N'ESKI_' THEN 'ANALIZ'
        ELSE 'SISTEM_OTURUM'
    END;
END;
GO

-- 4) Olay yazma. Kullanıcıyı sunucu yazar. Kayıtsız hesap yalnız OTURUM olayı yazabilir (yetkisiz giriş denemesi de görünür olsun).
CREATE OR ALTER PROCEDURE gorev.sp_olay_yaz
    @alan     VARCHAR(20),
    @tip      VARCHAR(20),
    @islem    NVARCHAR(60),
    @yordam   NVARCHAR(100) = NULL,
    @nesne    NVARCHAR(60) = NULL,
    @nesne_no NVARCHAR(100) = NULL,
    @ayrinti  NVARCHAR(MAX) = NULL,
    @surum    NVARCHAR(30) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF @alan IS NULL OR @alan NOT IN ('TALEP','ATAMA','IZIN_RAPOR','HAFTALIK','ANALIZ','HAVUZ_TAKVIM','YETKI_KADRO','SISTEM_OTURUM') THROW 50024, N'Olay alanı geçersiz.', 1;
    IF @tip IS NULL OR @tip NOT IN ('OKUMA','DISA_AKTARIM','OTURUM','YETKI_HATASI','DOGRULAMA','ARAYUZ') THROW 50024, N'Olay tipi geçersiz.', 1;
    SET @islem = LTRIM(RTRIM(ISNULL(@islem, N'')));
    IF LEN(@islem) = 0 THROW 50024, N'Olay işlemi boş olamaz.', 1;
    IF @tip <> 'OTURUM' AND gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    INSERT INTO gorev.olay_log (surum, alan, tip, islem, yordam, nesne, nesne_no, ayrinti)
    VALUES (LEFT(@surum, 30), @alan, @tip, LEFT(@islem, 60), LEFT(@yordam, 100), LEFT(@nesne, 60), LEFT(@nesne_no, 100), LEFT(@ayrinti, 4000));
END;
GO

-- 5) Denetim listesi (yalnız Yönetici): iki katmanın birleşimi, en yeni önce. @ac = 1: Denetim Merkezi'nin açılışı kendi izine yazılır.
CREATE OR ALTER PROCEDURE gorev.sp_denetim_liste
    @bas    DATE = NULL,
    @bit    DATE = NULL,
    @katman VARCHAR(10) = NULL,      -- ISLEM | OLAY | NULL (ikisi)
    @alan   VARCHAR(20) = NULL,
    @tip    VARCHAR(20) = NULL,      -- YAZMA | OKUMA | DISA_AKTARIM | OTURUM | YETKI_HATASI | DOGRULAMA | ARAYUZ
    @q      NVARCHAR(100) = NULL,
    @ust    INT = 1000,
    @ac     BIT = 0
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Denetim kayıtlarını yalnız Merkez Yönetici görebilir.', 1;
    SET @katman = NULLIF(UPPER(LTRIM(RTRIM(ISNULL(@katman, '')))), '');
    SET @alan = NULLIF(LTRIM(RTRIM(ISNULL(@alan, ''))), '');
    SET @tip = NULLIF(LTRIM(RTRIM(ISNULL(@tip, ''))), '');
    SET @q = LTRIM(RTRIM(ISNULL(@q, N'')));
    IF @katman IS NOT NULL AND @katman NOT IN ('ISLEM', 'OLAY') THROW 50024, N'Katman ISLEM ya da OLAY olmalı.', 1;
    IF @ust IS NULL OR @ust < 1 SET @ust = 1000;
    IF @ust > 5000 SET @ust = 5000;
    IF @ac = 1
        INSERT INTO gorev.olay_log (alan, tip, islem, yordam, nesne, nesne_no, ayrinti)
        VALUES ('SISTEM_OTURUM', 'OKUMA', N'LOG_GORUNTULE', N'sp_denetim_liste', N'DenetimMerkezi', N'AYAR-LOG', N'Yönetici tarafından İşlem Günlüğü ve Denetim Merkezi açıldı.');

    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SELECT TOP (@ust) u.kayit_no, u.katman, CONVERT(CHAR(19), u.zaman, 120) AS zaman, u.alan, u.tip, u.islem, u.yordam, u.kullanici,
           ISNULL(k.adi_soyadi, N'') AS ad_soyad, u.surum, u.nesne, u.nesne_no, u.ayrinti, CAST(CASE WHEN CAST(u.zaman AS DATE) = @bugun THEN 1 ELSE 0 END AS BIT) AS bugun
    FROM (
        SELECT N'IL-' + CAST(l.id AS NVARCHAR(20)) AS kayit_no, 'islem_log' AS katman, l.zaman, gorev.fn_denetim_alan(l.islem) AS alan, 'YAZMA' AS tip, l.islem,
               CAST(NULL AS NVARCHAR(100)) AS yordam, l.kullanici, CAST(NULL AS NVARCHAR(30)) AS surum, l.nesne, l.nesne_id AS nesne_no, l.ayrinti, l.id AS sira
        FROM gorev.islem_log l
        WHERE (@katman IS NULL OR @katman = 'ISLEM') AND (@bas IS NULL OR l.zaman >= @bas) AND (@bit IS NULL OR l.zaman < DATEADD(DAY, 1, @bit))
        UNION ALL
        SELECT N'OL-' + CAST(o.id AS NVARCHAR(20)), 'olay_log', o.zaman, o.alan, o.tip, o.islem, o.yordam, o.kullanici, o.surum, o.nesne, o.nesne_no, o.ayrinti, o.id
        FROM gorev.olay_log o
        WHERE (@katman IS NULL OR @katman = 'OLAY') AND (@bas IS NULL OR o.zaman >= @bas) AND (@bit IS NULL OR o.zaman < DATEADD(DAY, 1, @bit))
    ) u
    OUTER APPLY (SELECT TOP (1) p.adi_soyadi FROM gorev.personel p
                 WHERE gorev.fn_hesap_eslesir(p.kullanici_adi, u.kullanici) = 1 ORDER BY p.aktif DESC, p.id) k
    WHERE (@alan IS NULL OR u.alan = @alan) AND (@tip IS NULL OR u.tip = @tip)
      AND (LEN(@q) = 0 OR CHARINDEX(@q, u.kullanici) > 0 OR CHARINDEX(@q, u.islem) > 0 OR CHARINDEX(@q, ISNULL(u.yordam, N'')) > 0
           OR CHARINDEX(@q, ISNULL(u.nesne, N'')) > 0 OR CHARINDEX(@q, ISNULL(u.nesne_no, N'')) > 0 OR CHARINDEX(@q, ISNULL(u.ayrinti, N'')) > 0
           OR CHARINDEX(@q, ISNULL(k.adi_soyadi, N'')) > 0 OR CHARINDEX(@q, N'IL-' + CAST(u.sira AS NVARCHAR(20))) > 0)
    ORDER BY u.zaman DESC, u.katman DESC, u.sira DESC;
END;
GO

-- 6) Özet sayaçları (tüm süre): katman × alan × tip adedi ve bugünkü adet. Arayüz KPI şeridini ve alan kartlarını bundan kurar.
CREATE OR ALTER PROCEDURE gorev.sp_denetim_ozet
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Denetim kayıtlarını yalnız Merkez Yönetici görebilir.', 1;
    DECLARE @bugun DATETIME2(0) = CAST(CAST(SYSDATETIME() AS DATE) AS DATETIME2(0));
    SELECT katman, alan, tip, COUNT(*) AS adet, SUM(CASE WHEN zaman >= @bugun THEN 1 ELSE 0 END) AS bugun, MAX(CONVERT(CHAR(19), zaman, 120)) AS son
    FROM (
        SELECT 'islem_log' AS katman, gorev.fn_denetim_alan(islem) AS alan, 'YAZMA' AS tip, zaman FROM gorev.islem_log
        UNION ALL
        SELECT 'olay_log', alan, tip, zaman FROM gorev.olay_log
    ) x
    GROUP BY katman, alan, tip
    ORDER BY katman, alan, tip;
END;
GO

-- 7) Kapsam denetimi: sunucudaki gorev yordamlarından veri yazanlar ve bunların islem_log'a yazıp yazmadığı (tanım metninden sezgisel).
CREATE OR ALTER PROCEDURE gorev.sp_denetim_kapsam
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Denetim kayıtlarını yalnız Merkez Yönetici görebilir.', 1;
    -- Tanım metni Latin1 harmanlamasıyla karşılaştırılır (Turkish_CI_AS'ta I/i farklı harf sayılır).
    SELECT p.name AS yordam,
           CAST(CASE WHEN t.m LIKE N'%INSERT INTO gorev.%' OR t.m LIKE N'%UPDATE gorev.%' OR t.m LIKE N'%DELETE FROM gorev.%' OR t.m LIKE N'%MERGE gorev.%' OR t.m LIKE N'%MERGE INTO gorev.%' THEN 1 ELSE 0 END AS BIT) AS yazar,
           CAST(CASE WHEN a.d LIKE N'%islem_log%' THEN 1 ELSE 0 END AS BIT) AS islem_log_yazar,
           CAST(CASE WHEN a.d LIKE N'%olay_log%' THEN 1 ELSE 0 END AS BIT) AS olay_log_yazar
    FROM sys.procedures p
    JOIN sys.sql_modules m ON m.object_id = p.object_id
    CROSS APPLY (SELECT REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CAST(m.definition AS NVARCHAR(MAX)) COLLATE Latin1_General_CI_AS, CHAR(13), N' '), CHAR(10), N' '), CHAR(9), N' '), N'  ', N' '), N'  ', N' '), N'  ', N' ') AS d) a
    CROSS APPLY (SELECT REPLACE(REPLACE(a.d, N'INSERT INTO gorev.islem_log', N''), N'INSERT INTO gorev.olay_log', N'') AS m) t
    WHERE p.schema_id = SCHEMA_ID(N'gorev') AND p.name NOT IN (N'sp_olay_yaz', N'sp_denetim_liste', N'sp_denetim_ozet', N'sp_denetim_kapsam', N'sp_olay_temizle')
    ORDER BY p.name;
END;
GO

-- 8) Saklama süresi dolan olay kayıtlarını siler (yalnız Yönetici; islem_log'a dokunmaz). Onay: TEMIZLE.
CREATE OR ALTER PROCEDURE gorev.sp_olay_temizle
    @onay NVARCHAR(10)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Olay kayıtlarını yalnız Merkez Yönetici temizleyebilir.', 1;
    IF ISNULL(@onay, N'') <> N'TEMIZLE' THROW 50024, N'Onay için TEMIZLE yazın.', 1;
    DECLARE @ay INT = TRY_CONVERT(INT, (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'OLAY_SAKLAMA_AY'));
    IF @ay IS NULL OR @ay < 1 SET @ay = 12;
    DECLARE @sinir DATETIME2(0) = DATEADD(MONTH, -@ay, SYSDATETIME()), @adet INT;
    EXEC sys.sp_set_session_context @key = N'olay_temizle', @value = 1;
    BEGIN TRY
        DELETE FROM gorev.olay_log WHERE zaman < @sinir;
        SET @adet = @@ROWCOUNT;
    END TRY
    BEGIN CATCH
        EXEC sys.sp_set_session_context @key = N'olay_temizle', @value = 0;
        THROW;
    END CATCH;
    EXEC sys.sp_set_session_context @key = N'olay_temizle', @value = 0;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'OLAY_TEMIZLE', N'olay_log', N'-', LEFT(CONCAT(@adet, N' olay kaydı silindi (saklama ', @ay, N' ay; sınır ', CONVERT(CHAR(10), @sinir, 23), N').'), 400));
    SELECT @adet AS silinen, @ay AS saklama_ay;
END;
GO

-- 9) Eksik kalan yazma izi: bildirimin okundu işaretlenmesi (islem_log'a yazılmıyordu).
CREATE OR ALTER PROCEDURE gorev.sp_bildirim_okundu
    @id INT = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ben NVARCHAR(50) = gorev.fn_ben_sicil(), @adet INT;
    IF @ben IS NULL RETURN;
    UPDATE gorev.bildirimler SET okundu = 1 WHERE sicil_no = @ben AND okundu = 0 AND (@id IS NULL OR id = @id);
    SET @adet = @@ROWCOUNT;
    IF @adet > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        VALUES (N'BILDIRIM_OKUNDU', N'bildirimler', ISNULL(CAST(@id AS NVARCHAR(60)), N'-'), LEFT(CONCAT(@adet, N' bildirim okundu işaretlendi.'), 400));
END;
GO

-- 10) Hassas okuma sunucuda kayda geçer: rapor evrakı (sağlık raporu) her açılışta olay_log'a yazılır (arayüzü atlayan doğrudan çağrılar da).
CREATE OR ALTER PROCEDURE gorev.sp_rapor_evrak
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.raporlar WHERE id = @id AND (@yon = 1 OR sicil_no = ISNULL(@ben, N'?'))) THROW 50023, N'Bu rapor evrakını görme yetkiniz yok.', 1;
    INSERT INTO gorev.olay_log (alan, tip, islem, yordam, nesne, nesne_no, ayrinti)
    SELECT 'IZIN_RAPOR', 'OKUMA', N'RAPOR_EVRAK_AC', N'sp_rapor_evrak', N'RaporEvrak', r.kod,
           LEFT(CONCAT(N'Hassas evrak erişimi: ', p.adi_soyadi, N' (sicil ', r.sicil_no, N') sağlık raporu evrakı açıldı/indirildi.'), 4000)
    FROM gorev.raporlar r JOIN gorev.personel p ON p.sicil_no = r.sicil_no WHERE r.id = @id;
    SELECT r.evrak, r.evrak_adi, r.evrak_tur,
           REPLACE(REPLACE(REPLACE(p.adi_soyadi, N' ', N'_'), N'/', N'-'), N'\', N'-') + N'_' + CONVERT(CHAR(8), r.ilk_tarih, 112) + N'_' + r.kod
             + CASE WHEN CHARINDEX(N'.', r.evrak_adi) > 0 THEN RIGHT(r.evrak_adi, CHARINDEX(N'.', REVERSE(r.evrak_adi))) ELSE N'' END AS standart_ad
    FROM gorev.raporlar r JOIN gorev.personel p ON p.sicil_no = r.sicil_no WHERE r.id = @id;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'28', N'Denetim Merkezi: olay_log, denetim yordamları, bildirim okundu izi, hassas evrak okuma izi');
GO
