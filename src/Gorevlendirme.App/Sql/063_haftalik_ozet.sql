-- Dilim 83: Pazartesi sabahı otomatik haftalık özet e-postası.
-- Alıcılar: (1) o hafta talebi (sorumlu olduğu görev) bulunan Proje Sorumluları, (2) o hafta görevi olan saha personeli,
-- (3) Yönetici'nin belirlediği ek kişiler. Gönderim uygulama tarafında (Yönetici'nin Outlook'u); burası alıcı planını, içeriği ve kaydı tutar.
-- Tüm yordamlar yalnız Merkez Yönetici. Sınanmadı (sunucu yok; CI sql-test sınar).
CREATE TABLE gorev.haftalik_ozet_ek_alici (
    sicil_no NVARCHAR(50) NOT NULL CONSTRAINT PK_haftalik_ozet_ek PRIMARY KEY CONSTRAINT FK_haftalik_ozet_ek_p REFERENCES gorev.personel (sicil_no),
    ekleyen  NVARCHAR(256) NOT NULL CONSTRAINT DF_haftalik_ozet_ek_e DEFAULT ORIGINAL_LOGIN(),
    zaman    DATETIME2(0) NOT NULL CONSTRAINT DF_haftalik_ozet_ek_z DEFAULT SYSDATETIME()
);
GO
CREATE TABLE gorev.haftalik_ozet_gonderim (
    hafta_bas DATE NOT NULL,
    sicil_no  NVARCHAR(50) NOT NULL,
    tur       VARCHAR(10) NOT NULL,
    durum     VARCHAR(12) NOT NULL,
    hata      NVARCHAR(400) NULL,
    gonderen  NVARCHAR(256) NOT NULL CONSTRAINT DF_haftalik_ozet_g_gonderen DEFAULT ORIGINAL_LOGIN(),
    zaman     DATETIME2(0) NOT NULL CONSTRAINT DF_haftalik_ozet_g_zaman DEFAULT SYSDATETIME(),
    CONSTRAINT PK_haftalik_ozet_gonderim PRIMARY KEY (hafta_bas, sicil_no),
    CONSTRAINT CK_haftalik_ozet_g_tur CHECK (tur IN ('SORUMLU','SAHA','EK')),
    CONSTRAINT CK_haftalik_ozet_g_durum CHECK (durum IN ('GONDERILDI','HATA','ATLANDI'))
);
GO
INSERT INTO gorev.sistem_ayarlari (anahtar, deger, aciklama) VALUES
 (N'HAFTALIK_OZET_ACIK',     N'0',     N'1 = Pazartesi sabahı otomatik haftalık özet e-postası gönderilir'),
 (N'HAFTALIK_OZET_SAAT',     N'08:00', N'Pazartesi günü gönderim saati (SS:DD)'),
 (N'HAFTALIK_OZET_SORUMLU',  N'1',     N'1 = haftası olan Proje Sorumlularına gider'),
 (N'HAFTALIK_OZET_SAHA',     N'1',     N'1 = haftası olan saha personeline gider'),
 (N'HAFTALIK_OZET_EK',       N'1',     N'1 = Yönetici''nin belirlediği ek kişilere (tüm tablo) gider'),
 (N'HAFTALIK_OZET_TELAFI',   N'1',     N'1 = Pazartesi kaçırılırsa Salı/Çarşamba ilk açılışta gönderilir');
GO

CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_ayar_oku
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özet ayarlarını yalnız Merkez Yönetici görür.', 1;
    SELECT anahtar, deger FROM gorev.sistem_ayarlari WHERE anahtar LIKE N'HAFTALIK_OZET_%';
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_ayar_kaydet
    @acik BIT, @saat VARCHAR(5), @sorumlu BIT, @saha BIT, @ek BIT, @telafi BIT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özet ayarlarını yalnız Merkez Yönetici değiştirir.', 1;
    SET @saat = LTRIM(RTRIM(ISNULL(@saat, '')));
    IF @saat NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR TRY_CONVERT(TIME, @saat) IS NULL THROW 50024, N'Saat SS:DD biçiminde olmalı (örn. 08:00).', 1;
    UPDATE gorev.sistem_ayarlari SET deger = CASE anahtar
        WHEN N'HAFTALIK_OZET_ACIK' THEN CAST(@acik AS NVARCHAR(1)) WHEN N'HAFTALIK_OZET_SAAT' THEN @saat
        WHEN N'HAFTALIK_OZET_SORUMLU' THEN CAST(@sorumlu AS NVARCHAR(1)) WHEN N'HAFTALIK_OZET_SAHA' THEN CAST(@saha AS NVARCHAR(1))
        WHEN N'HAFTALIK_OZET_EK' THEN CAST(@ek AS NVARCHAR(1)) WHEN N'HAFTALIK_OZET_TELAFI' THEN CAST(@telafi AS NVARCHAR(1)) END,
        guncelleme = SYSDATETIME()
    WHERE anahtar IN (N'HAFTALIK_OZET_ACIK', N'HAFTALIK_OZET_SAAT', N'HAFTALIK_OZET_SORUMLU', N'HAFTALIK_OZET_SAHA', N'HAFTALIK_OZET_EK', N'HAFTALIK_OZET_TELAFI');
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'HAFTALIK_OZET_AYAR', N'sistem_ayarlari', N'HAFTALIK_OZET', CONCAT(N'açık=', @acik, N' saat=', @saat, N' sorumlu=', @sorumlu, N' saha=', @saha, N' ek=', @ek, N' telafi=', @telafi));
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_ek_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Ek alıcıları yalnız Merkez Yönetici görür.', 1;
    SELECT e.sicil_no, p.adi_soyadi AS ad, p.eposta, p.aktif FROM gorev.haftalik_ozet_ek_alici e JOIN gorev.personel p ON p.sicil_no = e.sicil_no ORDER BY p.adi_soyadi;
END;
GO

