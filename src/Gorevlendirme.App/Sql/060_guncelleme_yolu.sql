-- Dilim 80: GUNCELLEME_YOLU ayarı (eski sürümde çalışan exe'ye 'yeni sürümü şuradan alın' yönlendirmesi) + sp_surum_bilgi'ye guncelleme_yolu. Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_surum_bilgi
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        (SELECT MAX(surum) FROM gorev.sema_surumleri)                                         AS sema_surumu,
        (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'MIN_UYGULAMA_SURUMU')       AS min_uygulama_surumu,
        (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'ORTAM')                     AS ortam,
        (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'POLLING_SANIYE')            AS polling_saniye,
        ORIGINAL_LOGIN()                                                                       AS hesap,
        SYSDATETIME()                                                                          AS sunucu_zamani,
        (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'GUNCELLEME_YOLU')           AS guncelleme_yolu;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_sistem_ayar_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Sistem ayarlarını yalnız Merkez Yönetici görür.', 1;
    SELECT anahtar, deger, aciklama, CONVERT(CHAR(16), guncelleme, 120) AS guncelleme
    FROM gorev.sistem_ayarlari WHERE anahtar IN (N'MIN_UYGULAMA_SURUMU', N'ATAMA_UFKU_GUN', N'GUNCELLEME_YOLU') ORDER BY anahtar;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_sistem_ayar_kaydet
    @anahtar NVARCHAR(100),
    @deger   NVARCHAR(500)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Sistem ayarlarını yalnız Merkez Yönetici değiştirebilir.', 1;
    SET @deger = LTRIM(RTRIM(ISNULL(@deger, N'')));
    IF @anahtar = N'ATAMA_UFKU_GUN'
    BEGIN
        IF TRY_CAST(@deger AS INT) IS NULL OR TRY_CAST(@deger AS INT) < 1 OR TRY_CAST(@deger AS INT) > 365 THROW 50024, N'Atama ufku 1 ile 365 gün arasında bir sayı olmalı.', 1;
        SET @deger = CAST(TRY_CAST(@deger AS INT) AS NVARCHAR(10));
    END
    ELSE IF @anahtar = N'MIN_UYGULAMA_SURUMU'
    BEGIN
        IF @deger NOT LIKE N'[0-9]%.[0-9]%.[0-9]%' OR @deger LIKE N'%[^0-9.]%' THROW 50024, N'Sürüm biçimi 1.2.3 olmalı.', 1;
    END
    ELSE IF @anahtar = N'GUNCELLEME_YOLU'
    BEGIN
        IF LEN(@deger) > 300 OR @deger LIKE N'%[<>"|]%' THROW 50024, N'Güncelleme yolu en çok 300 karakter olmalı ve < > " | içermemeli.', 1;
    END
    ELSE THROW 50024, N'Bu ayar buradan değiştirilemez.', 1;

    DECLARE @eski NVARCHAR(500) = (SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = @anahtar);
    IF @eski IS NULL AND @deger <> N''
        INSERT INTO gorev.sistem_ayarlari (anahtar, deger) VALUES (@anahtar, @deger);
    ELSE IF @eski IS NOT NULL
        UPDATE gorev.sistem_ayarlari SET deger = @deger, guncelleme = SYSDATETIME() WHERE anahtar = @anahtar;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'SISTEM_AYAR', N'sistem_ayarlari', @anahtar, LEFT(CONCAT(ISNULL(@eski, N'(yok)'), N' -> ', @deger), 400));
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'60', N'Dilim 80: güncelleme yolu ayarı');
GO
