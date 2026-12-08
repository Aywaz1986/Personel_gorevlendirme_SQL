-- Dilim 66: (1) e-posta olay 19 "Personel atanamadı" (GUN_ATANAMADI bildirimi postaya döner), (2) toplu "atanamadı" bildirimi,
-- (3) personeli eksik günler listesi, (4) atanamayan günler raporu. dbo'ya dokunmaz. Sunucuda SINANMADI (CI sql-test sınar).
INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
 (19, N'Personel atanamadı (gün bildirildi)', N'Talebin proje sorumlusu', N'HASC Görevlendirme - Personel Atanamadı ({talep_no} - {proje_adi})',
  N'DURUM: PERSONEL ATANAMADI' + NCHAR(10) + N'' + NCHAR(10) + N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Talebinizin bir veya birkaç gün/dilimine saha personeli atanamamıştır. Bu günler talepten çıkarılmış, talep kalan günlerle devam etmektedir. Gerekirse revize ile yeni tarih veya personel talep edebilirsiniz.' + NCHAR(10) + N'' + NCHAR(10) + N'📇 Talep No: {talep_no}' + NCHAR(10) + N'📍 Konum: {konum}' + NCHAR(10) + N'🕣 Saat: {saat}' + NCHAR(10) + N'📅 Tarih: {tarih_araligi}' + NCHAR(10) + N'📑 Proje: {proje_adi}' + NCHAR(10) + N'📡 Faaliyet: {faaliyet}' + NCHAR(10) + N'🙋‍♀️ Saha Personeli: {saha_personeli}' + NCHAR(10) + N'👷 Proje Sorumlusu: {sorumlu}' + NCHAR(10) + N'📌 Neden / Bilgi: {mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'🔗 [Talebi İncele]({uygulama_linki})',
  N'HASC Görevlendirme - Personel Atanamadı ({talep_no} - {proje_adi})',
  N'DURUM: PERSONEL ATANAMADI' + NCHAR(10) + N'' + NCHAR(10) + N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Talebinizin bir veya birkaç gün/dilimine saha personeli atanamamıştır. Bu günler talepten çıkarılmış, talep kalan günlerle devam etmektedir. Gerekirse revize ile yeni tarih veya personel talep edebilirsiniz.' + NCHAR(10) + N'' + NCHAR(10) + N'📇 Talep No: {talep_no}' + NCHAR(10) + N'📍 Konum: {konum}' + NCHAR(10) + N'🕣 Saat: {saat}' + NCHAR(10) + N'📅 Tarih: {tarih_araligi}' + NCHAR(10) + N'📑 Proje: {proje_adi}' + NCHAR(10) + N'📡 Faaliyet: {faaliyet}' + NCHAR(10) + N'🙋‍♀️ Saha Personeli: {saha_personeli}' + NCHAR(10) + N'👷 Proje Sorumlusu: {sorumlu}' + NCHAR(10) + N'📌 Neden / Bilgi: {mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'🔗 [Talebi İncele]({uygulama_linki})', 1, 0);
INSERT INTO gorev.eposta_tur_ayar (tur, ad, acik, olay_no) VALUES ('GUN_ATANAMADI', N'Personel atanamadı (gün bildirildi)', 1, 19);
GO

-- Birden çok gün/dilimi tek işlemde (atomik) bildirir; tek bildirim/posta gider. @gunler: [{"tarih":"2026-12-08","zaman":"TAM"}, ...]
CREATE OR ALTER PROCEDURE gorev.sp_gun_atanamadi_coklu
    @talep_id INT,
    @gunler   NVARCHAR(MAX),
    @neden    NVARCHAR(300)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Atanamayan günü yalnız Merkez Yönetici bildirir.', 1;
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @neden IS NULL THROW 50024, N'Nedeni yazın (ör. uygun personel bulunamadı).', 1;
    IF @gunler IS NULL OR ISJSON(@gunler) = 0 THROW 50024, N'Gün listesi geçersiz.', 1;
    CREATE TABLE #g (tarih DATE NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #g (tarih, zaman)
    SELECT DISTINCT TRY_CONVERT(DATE, j.tarih, 23), UPPER(LTRIM(RTRIM(j.zaman)))
    FROM OPENJSON(@gunler) WITH (tarih NVARCHAR(30) '$.tarih', zaman NVARCHAR(10) '$.zaman') j;
    IF NOT EXISTS (SELECT 1 FROM #g) THROW 50024, N'En az bir gün seçin.', 1;
    IF EXISTS (SELECT 1 FROM #g WHERE tarih IS NULL OR zaman IS NULL OR zaman NOT IN ('TAM','OO','OS')) THROW 50024, N'Gün ve zaman dilimi geçersiz.', 1;
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Bu durumdaki talepte gün bildirilemez.', 1;
    SELECT x.tarih, x.zaman, g.kisi_sayisi AS istenen,
           (SELECT COUNT(*) FROM gorev.atamalar a WHERE a.talep_id = @talep_id AND a.tarih = x.tarih AND a.zaman_dilimi = x.zaman AND a.durum = 'AKTIF') AS aktif
    INTO #h
    FROM #g x LEFT JOIN gorev.talep_gunleri g WITH (UPDLOCK) ON g.talep_id = @talep_id AND g.tarih = x.tarih AND g.zaman_dilimi = x.zaman;
    IF EXISTS (SELECT 1 FROM #h WHERE istenen IS NULL) THROW 50024, N'Seçilen günlerden biri bu talepte yok.', 1;
    IF EXISTS (SELECT 1 FROM #h WHERE aktif >= istenen) THROW 50024, N'Seçilen günlerden birinde eksik personel yok.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.talep_gunleri t WHERE t.talep_id = @talep_id
                   AND NOT EXISTS (SELECT 1 FROM #h h WHERE h.aktif = 0 AND h.tarih = t.tarih AND h.zaman = t.zaman_dilimi))
        THROW 50024, N'Talepte başka gün kalmıyor; talebin tamamı karşılanamıyorsa talebi reddedin ya da iptal edin.', 1;
    INSERT INTO gorev.talep_gun_atanamadi (talep_id, tarih, zaman_dilimi, eksik_kisi, neden)
    SELECT @talep_id, tarih, zaman, istenen - aktif, @neden FROM #h;
    DELETE t FROM gorev.talep_gunleri t JOIN #h h ON h.tarih = t.tarih AND h.zaman = t.zaman_dilimi AND h.aktif = 0 WHERE t.talep_id = @talep_id;
    UPDATE t SET kisi_sayisi = h.aktif FROM gorev.talep_gunleri t JOIN #h h ON h.tarih = t.tarih AND h.zaman = t.zaman_dilimi AND h.aktif > 0 WHERE t.talep_id = @talep_id;
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id) WHERE id = @talep_id;
    DECLARE @eksik INT = (SELECT SUM(istenen - aktif) FROM #h);
    DECLARE @tarihler NVARCHAR(300) = ISNULL(STUFF((SELECT N', ' + CONVERT(CHAR(10), tarih, 104) + CASE zaman WHEN 'TAM' THEN N'' WHEN 'OO' THEN N' (ÖÖ)' ELSE N' (ÖS)' END
                                            FROM #h ORDER BY tarih, zaman FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'');
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id)
        VALUES (@sahip, 'GUN_ATANAMADI', LEFT(@kod + N': ' + @tarihler + N' için toplam ' + CAST(@eksik AS NVARCHAR(10)) + N' kişilik personel atanamadı (' + @neden + N').', 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'GUN_ATANAMADI', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @tarihler, N' eksik ', @eksik, N': ', @neden), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, @eksik AS eksik, (SELECT COUNT(*) FROM #h) AS gun FROM gorev.talepler WHERE id = @talep_id;
END;
GO

-- Personeli eksik günler: ataması başlamış (KISMEN_ATANDI) taleplerde, bugünden itibaren @gun gün içinde istenenden az aktif atama olan gün/dilimler.
CREATE OR ALTER PROCEDURE gorev.sp_acikta_gunler
    @gun INT = 14
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Eksik günleri yalnız Merkez Yönetici görür.', 1;
    IF @gun IS NULL OR @gun < 1 OR @gun > 120 SET @gun = 14;
    SELECT t.id AS talep_id, t.kod, g.tarih, g.zaman_dilimi AS zaman, g.kisi_sayisi AS istenen, x.aktif AS atanan, g.kisi_sayisi - x.aktif AS eksik,
           ISNULL(sp.adi_soyadi, N'-') AS sorumlu, ISNULL(h1.ad, N'-') AS ana, ISNULL(h4.ad, N'-') AS yerleske
    FROM gorev.talepler t
    JOIN gorev.talep_gunleri g ON g.talep_id = t.id
    CROSS APPLY (SELECT COUNT(*) AS aktif FROM gorev.atamalar a WHERE a.talep_id = t.id AND a.tarih = g.tarih AND a.zaman_dilimi = g.zaman_dilimi AND a.durum = 'AKTIF') x
    LEFT JOIN gorev.personel sp ON sp.sicil_no = t.sorumlu_sicil_no
    LEFT JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    LEFT JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    LEFT JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    LEFT JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE t.durum = 'KISMEN_ATANDI' AND g.tarih >= CAST(SYSDATETIME() AS DATE) AND g.tarih <= DATEADD(DAY, @gun, CAST(SYSDATETIME() AS DATE))
      AND x.aktif < g.kisi_sayisi
    ORDER BY g.tarih, t.kod, g.zaman_dilimi;
END;
GO

-- Atanamayan günler raporu (Yönetici tümü, Proje Sorumlusu yalnız kendi talepleri).
CREATE OR ALTER PROCEDURE gorev.sp_analiz_atanamadi
    @bas DATE,
    @bit DATE,
    @ana NVARCHAR(200) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @yon BIT = gorev.fn_yonetici_mi(), @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    IF @yon = 0 AND gorev.fn_sorumlu_mu() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    IF @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 1100 THROW 50024, N'Tarih aralığı en fazla 3 yıl olabilir.', 1;
    SET @ana = NULLIF(LTRIM(RTRIM(ISNULL(@ana, N''))), N'');
    SELECT a.id, a.tarih, a.zaman_dilimi AS zaman, t.id AS talep_id, t.kod, ISNULL(h1.ad, N'-') AS ana, ISNULL(h3.ad, N'-') AS faaliyet, ISNULL(h4.ad, N'-') AS yerleske,
           a.eksik_kisi, a.neden, a.kaydeden, a.kayit_zamani
    FROM gorev.talep_gun_atanamadi a
    JOIN gorev.talepler t ON t.id = a.talep_id
    LEFT JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    LEFT JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    LEFT JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    LEFT JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    WHERE a.tarih BETWEEN @bas AND @bit AND (@yon = 1 OR t.sorumlu_sicil_no = @ben) AND (@ana IS NULL OR h1.ad = @ana)
    ORDER BY a.tarih DESC, t.kod, a.zaman_dilimi;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'44', N'Dilim 66: olay 19, sp_gun_atanamadi_coklu, sp_acikta_gunler, sp_analiz_atanamadi');
GO
