-- 031: Bölümden personel bazlı hariç tutma (Dilim 47). Bir Özlük bölümüne toplu SORUMLU/SAHA rolü verildiğinde, bölümdeki belirli kişiler
-- sicil bazında rolün dışında bırakılabilir (gorev.rol_personel_haric). Yalnız bölüm kuralından gelen rolü kaldırır; kişi bazlı istisna
-- (kullanici_yetki_istisna) her zaman bölüm kuralının önündedir ve hariç tutmadan etkilenmez. Hariç tutulan kişi saha/sorumlu listelerinde görünmez,
-- ve başka istisnası yoksa sistemde yetkisiz sayılır. Ayrıca fn_kayitli_mi artık yalnız SORUMLU/SAHA bölümlerini sayar (KAPSAM DIŞI (DISI) bölümü
-- sunucu kapılarından geçiyordu; sp_ben zaten doğru çözüyordu). gorev.* dışına dokunmaz. Sınanmadı (gerçek sunucu yok); sql-test: PersonelHaricTests.
IF OBJECT_ID(N'gorev.rol_personel_haric', N'U') IS NULL
CREATE TABLE gorev.rol_personel_haric (
    sicil_no   NVARCHAR(50)  NOT NULL CONSTRAINT PK_rol_personel_haric PRIMARY KEY CONSTRAINT FK_rol_personel_haric_personel REFERENCES gorev.personel (sicil_no),
    aciklama   NVARCHAR(300) NULL,
    guncelleyen NVARCHAR(256) NOT NULL CONSTRAINT DF_rol_personel_haric_u DEFAULT ORIGINAL_LOGIN(),
    guncelleme DATETIME2(0)  NOT NULL CONSTRAINT DF_rol_personel_haric_g DEFAULT SYSDATETIME()
);
GO

CREATE OR ALTER FUNCTION gorev.fn_kayitli_mi ()
RETURNS BIT
AS
BEGIN
    DECLARE @hesap NVARCHAR(256) = ORIGINAL_LOGIN();
    DECLARE @i INT = (
        SELECT TOP (1) CASE WHEN i.yonetici_mi = 1 OR i.sorumlu_mu = 1 OR i.saha_mi = 1 THEN 1 ELSE 0 END
        FROM gorev.kullanici_yetki_istisna i
        WHERE i.aktif = 1 AND gorev.fn_hesap_eslesir(i.hesap, @hesap) = 1
        ORDER BY i.id);
    IF @i IS NOT NULL RETURN CAST(@i AS BIT);
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM gorev.personel p
        JOIN gorev.rol_bolum_eslestirme e ON e.bolum = p.bolum AND e.rol IN (N'SORUMLU', N'SAHA')
        WHERE p.aktif = 1 AND gorev.fn_hesap_eslesir(p.kullanici_adi, @hesap) = 1
          AND NOT EXISTS (SELECT 1 FROM gorev.rol_personel_haric h WHERE h.sicil_no = p.sicil_no)
    ) THEN 1 ELSE 0 END;
END;
GO

CREATE OR ALTER FUNCTION gorev.fn_sorumlu_mu ()
RETURNS BIT
AS
BEGIN
    DECLARE @hesap NVARCHAR(256) = ORIGINAL_LOGIN();
    DECLARE @i BIT = (
        SELECT TOP (1) i.sorumlu_mu FROM gorev.kullanici_yetki_istisna i
        WHERE i.aktif = 1 AND gorev.fn_hesap_eslesir(i.hesap, @hesap) = 1 ORDER BY i.id);
    IF @i IS NOT NULL RETURN @i;
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM gorev.personel p
        JOIN gorev.rol_bolum_eslestirme e ON e.bolum = p.bolum AND e.rol = N'SORUMLU'
        WHERE p.aktif = 1 AND gorev.fn_hesap_eslesir(p.kullanici_adi, @hesap) = 1
          AND NOT EXISTS (SELECT 1 FROM gorev.rol_personel_haric h WHERE h.sicil_no = p.sicil_no)
    ) THEN 1 ELSE 0 END;
END;
GO

CREATE OR ALTER FUNCTION gorev.fn_rol_kisileri (@rol NVARCHAR(10))
RETURNS TABLE
AS RETURN
(
    SELECT p.sicil_no, p.adi_soyadi, p.bolum
    FROM gorev.personel p
    OUTER APPLY (SELECT TOP (1) i.sorumlu_mu, i.saha_mi, i.saha_listede FROM gorev.kullanici_yetki_istisna i
                 WHERE i.aktif = 1 AND (i.sicil_no = p.sicil_no
                    OR gorev.fn_hesap_eslesir(i.hesap, p.kullanici_adi) = 1
                    OR gorev.fn_hesap_eslesir(p.kullanici_adi, i.hesap) = 1) ORDER BY i.id) x
    WHERE p.aktif = 1
      AND ((x.sorumlu_mu IS NOT NULL AND ((@rol = N'SORUMLU' AND x.sorumlu_mu = 1) OR (@rol = N'SAHA' AND x.saha_mi = 1 AND x.saha_listede = 1)))
        OR (x.sorumlu_mu IS NULL AND EXISTS (SELECT 1 FROM gorev.rol_bolum_eslestirme e WHERE e.bolum = p.bolum AND e.rol = @rol)
           AND NOT EXISTS (SELECT 1 FROM gorev.rol_personel_haric h WHERE h.sicil_no = p.sicil_no)))
);
GO

