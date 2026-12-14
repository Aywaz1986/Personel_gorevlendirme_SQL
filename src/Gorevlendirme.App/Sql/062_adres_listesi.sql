-- Dilim 82: kişiye özel kayıtlı e-posta adres listeleri (Haftalık Özet'i e-postayla gönder formunda kullanılır).
-- Her kişi yalnız kendi listelerini görür/değiştirir (sahip = ORIGINAL_LOGIN()). Sınanmadı (CI sql-test sınar).
CREATE TABLE gorev.adres_listesi (
    id        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_adres_listesi PRIMARY KEY,
    sahip     NVARCHAR(256) NOT NULL,
    ad        NVARCHAR(100) NOT NULL,
    adresler  NVARCHAR(1000) NOT NULL,
    guncelleme DATETIME2(0) NOT NULL CONSTRAINT DF_adres_listesi_g DEFAULT SYSDATETIME(),
    CONSTRAINT UQ_adres_listesi UNIQUE (sahip, ad)
);
GO
CREATE OR ALTER PROCEDURE gorev.sp_adres_listesi_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SELECT id, ad, adresler FROM gorev.adres_listesi WHERE sahip = ORIGINAL_LOGIN() ORDER BY ad;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_adres_listesi_kaydet
    @ad NVARCHAR(100),
    @adresler NVARCHAR(1000)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @ad = LTRIM(RTRIM(ISNULL(@ad, N''))); SET @adresler = LTRIM(RTRIM(ISNULL(@adresler, N'')));
    IF LEN(@ad) < 2 THROW 50024, N'Liste adı en az 2 karakter olmalı.', 1;
    IF LEN(@adresler) < 5 THROW 50024, N'Adres listesi boş olamaz.', 1;
    IF (SELECT COUNT(*) FROM gorev.adres_listesi WHERE sahip = ORIGINAL_LOGIN()) >= 50 AND NOT EXISTS (SELECT 1 FROM gorev.adres_listesi WHERE sahip = ORIGINAL_LOGIN() AND ad = @ad)
        THROW 50024, N'En fazla 50 liste kaydedilebilir.', 1;
    MERGE gorev.adres_listesi AS h
    USING (SELECT ORIGINAL_LOGIN() AS sahip, @ad AS ad) AS k ON h.sahip = k.sahip AND h.ad = k.ad
    WHEN MATCHED THEN UPDATE SET adresler = @adresler, guncelleme = SYSDATETIME()
    WHEN NOT MATCHED THEN INSERT (sahip, ad, adresler) VALUES (k.sahip, k.ad, @adresler);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ADRES_LISTESI_KAYDET', N'adres_listesi', LEFT(@ad, 60), N'Kayıtlı e-posta adres listesi kaydedildi');
    SELECT id, ad, adresler FROM gorev.adres_listesi WHERE sahip = ORIGINAL_LOGIN() AND ad = @ad;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_adres_listesi_sil
    @id INT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    DELETE FROM gorev.adres_listesi WHERE id = @id AND sahip = ORIGINAL_LOGIN();
    IF @@ROWCOUNT = 0 THROW 50024, N'Liste bulunamadı.', 1;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ADRES_LISTESI_SIL', N'adres_listesi', CAST(@id AS NVARCHAR(60)), N'Kayıtlı e-posta adres listesi silindi');
END;
GO
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'62', N'Dilim 82: kayıtlı adres listeleri');
GO
