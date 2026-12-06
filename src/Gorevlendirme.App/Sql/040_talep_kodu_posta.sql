-- 040_talep_kodu_posta: Yeni talepte posta/bildirimde talep numarası "TLP-0-0000" çıkıyordu (Murat 5.12.2026).
-- Neden: talep kodu (yıl + sıra) AFTER INSERT tetikleyicisi trg_talepler_kod'da atanır; tr_talep_eposta aynı INSERT'te ondan ÖNCE çalışıp
-- henüz 0 olan kodu okuyordu (hem {mesaj} hem {talep_no}); tetikleyici sırası belirsizdir.
-- Çözüm (sıradan bağımsız): posta, kod atanmış olduğu anda gönderilir. INSERT satırında yil_sira hep 0 olduğundan INSERT yolu posta üretmez;
-- trg_talepler_kod'un yil_sira 0→n UPDATE'i (iç içe tetikleyici) ya da durumun ONAY_BEKLIYOR'a geçişi (yil_sira>0) postayı üretir.
-- T-SQL sunucuda SINANMADI (CI sql-test sınar).
CREATE OR ALTER TRIGGER gorev.tr_talep_eposta ON gorev.talepler AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #eposta_kaynak (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
    DECLARE @g TABLE (id INT PRIMARY KEY, kod NVARCHAR(50), sorumlu NVARCHAR(50), acan NVARCHAR(256), kaynak NVARCHAR(20));
    INSERT INTO @g (id, kod, sorumlu, acan, kaynak)
    SELECT i.id, i.kod, i.sorumlu_sicil_no, i.acan_hesap, i.kaynak FROM inserted i
    WHERE i.durum = 'ONAY_BEKLIYOR' AND i.yil_sira > 0
      AND EXISTS (SELECT 1 FROM deleted d WHERE d.id = i.id AND (d.durum <> 'ONAY_BEKLIYOR' OR d.yil_sira = 0));
    IF NOT EXISTS (SELECT 1 FROM @g) RETURN;
    -- Olay 1: onay bekleyen talep, Yöneticilere
    INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj)
    SELECT NULL, 'TALEP_GONDER', y.sicil_no, g.id, g.kod + N' onayınızı bekliyor.' FROM @g g CROSS JOIN gorev.fn_yonetici_sicilleri() y;
    -- Olay 16: vekâleten açıldıysa Proje Sorumlusuna ve vekâleten açan kişiye
    INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj)
    SELECT NULL, 'TALEP_VEKALET', r.sicil_no, g.id,
           LEFT(g.kod + N' talebi ' + ISNULL(va.adi_soyadi, g.acan) + N' tarafından ' + ISNULL(sa.adi_soyadi, g.sorumlu) + N' adına vekâleten onaya gönderildi.', 500)
    FROM @g g
    CROSS APPLY (SELECT gorev.fn_hesap_sicil(g.acan) AS vekil) v
    LEFT JOIN gorev.personel va ON va.sicil_no = v.vekil
    LEFT JOIN gorev.personel sa ON sa.sicil_no = g.sorumlu
    CROSS APPLY (VALUES (g.sorumlu), (v.vekil)) r (sicil_no)
    WHERE ISNULL(g.kaynak, N'') <> N'ESKI_ARAC' AND v.vekil IS NOT NULL AND g.sorumlu IS NOT NULL AND v.vekil <> g.sorumlu AND r.sicil_no IS NOT NULL;
    EXEC gorev.sp_eposta_uret;
END;
GO

GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'40', N'Talep kodu postada TLP-0-0000 düzeltmesi: posta kod atanınca gönderilir');
GO
