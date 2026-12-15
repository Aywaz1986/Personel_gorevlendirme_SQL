-- Dilim 89: (1) ATANAMADI görevi yeniden açma, (2) e-postası eksik olup görevde/yönetimde yer alan kişiler raporu.
-- Sunucuda SINANMADI (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_talep_yeniden_ac
    @talep_id INT,
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atanamadı görevi yalnız Merkez Yönetici yeniden açar.', 1;
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @neden IS NULL OR LEN(@neden) < 3 THROW 50024, N'Yeniden açma nedenini yazın (en az 3 karakter).', 1;
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20);
    SELECT @durum = durum, @kod = kod FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum <> 'ATANAMADI' THROW 50024, N'Yalnız "Atanamadı" olarak kapanmış görev yeniden açılır.', 1;
    DELETE FROM gorev.talep_gun_atanamadi WHERE talep_id = @talep_id;   -- geçmiş islem_log'da kalır
    UPDATE gorev.talepler SET durum = 'ONAY_BEKLIYOR' WHERE id = @talep_id;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'TALEP_YENIDEN_AC', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' yeniden açıldı: ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum FROM gorev.talepler WHERE id = @talep_id;
END;
GO
-- E-posta adresi olmayan (ya da boş) aktif kişiler: önümüzdeki 14 günde ataması olanlar, açık görevin sorumlusu olanlar ve Merkez Yöneticiler.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_eksik_kisiler
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'E-posta eksik raporunu yalnız Merkez Yönetici görür.', 1;
    SELECT p.sicil_no, p.adi_soyadi AS ad, p.bolum,
           CONCAT_WS(N', ',
               CASE WHEN EXISTS (SELECT 1 FROM gorev.atamalar a WHERE a.sicil_no = p.sicil_no AND a.durum = 'AKTIF' AND a.tarih BETWEEN CAST(SYSDATETIME() AS DATE) AND DATEADD(DAY, 14, CAST(SYSDATETIME() AS DATE))) THEN N'14 gün içinde görevi var' END,
               CASE WHEN EXISTS (SELECT 1 FROM gorev.talepler t WHERE t.sorumlu_sicil_no = p.sicil_no AND t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI')) THEN N'açık görevin sorumlusu' END,
               CASE WHEN p.sicil_no IN (SELECT sicil_no FROM gorev.fn_yonetici_sicilleri()) THEN N'Merkez Yönetici' END) AS neden
    FROM gorev.personel p
    WHERE p.aktif = 1 AND NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NULL
      AND (EXISTS (SELECT 1 FROM gorev.atamalar a WHERE a.sicil_no = p.sicil_no AND a.durum = 'AKTIF' AND a.tarih BETWEEN CAST(SYSDATETIME() AS DATE) AND DATEADD(DAY, 14, CAST(SYSDATETIME() AS DATE)))
        OR EXISTS (SELECT 1 FROM gorev.talepler t WHERE t.sorumlu_sicil_no = p.sicil_no AND t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI'))
        OR p.sicil_no IN (SELECT sicil_no FROM gorev.fn_yonetici_sicilleri()))
    ORDER BY p.adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'66', N'Dilim 89: talep yeniden aç, e-posta eksik raporu');
GO
