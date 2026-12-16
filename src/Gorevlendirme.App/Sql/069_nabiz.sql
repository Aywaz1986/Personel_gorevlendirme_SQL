-- 069 (Dilim 92): sp_nabiz — hafif yoklama. Arayüz ~10 sn'de bir yalnız bu üç değeri sorar; değer değişmedikçe hiçbir şey yenilenmez.
--   islem  : gorev.islem_log son id (her veri yazan yordam islem_log yazar → herhangi bir veri değişimi bunu artırır)
--   bildirim: çağıranın kendi bildirimlerinin son id'si ve okunmamış sayısı
--   posta  : çağıranın son 48 saatteki giden postalarının durum özeti (posta izleyici için)
-- Ham veri dönmez; kayıtlı her kişi çağırabilir. Yalnız gorev nesneleri okunur; dbo'ya dokunulmaz.
CREATE OR ALTER PROCEDURE gorev.sp_nabiz
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    DECLARE @ben NVARCHAR(50) = ISNULL(gorev.fn_ben_sicil(), N'?'), @login NVARCHAR(256) = ORIGINAL_LOGIN();
    SELECT
        CAST((SELECT ISNULL(MAX(id), 0) FROM gorev.islem_log) AS BIGINT) AS islem,
        CAST((SELECT ISNULL(MAX(id), 0) FROM gorev.bildirimler WHERE sicil_no = @ben) AS BIGINT) AS bildirim,
        CAST((SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = @ben AND okundu = 0) AS BIGINT) AS okunmamis,
        CAST((SELECT ISNULL(CHECKSUM_AGG(CHECKSUM(k.id, k.durum)), 0) FROM gorev.eposta_kuyrugu k
              WHERE k.gonderen = @login AND k.durum <> 'ATLANDI' AND k.olusturma >= DATEADD(HOUR, -48, SYSDATETIME())) AS BIGINT) AS posta;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'69', N'Dilim 92: sp_nabiz hafif yoklama');
GO
