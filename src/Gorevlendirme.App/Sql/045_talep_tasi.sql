-- Dilim 67: görevi başka tarihe taşı (ertele/öne al). Tüm günler aynı gün sayısı kadar kayar; atamalar kişileriyle birlikte taşınır.
-- Yeni tarihte izin/rapor/başka görev çakışması olan kişinin ataması çıkarılır (gün açıkta kalır; "Personeli eksik günler" ve ikame uyarısından görülür).
-- Sunucuda SINANMADI (CI sql-test sınar).
CREATE OR ALTER PROCEDURE gorev.sp_talep_tasi
    @id       INT,
    @yeni_ilk DATE,
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Görevi başka tarihe taşımayı yalnız Merkez Yönetici yapar.', 1;
    SET @neden = LTRIM(RTRIM(ISNULL(@neden, N'')));
    IF LEN(@neden) < 3 THROW 50024, N'Taşıma nedeni en az 3 karakter olmalı.', 1;
    IF @yeni_ilk IS NULL THROW 50024, N'Yeni ilk gün geçersiz.', 1;
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50), @ilk DATE, @son DATE;
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no, @ilk = ilk_tarih, @son = son_tarih FROM gorev.talepler WITH (UPDLOCK) WHERE id = @id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki talep taşınamaz.', 1;
    DECLARE @fark INT = DATEDIFF(DAY, @ilk, @yeni_ilk);
    IF @fark = 0 THROW 50024, N'Yeni ilk gün mevcut ilk günle aynı.', 1;
    IF @yeni_ilk < CAST(SYSDATETIME() AS DATE) THROW 50024, N'Görev geçmiş bir tarihe taşınamaz.', 1;

    -- Günleri kaydır (sil-ekle: örtüşen kaydırmada anahtar çakışmasın)
    CREATE TABLE #gn (tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL, kisi INT NOT NULL);
    INSERT INTO #gn (tarih, zaman, kisi) SELECT tarih, zaman_dilimi, kisi_sayisi FROM gorev.talep_gunleri WHERE talep_id = @id;
    DELETE FROM gorev.talep_gunleri WHERE talep_id = @id;
    INSERT INTO gorev.talep_gunleri (talep_id, tarih, zaman_dilimi, kisi_sayisi) SELECT @id, DATEADD(DAY, @fark, tarih), zaman, kisi FROM #gn;
    UPDATE gorev.talepler SET ilk_tarih = DATEADD(DAY, @fark, ilk_tarih), son_tarih = DATEADD(DAY, @fark, son_tarih), guncelleme = SYSDATETIME() WHERE id = @id;

    -- Yeni tarihte çakışan atamalar çıkarılır
    CREATE TABLE #cak (id INT NOT NULL PRIMARY KEY);
    INSERT INTO #cak (id)
    SELECT a.id FROM gorev.atamalar a
    WHERE a.talep_id = @id AND a.durum = 'AKTIF' AND (
        EXISTS (SELECT 1 FROM gorev.izin_talepleri it
                JOIN gorev.izin_gunleri ig ON ig.izin_id = it.id AND ig.tarih = DATEADD(DAY, @fark, a.tarih) AND ig.durum = 'ONAYLI'
                     AND (ig.zaman_dilimi = 'TAM' OR a.zaman_dilimi = 'TAM' OR ig.zaman_dilimi = a.zaman_dilimi)
                WHERE it.sicil_no = a.sicil_no AND it.durum = 'ONAYLANDI')
     OR EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = a.sicil_no AND r.durum = 'AKTIF' AND DATEADD(DAY, @fark, a.tarih) BETWEEN r.ilk_tarih AND r.son_tarih)
     OR EXISTS (SELECT 1 FROM gorev.atamalar a2 WHERE a2.sicil_no = a.sicil_no AND a2.tarih = DATEADD(DAY, @fark, a.tarih) AND a2.durum = 'AKTIF' AND a2.talep_id <> @id
                AND (a2.zaman_dilimi = 'TAM' OR a.zaman_dilimi = 'TAM' OR a2.zaman_dilimi = a.zaman_dilimi)));
    DECLARE @cakisan INT = (SELECT COUNT(*) FROM #cak);
    UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'Görev ertelendi; yeni tarihte çakışma', 300)
    FROM gorev.atamalar a JOIN #cak c ON c.id = a.id;
    -- Kalan atamalar aynı fark kadar kayar
    UPDATE gorev.atamalar SET tarih = DATEADD(DAY, @fark, tarih) WHERE talep_id = @id AND durum = 'AKTIF';
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@id) WHERE id = @id AND durum <> 'ONAY_BEKLIYOR';

    DECLARE @metin NVARCHAR(500) = LEFT(@kod + N' görevi ' + CONVERT(CHAR(10), DATEADD(DAY, @fark, @ilk), 104) + N' - ' + CONVERT(CHAR(10), DATEADD(DAY, @fark, @son), 104) + N' tarihlerine taşındı: ' + @neden, 500);
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
    SELECT DISTINCT a.sicil_no, 'GOREV_ERTELENDI', @metin, @id FROM gorev.atamalar a WHERE a.talep_id = @id AND a.durum = 'AKTIF';
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'GOREV_ERTELENDI', LEFT(@metin + CASE WHEN @cakisan > 0 THEN N' (' + CAST(@cakisan AS NVARCHAR(10)) + N' atama yeni tarihte çakıştığı için çıkarıldı)' ELSE N'' END, 500), @id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'TALEP_TASI', N'talepler', CAST(@id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' fark=', @fark, N' cakisan=', @cakisan, N': ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @id AS talep_id, durum, @fark AS fark, @cakisan AS cakisan FROM gorev.talepler WHERE id = @id;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'45', N'Dilim 67: sp_talep_tasi');
GO
