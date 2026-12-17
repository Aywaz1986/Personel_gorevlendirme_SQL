-- 072 (Dilim 97): sp_personel_eposta_ara — e-posta alıcı kutusunda ad yazınca Özlük kadrosundaki (gorev.personel) adresleri önerir.
-- Yalnız Yönetici; yalnız aktif ve e-posta adresi olan kişiler; en fazla 15 satır. Yalnız gorev nesneleri okunur; dbo'ya dokunulmaz.
-- Sunucuda sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_personel_eposta_ara
    @q NVARCHAR(100)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SET @q = LTRIM(RTRIM(ISNULL(@q, N'')));
    IF LEN(@q) < 2 BEGIN SELECT TOP (0) sicil_no, adi_soyadi, bolum, eposta FROM gorev.personel; RETURN; END;
    SELECT TOP (15) sicil_no, adi_soyadi, bolum, eposta
    FROM gorev.personel
    WHERE aktif = 1 AND eposta IS NOT NULL AND LTRIM(RTRIM(eposta)) <> N''
      AND (CHARINDEX(@q, adi_soyadi) > 0 OR CHARINDEX(@q, eposta) > 0)
    ORDER BY adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'72', N'Dilim 97: sp_personel_eposta_ara');
GO