-- Ek alıcı listesini bütünüyle değiştirir. @liste: sicil dizisi (JSON ["1001","1002"]).
CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_ek_kaydet
    @liste NVARCHAR(MAX)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Ek alıcıları yalnız Merkez Yönetici değiştirir.', 1;
    IF ISJSON(ISNULL(@liste, N'')) = 0 THROW 50024, N'Liste okunamadı.', 1;
    CREATE TABLE #l (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT PRIMARY KEY);
    INSERT INTO #l SELECT DISTINCT LTRIM(RTRIM(value)) FROM OPENJSON(@liste) WHERE NULLIF(LTRIM(RTRIM(value)), N'') IS NOT NULL;
    IF (SELECT COUNT(*) FROM #l) > 50 THROW 50024, N'En fazla 50 ek alıcı seçilebilir.', 1;
    IF EXISTS (SELECT 1 FROM #l l WHERE NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = l.sicil)) THROW 50024, N'Listede kadroda olmayan kişi var.', 1;
    BEGIN TRANSACTION;
    DELETE FROM gorev.haftalik_ozet_ek_alici WHERE sicil_no NOT IN (SELECT sicil FROM #l);
    INSERT INTO gorev.haftalik_ozet_ek_alici (sicil_no) SELECT sicil FROM #l WHERE sicil NOT IN (SELECT sicil_no FROM gorev.haftalik_ozet_ek_alici);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'HAFTALIK_OZET_EK', N'haftalik_ozet_ek_alici', N'-', CONCAT((SELECT COUNT(*) FROM #l), N' ek alıcı'));
    COMMIT TRANSACTION;
END;
GO

-- Alıcı planı. @zorla=0: yalnız ayar açık, Pazartesi (telafi açıksa Salı/Çarşamba) ve saat gelmişse alıcı döner.
-- @yaz=1: adresi olmayan/pasif alıcılar ATLANDI olarak kaydedilir; @yaz=0 yalnız sayar (önizleme).
-- Zaten GONDERILDI/ATLANDI olanlar dönmez; HATA olanlar yalnız @zorla=1 ile yeniden denenir.
CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_plan
    @bas DATE = NULL, @zorla BIT = 0, @yaz BIT = 1
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özeti yalnız Merkez Yönetici gönderir.', 1;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SET @bas = gorev.fn_hafta_basi(ISNULL(@bas, @bugun));
    DECLARE @bit DATE = DATEADD(DAY, 6, @bas);
    DECLARE @acik NVARCHAR(10), @saat NVARCHAR(10), @sorumlu NVARCHAR(10), @saha NVARCHAR(10), @ek NVARCHAR(10), @telafi NVARCHAR(10);
    SELECT @acik = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_ACIK' THEN deger END), @saat = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAAT' THEN deger END),
           @sorumlu = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SORUMLU' THEN deger END), @saha = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAHA' THEN deger END),
           @ek = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_EK' THEN deger END), @telafi = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_TELAFI' THEN deger END)
    FROM gorev.sistem_ayarlari WHERE anahtar LIKE N'HAFTALIK_OZET_%';
    IF @zorla = 0
    BEGIN
        DECLARE @gun INT = DATEDIFF(DAY, @bas, @bugun);   -- 0 = Pazartesi
        IF ISNULL(@acik, N'0') <> N'1' OR @bugun < @bas OR @bugun > @bit OR @gun > CASE WHEN ISNULL(@telafi, N'1') = N'1' THEN 2 ELSE 0 END
           OR (@gun = 0 AND CAST(SYSDATETIME() AS TIME) < ISNULL(TRY_CONVERT(TIME, @saat), CAST('08:00' AS TIME)))
        BEGIN
            SELECT CAST(NULL AS DATE) AS hafta_bas, CAST(NULL AS NVARCHAR(50)) AS sicil_no, CAST(NULL AS NVARCHAR(200)) AS ad, CAST(NULL AS NVARCHAR(320)) AS eposta, CAST(NULL AS VARCHAR(10)) AS tur WHERE 1 = 0;
            RETURN;
        END;
    END;
    CREATE TABLE #a (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL, oncelik INT NOT NULL);
    IF ISNULL(@ek, N'1') = N'1' INSERT INTO #a SELECT sicil_no, 'EK', 1 FROM gorev.haftalik_ozet_ek_alici;
    IF ISNULL(@sorumlu, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT t.sorumlu_sicil_no, 'SORUMLU', 2 FROM gorev.talepler t
        WHERE t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') AND EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = t.id AND g.tarih BETWEEN @bas AND @bit);
    IF ISNULL(@saha, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT a.sicil_no, 'SAHA', 3 FROM gorev.atamalar a WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit;
    CREATE TABLE #s (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT PRIMARY KEY, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #s SELECT sicil, tur FROM (SELECT sicil, tur, ROW_NUMBER() OVER (PARTITION BY sicil ORDER BY oncelik) AS sira FROM #a) z WHERE sira = 1;
    -- Zaten kaydı olanlar
    DELETE s FROM #s s JOIN gorev.haftalik_ozet_gonderim g ON g.hafta_bas = @bas AND g.sicil_no = s.sicil AND (g.durum IN ('GONDERILDI','ATLANDI') OR @zorla = 0);
    IF @yaz = 1
        INSERT INTO gorev.haftalik_ozet_gonderim (hafta_bas, sicil_no, tur, durum, hata)
        SELECT @bas, s.sicil, s.tur, 'ATLANDI', CASE WHEN p.aktif = 0 THEN N'Personel pasif' WHEN p.sicil_no IS NULL THEN N'Kadroda yok' ELSE N'E-posta adresi yok (Özlük''te tanımlı değil)' END
        FROM #s s LEFT JOIN gorev.personel p ON p.sicil_no = s.sicil
        WHERE (p.sicil_no IS NULL OR p.aktif = 0 OR NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NULL)
          AND NOT EXISTS (SELECT 1 FROM gorev.haftalik_ozet_gonderim g WHERE g.hafta_bas = @bas AND g.sicil_no = s.sicil);
    DECLARE @atl INT = @@ROWCOUNT;
    IF @yaz = 1 AND @atl > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'HAFTALIK_OZET_ATLANDI', N'haftalik_ozet_gonderim', CONVERT(NVARCHAR(10), @bas, 23), CONCAT(@atl, N' alıcı atlandı (adres yok/pasif)'));
    SELECT @bas AS hafta_bas, s.sicil AS sicil_no, p.adi_soyadi AS ad, p.eposta, s.tur
    FROM #s s JOIN gorev.personel p ON p.sicil_no = s.sicil
    WHERE p.aktif = 1 AND NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NOT NULL
    ORDER BY CASE s.tur WHEN 'EK' THEN 1 WHEN 'SORUMLU' THEN 2 ELSE 3 END, p.adi_soyadi;
END;
GO

-- Bir alıcının tablosu (sp_matris_hafta ile aynı sütunlar). EK: tüm tablo; SORUMLU: sorumlu olduğu görevlerdeki kişiler + kendisi; SAHA: yalnız kendisi.
CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_icerik
    @bas DATE, @sicil NVARCHAR(50), @tur VARCHAR(10)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özeti yalnız Merkez Yönetici gönderir.', 1;
    IF @tur NOT IN ('EK','SORUMLU','SAHA') THROW 50024, N'Tür EK, SORUMLU ya da SAHA olmalı.', 1;
    SET @bas = gorev.fn_hafta_basi(@bas);
    DECLARE @bit DATE = DATEADD(DAY, 6, @bas);
    CREATE TABLE #m (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT, adi_soyadi NVARCHAR(500) COLLATE DATABASE_DEFAULT, bolum NVARCHAR(500) COLLATE DATABASE_DEFAULT, gsm NVARCHAR(100) COLLATE DATABASE_DEFAULT,
                     hucreler_json NVARCHAR(MAX) COLLATE DATABASE_DEFAULT, izinler_json NVARCHAR(MAX) COLLATE DATABASE_DEFAULT);
    INSERT INTO #m EXEC gorev.sp_matris_hafta @bas = @bas, @sadece_gorevli = 1;
    SELECT m.sicil_no, m.adi_soyadi, m.bolum, m.hucreler_json, m.izinler_json FROM #m m
    WHERE @tur = 'EK' OR m.sicil_no = @sicil
       OR (@tur = 'SORUMLU' AND EXISTS (SELECT 1 FROM gorev.atamalar a JOIN gorev.talepler t ON t.id = a.talep_id
                                         WHERE a.sicil_no = m.sicil_no AND a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit AND t.sorumlu_sicil_no = @sicil))
    ORDER BY m.adi_soyadi;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_kaydet
    @bas DATE, @sicil NVARCHAR(50), @tur VARCHAR(10), @durum VARCHAR(12), @hata NVARCHAR(400) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özeti yalnız Merkez Yönetici gönderir.', 1;
    IF @durum NOT IN ('GONDERILDI','HATA','ATLANDI') OR @tur NOT IN ('EK','SORUMLU','SAHA') THROW 50024, N'Durum ya da tür geçersiz.', 1;
    SET @bas = gorev.fn_hafta_basi(@bas);
    MERGE gorev.haftalik_ozet_gonderim AS h
    USING (SELECT @bas AS hafta_bas, @sicil AS sicil_no) AS k ON h.hafta_bas = k.hafta_bas AND h.sicil_no = k.sicil_no
    WHEN MATCHED THEN UPDATE SET durum = @durum, hata = LEFT(@hata, 400), tur = @tur, gonderen = ORIGINAL_LOGIN(), zaman = SYSDATETIME()
    WHEN NOT MATCHED THEN INSERT (hafta_bas, sicil_no, tur, durum, hata) VALUES (@bas, @sicil, @tur, @durum, LEFT(@hata, 400));
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (CASE @durum WHEN 'GONDERILDI' THEN N'HAFTALIK_OZET_GONDERILDI' WHEN 'HATA' THEN N'HAFTALIK_OZET_HATA' ELSE N'HAFTALIK_OZET_ATLANDI' END, N'haftalik_ozet_gonderim',
            CONVERT(NVARCHAR(10), @bas, 23) + N'/' + @sicil, LEFT(CONCAT(@tur, ISNULL(N' · ' + @hata, N'')), 400));
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_gecmis
    @adet INT = 200
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özet geçmişini yalnız Merkez Yönetici görür.', 1;
    SELECT TOP (CASE WHEN @adet BETWEEN 1 AND 500 THEN @adet ELSE 200 END)
           CONVERT(CHAR(10), g.hafta_bas, 23) AS hafta, g.sicil_no, p.adi_soyadi AS ad, g.tur, g.durum, g.hata, g.zaman
    FROM gorev.haftalik_ozet_gonderim g LEFT JOIN gorev.personel p ON p.sicil_no = g.sicil_no
    ORDER BY g.zaman DESC, g.hafta_bas DESC;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'63', N'Dilim 83: otomatik haftalık özet e-postası');
GO
