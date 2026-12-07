-- Dilim 65: Yönetici, bir talebin atama yapılamayan gününü/dilimini bildirir (talebin tamamını reddetmeden).
-- İstenen kişi sayısı o gün/dilimdeki aktif atama sayısına indirilir (aktif atama yoksa gün talepten çıkar); kayıt tutulur,
-- talep durumu yeniden hesaplanır, proje sorumlusuna bildirim gider. Sunucuda SINANMADI (CI sql-test sınar).
CREATE TABLE gorev.talep_gun_atanamadi (
    id           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_talep_gun_atanamadi PRIMARY KEY,
    talep_id     INT NOT NULL CONSTRAINT FK_talep_gun_atanamadi_talep REFERENCES gorev.talepler (id),
    tarih        DATE NOT NULL,
    zaman_dilimi VARCHAR(3) NOT NULL,
    eksik_kisi   INT NOT NULL,
    neden        NVARCHAR(300) NOT NULL,
    kaydeden     NVARCHAR(256) NOT NULL CONSTRAINT DF_talep_gun_atanamadi_kaydeden DEFAULT ORIGINAL_LOGIN(),
    kayit_zamani DATETIME2(0) NOT NULL CONSTRAINT DF_talep_gun_atanamadi_zaman DEFAULT SYSDATETIME(),
    CONSTRAINT CK_talep_gun_atanamadi_zaman CHECK (zaman_dilimi IN ('TAM','OO','OS')),
    CONSTRAINT CK_talep_gun_atanamadi_eksik CHECK (eksik_kisi >= 1)
);
GO
CREATE INDEX IX_talep_gun_atanamadi_talep ON gorev.talep_gun_atanamadi (talep_id);
GO

CREATE OR ALTER PROCEDURE gorev.sp_gun_atanamadi
    @talep_id INT,
    @tarih    DATE,
    @zaman    VARCHAR(3),
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atanamayan günü yalnız Merkez Yönetici bildirir.', 1;
    SET @zaman = UPPER(LTRIM(RTRIM(ISNULL(@zaman, ''))));
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @neden IS NULL THROW 50024, N'Nedeni yazın (ör. uygun personel bulunamadı).', 1;
    IF @tarih IS NULL OR @zaman NOT IN ('TAM','OO','OS') THROW 50024, N'Gün ve zaman dilimi geçersiz.', 1;
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki talepte gün bildirilemez.', 1;
    DECLARE @istenen INT = (SELECT kisi_sayisi FROM gorev.talep_gunleri WITH (UPDLOCK) WHERE talep_id = @talep_id AND tarih = @tarih AND zaman_dilimi = @zaman);
    IF @istenen IS NULL THROW 50024, N'Bu talepte böyle bir gün/dilim yok.', 1;
    DECLARE @aktif INT = (SELECT COUNT(*) FROM gorev.atamalar WHERE talep_id = @talep_id AND tarih = @tarih AND zaman_dilimi = @zaman AND durum = 'AKTIF');
    IF @aktif >= @istenen THROW 50024, N'Bu gün/dilimde eksik personel yok.', 1;
    -- Talepte başka gün kalmıyorsa bildirilecek bir şey de kalmaz: o durumda talep reddedilir/iptal edilir.
    IF @aktif = 0 AND NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri WHERE talep_id = @talep_id AND NOT (tarih = @tarih AND zaman_dilimi = @zaman))
        THROW 50024, N'Talebin tek günü bu; talebin tamamı karşılanamıyorsa talebi reddedin ya da iptal edin.', 1;
    INSERT INTO gorev.talep_gun_atanamadi (talep_id, tarih, zaman_dilimi, eksik_kisi, neden) VALUES (@talep_id, @tarih, @zaman, @istenen - @aktif, @neden);
    IF @aktif = 0 DELETE FROM gorev.talep_gunleri WHERE talep_id = @talep_id AND tarih = @tarih AND zaman_dilimi = @zaman;
    ELSE UPDATE gorev.talep_gunleri SET kisi_sayisi = @aktif WHERE talep_id = @talep_id AND tarih = @tarih AND zaman_dilimi = @zaman;
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id) WHERE id = @talep_id;
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        VALUES (@sahip, 'GUN_ATANAMADI', LEFT(@kod + N': ' + CONVERT(CHAR(10), @tarih, 104) + N' için ' + CAST(@istenen - @aktif AS NVARCHAR(10)) + N' kişilik personel atanamadı (' + @neden + N').', 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'GUN_ATANAMADI', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', CONVERT(CHAR(10), @tarih, 23), N' ', @zaman, N' eksik ', @istenen - @aktif, N': ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, (@istenen - @aktif) AS eksik FROM gorev.talepler WHERE id = @talep_id;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'43', N'Dilim 65: sp_gun_atanamadi, talep_gun_atanamadi');
GO