CREATE OR ALTER PROCEDURE gorev.sp_ben
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hesap NVARCHAR(256) = ORIGINAL_LOGIN();
    DECLARE @istisna BIT = 0, @y BIT = 0, @s BIT = 0, @h BIT = 0, @p_aktif BIT = 0, @kaynak NVARCHAR(20) = N'YOK';
    DECLARE @sicil NVARCHAR(50), @ad NVARCHAR(200), @bolum NVARCHAR(500);

    SELECT TOP (1) @istisna = 1, @y = i.yonetici_mi, @s = i.sorumlu_mu, @h = i.saha_mi, @sicil = i.sicil_no
    FROM gorev.kullanici_yetki_istisna i
    WHERE i.aktif = 1 AND gorev.fn_hesap_eslesir(i.hesap, @hesap) = 1
    ORDER BY i.id;

    SELECT TOP (1) @sicil = p.sicil_no, @ad = p.adi_soyadi, @bolum = p.bolum, @p_aktif = p.aktif
    FROM gorev.personel p
    WHERE (@sicil IS NOT NULL AND p.sicil_no = @sicil)
       OR (@sicil IS NULL AND p.aktif = 1 AND gorev.fn_hesap_eslesir(p.kullanici_adi, @hesap) = 1)
    ORDER BY p.aktif DESC, p.id;

    IF @istisna = 1
        SET @kaynak = N'ISTISNA';
    ELSE IF @p_aktif = 1
    BEGIN
        SELECT @s = CASE WHEN e.rol = N'SORUMLU' THEN 1 ELSE 0 END,
               @h = CASE WHEN e.rol = N'SAHA' THEN 1 ELSE 0 END,
               @kaynak = N'BOLUM'
        FROM gorev.rol_bolum_eslestirme e
        WHERE e.bolum = @bolum
          AND NOT EXISTS (SELECT 1 FROM gorev.rol_personel_haric h WHERE h.sicil_no = @sicil);
    END;

    SELECT @hesap AS hesap,
           CAST(CASE WHEN @y = 1 OR @s = 1 OR @h = 1 THEN 1 ELSE 0 END AS BIT) AS kayitli,
           ISNULL(@ad, @hesap) AS adi_soyadi, @sicil AS sicil_no, @bolum AS bolum,
           @y AS yonetici, @s AS sorumlu, @h AS saha,
           CASE WHEN @y = 1 OR @s = 1 OR @h = 1 THEN @kaynak ELSE N'YOK' END AS kaynak;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_kadro_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT p.sicil_no, p.adi_soyadi, p.bolum, p.kullanici_adi, p.aktif,
           CASE WHEN ist.id IS NOT NULL THEN N'ISTISNA' ELSE e.rol END AS rol,
           CAST(CASE WHEN h.sicil_no IS NOT NULL THEN 1 ELSE 0 END AS BIT) AS haric
    FROM gorev.personel p
    LEFT JOIN gorev.rol_bolum_eslestirme e ON e.bolum = p.bolum
    LEFT JOIN gorev.rol_personel_haric h ON h.sicil_no = p.sicil_no
    OUTER APPLY (SELECT TOP (1) i.id FROM gorev.kullanici_yetki_istisna i
                 WHERE i.aktif = 1 AND (i.sicil_no = p.sicil_no
                    OR gorev.fn_hesap_eslesir(i.hesap, p.kullanici_adi) = 1
                    OR gorev.fn_hesap_eslesir(p.kullanici_adi, i.hesap) = 1)) ist
    ORDER BY p.adi_soyadi;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_haric_kaydet
    @sicil_json NVARCHAR(MAX),
    @haric      BIT,
    @aciklama   NVARCHAR(300) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF ISJSON(@sicil_json) <> 1 THROW 50024, N'Personel listesi okunamadı.', 1;
    CREATE TABLE #s (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY);
    INSERT #s (sicil_no) SELECT DISTINCT LTRIM(RTRIM(CAST(value AS NVARCHAR(50)))) FROM OPENJSON(@sicil_json) WHERE LTRIM(RTRIM(CAST(value AS NVARCHAR(50)))) <> N'';
    IF NOT EXISTS (SELECT 1 FROM #s) THROW 50024, N'Personel seçilmedi.', 1;
    IF EXISTS (SELECT 1 FROM #s s WHERE NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = s.sicil_no)) THROW 50024, N'Personel bulunamadı.', 1;
    SET @aciklama = NULLIF(LTRIM(RTRIM(ISNULL(@aciklama, N''))), N'');
    DECLARE @adet INT = (SELECT COUNT(*) FROM #s);
    BEGIN TRANSACTION;
    IF @haric = 1
    BEGIN
        UPDATE h SET aciklama = @aciklama, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME()
        FROM gorev.rol_personel_haric h JOIN #s s ON s.sicil_no = h.sicil_no;
        INSERT gorev.rol_personel_haric (sicil_no, aciklama)
        SELECT s.sicil_no, @aciklama FROM #s s WHERE NOT EXISTS (SELECT 1 FROM gorev.rol_personel_haric h WHERE h.sicil_no = s.sicil_no);
    END
    ELSE DELETE h FROM gorev.rol_personel_haric h JOIN #s s ON s.sicil_no = h.sicil_no;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'HARIC', N'rol_personel_haric', CAST(@adet AS NVARCHAR(20)) + N' kişi',
            CASE WHEN @haric = 1 THEN N'bölüm rolünden hariç tutuldu: ' ELSE N'bölüm rolüne dahil edildi: ' END + LEFT(STUFF((SELECT N',' + sicil_no FROM #s FOR XML PATH(N'')), 1, 1, N''), 200));
    COMMIT TRANSACTION;
END;
GO

GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'31', N'Bolumden gelen rolde kisi bazli haric tutma: rol_personel_haric, sp_haric_kaydet');
GO
