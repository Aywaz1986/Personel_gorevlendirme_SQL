-- Dilim 70: kapalı görevi (REDDEDILDI / GERI_CEKILDI / IPTAL) kalıcı sil. Yalnız Merkez Yönetici. Deneme aşamasında sahte verilerle açılan görevler analizi bozmasın diye.
-- @id verilirse o talep, NULL ise kapalı olan TÜM talepler silinir. Talebe bağlı gün, öneri, atama, bildirim, e-posta kuyruğu, revize, devir ve atanamadı kayıtları da gider.
-- Denetim kaydı (islem_log) silinmez; her silme için TALEP_SIL satırı yazılır. Açık (onay bekleyen / atanmış / taslak) talep silinmez. Sunucuda SINANMADI (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_talep_sil
    @id INT = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Kapalı görevi yalnız Merkez Yönetici siler.', 1;
    BEGIN TRANSACTION;
    CREATE TABLE #s (id INT NOT NULL PRIMARY KEY, kod NVARCHAR(20) COLLATE DATABASE_DEFAULT NULL, durum VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #s (id, kod, durum)
    SELECT t.id, t.kod, t.durum FROM gorev.talepler t WITH (UPDLOCK)
    WHERE t.durum IN ('REDDEDILDI','GERI_CEKILDI','IPTAL') AND (@id IS NULL OR t.id = @id);
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM #s)
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM gorev.talepler WHERE id = @id) THROW 50024, N'Talep bulunamadı.', 1;
        THROW 50024, N'Yalnız kapalı (reddedilen, geri çekilen, iptal edilen) görev silinir.', 1;
    END;
    DELETE k FROM gorev.eposta_kuyrugu k WHERE k.talep_id IN (SELECT id FROM #s) OR k.bildirim_id IN (SELECT b.id FROM gorev.bildirimler b WHERE b.talep_id IN (SELECT id FROM #s));
    DELETE FROM gorev.bildirimler WHERE talep_id IN (SELECT id FROM #s);
    UPDATE gorev.atamalar SET cikaran_talep_id = NULL WHERE cikaran_talep_id IN (SELECT id FROM #s) AND talep_id NOT IN (SELECT id FROM #s);
    DELETE FROM gorev.atamalar WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.revize_talepleri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.sorumlu_devir WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_gun_atanamadi WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_oneri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talep_gunleri WHERE talep_id IN (SELECT id FROM #s);
    DELETE FROM gorev.talepler WHERE id IN (SELECT id FROM #s);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    SELECT N'TALEP_SIL', N'talepler', CAST(id AS NVARCHAR(50)), LEFT(kod + N' (' + durum + N') kalıcı silindi', 400) FROM #s;
    COMMIT TRANSACTION;
    SELECT COUNT(*) AS silinen FROM #s;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'48', N'Dilim 70: sp_talep_sil');
GO
