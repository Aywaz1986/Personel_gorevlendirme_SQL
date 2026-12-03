-- 035_eposta_takip: kişinin kendi gönderim durumunu görmesi (Gönderim takibi ekranı) ve hatalı postaları tekrar denemesi. SINANMADI (gerçek sunucu).
-- Herkes yalnız KENDİ gönderdiği (gonderen = ORIGINAL_LOGIN()) postaları görür; başkasının satırına dokunamaz.

CREATE OR ALTER PROCEDURE gorev.sp_eposta_benim
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ben NVARCHAR(256) = ORIGINAL_LOGIN();
    SELECT TOP (100) k.id, k.durum, k.deneme, k.hata, p.adi_soyadi AS alici, k.alici_adres AS adres, k.cc, k.olay_no, k.konu,
           CONVERT(CHAR(16), k.olusturma, 120) AS olusturma, CONVERT(CHAR(16), k.gonderim, 120) AS gonderim,
           CASE WHEN k.durum = 'GONDERILIYOR' THEN DATEDIFF(SECOND, k.guncelleme, SYSDATETIME()) END AS bekle_sn
    FROM gorev.eposta_kuyrugu k JOIN gorev.personel p ON p.sicil_no = k.alici_sicil
    WHERE k.gonderen = @ben AND k.durum <> 'ATLANDI' AND k.olusturma >= DATEADD(HOUR, -48, SYSDATETIME())
    ORDER BY k.id DESC;
END;
GO

-- @id NULL: kişinin tüm hatalı postaları sıraya yeniden alınır.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_tekrar
    @id INT = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ben NVARCHAR(256) = ORIGINAL_LOGIN(), @n INT;
    UPDATE gorev.eposta_kuyrugu SET durum = 'BEKLIYOR', deneme = 0, hata = NULL, guncelleme = SYSDATETIME()
    WHERE gonderen = @ben AND durum = 'HATA' AND (@id IS NULL OR id = @id);
    SET @n = @@ROWCOUNT;
    IF @n > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        VALUES (N'EPOSTA_TEKRAR', N'eposta_kuyrugu', ISNULL(CAST(@id AS NVARCHAR(20)), N'*'), CAST(@n AS NVARCHAR(10)) + N' hatalı posta yeniden sıraya alındı');
    SELECT @n AS adet;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'35', N'Gönderim takibi: sp_eposta_benim, sp_eposta_tekrar');
GO
