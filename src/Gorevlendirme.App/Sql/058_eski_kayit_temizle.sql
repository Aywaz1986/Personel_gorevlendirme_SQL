-- Dilim 80: Veri bekletme (yalnız Yönetici). İşlem günlüğü (islem_log) DEĞİŞMEZ tasarımdır (INSTEAD OF tetikleyici) ve burada silinmez;
-- yalnız teslim edilmiş/atlanmış eski e-posta kuyruğu satırları temizlenir. @sadece_say = 1 iken hiçbir şey silinmez, adetler döner. Sınanmadı (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_eski_kayit_temizle
    @ay         INT = 18,
    @sadece_say BIT = 1
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Veri temizliğini yalnız Merkez Yönetici yapabilir.', 1;
    IF @ay IS NULL OR @ay < 6 OR @ay > 120 THROW 50024, N'Bekletme süresi 6 ile 120 ay arasında olmalı.', 1;
    DECLARE @sinir DATETIME2(0) = DATEADD(MONTH, -@ay, SYSDATETIME());
    DECLARE @silinecek INT = (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum IN ('GONDERILDI', 'ATLANDI') AND olusturma < @sinir);
    DECLARE @silinen INT = 0;
    IF @sadece_say = 0 AND @silinecek > 0
    BEGIN
        DELETE FROM gorev.eposta_kuyrugu WHERE durum IN ('GONDERILDI', 'ATLANDI') AND olusturma < @sinir;
        SET @silinen = @@ROWCOUNT;
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        VALUES (N'VERI_TEMIZLIK', N'eposta_kuyrugu', N'-', LEFT(CONCAT(@silinen, N' satır silindi (', @ay, N' aydan eski, gönderilmiş/atlanmış)'), 400));
    END;
    SELECT @ay AS ay, CONVERT(CHAR(10), @sinir, 23) AS sinir_tarih, @silinecek AS eposta_silinecek, @silinen AS eposta_silinen,
           (SELECT COUNT(*) FROM gorev.eposta_kuyrugu) AS eposta_toplam,
           (SELECT COUNT(*) FROM gorev.islem_log) AS gunluk_toplam;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'58', N'Dilim 80: eski kayıt temizliği');
GO
