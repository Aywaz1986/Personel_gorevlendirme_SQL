-- 039 (Dilim 56): (1) rapor onay e-postaları (olay 17-18), (2) sp_sayaclar.rapor_onay, (3) ikame: görevde personel değişikliği her durumda ikame listesine düşer,
-- (4) arayüz ayarları (bağlantı kutusu konumu, logo/filigran) veritabanında: gorev.arayuz_ayar. SINANMADI (gerçek sunucu); CI'da SqlTests çalışır.

INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
 (17, N'Rapor onay bekliyor', N'Yöneticiler', N'[Görevlendirme] Onay Bekleyen Sağlık Raporu', N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] Onay Bekleyen Sağlık Raporu', N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}', 1, 0);
INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
 (18, N'Rapor onaylandı / reddedildi', N'Raporu yükleyen personel', N'[Görevlendirme] Sağlık Raporunuz Hakkında', N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] Sağlık Raporunuz Hakkında', N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}', 1, 0);
INSERT INTO gorev.eposta_tur_ayar (tur, ad, acik, olay_no) VALUES ('RAPOR_ONAY_BEKLIYOR', N'Rapor onay bekliyor', 1, 17), ('RAPOR_ONAY', N'Rapor onaylandı', 1, 18), ('RAPOR_RED', N'Rapor reddedildi', 1, 18);
GO

CREATE OR ALTER PROCEDURE gorev.sp_sayaclar
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    DECLARE @ben NVARCHAR(50) = ISNULL(gorev.fn_ben_sicil(), N'?'), @yon BIT = gorev.fn_yonetici_mi(), @sor BIT = gorev.fn_sorumlu_mu();
    SELECT
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.talepler WHERE durum = 'ONAY_BEKLIYOR') END AS bekleyen_talep,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.izin_talepleri WHERE durum = 'ONAY_BEKLIYOR') END AS izin_onay,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.revize_talepleri WHERE durum = 'BEKLIYOR')
             WHEN @sor = 1 THEN (SELECT COUNT(*) FROM gorev.revize_talepleri r JOIN gorev.talepler t ON t.id = r.talep_id WHERE r.durum = 'BEKLIYOR' AND t.sorumlu_sicil_no = @ben) END AS revize_bekleyen,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.fn_ikame_bekleyenler())
             WHEN @sor = 1 THEN (SELECT COUNT(*) FROM gorev.fn_ikame_bekleyenler() WHERE sorumlu_sicil_no = @ben) END AS ikame_uyari,
        CASE WHEN @sor = 1 THEN (SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = @ben AND okundu = 0 AND tur = 'ATANDI') END AS onaylanan,
        CASE WHEN @sor = 1 THEN (SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = @ben AND okundu = 0 AND tur = 'REDDEDILDI') END AS reddedilen,
        (SELECT COUNT(*) FROM gorev.bildirimler WHERE sicil_no = @ben AND okundu = 0) AS bildirim,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.raporlar WHERE durum = 'ONAY_BEKLIYOR') END AS rapor_onay,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(DISTINCT a.sicil_no) FROM gorev.atamalar a WHERE a.durum = 'AKTIF' AND a.tarih = CAST(SYSDATETIME() AS DATE)) END AS sahada_bugun,
        CASE WHEN @yon = 1 THEN (SELECT COUNT(*) FROM gorev.fn_rol_kisileri(N'SAHA')) END AS saha_toplam;
END;
GO

CREATE OR ALTER FUNCTION gorev.fn_ikame_bekleyenler ()
RETURNS TABLE
AS
RETURN
    SELECT d.talep_id, d.kod, d.sorumlu_sicil_no, d.sicil_no, d.adi_soyadi, d.neden, MIN(d.tarih) AS ilk_tarih, MAX(d.tarih) AS son_tarih, COUNT(*) AS gun
    FROM (
    SELECT a.talep_id, t.kod, t.sorumlu_sicil_no, a.sicil_no, p.adi_soyadi, x.neden, a.tarih
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    CROSS APPLY (SELECT CASE
            WHEN EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = a.sicil_no AND r.durum = 'AKTIF' AND a.tarih BETWEEN r.ilk_tarih AND r.son_tarih) THEN 'RAPOR'
            WHEN p.aktif = 0 OR (p.ayrilis_tarihi IS NOT NULL AND p.ayrilis_tarihi <= a.tarih) THEN 'AYRILDI'
            WHEN NOT EXISTS (SELECT 1 FROM gorev.rol_bolum_eslestirme e WHERE e.bolum = p.bolum)
                 AND NOT EXISTS (SELECT 1 FROM gorev.kullanici_yetki_istisna i WHERE i.sicil_no = p.sicil_no AND i.aktif = 1) THEN 'BIRIM'
            END AS neden) x
    WHERE a.durum = 'AKTIF' AND a.tarih >= CAST(SYSDATETIME() AS DATE) AND t.durum IN ('KISMEN_ATANDI', 'TAMAMEN_ATANDI') AND x.neden IS NOT NULL
    UNION ALL
    -- Başka göreve atanan kişi: çakışmada çıkarılan atama, o gün/dilimde kadro hâlâ eksikse ikame bekler.
    SELECT a.talep_id, t.kod, t.sorumlu_sicil_no, a.sicil_no, p.adi_soyadi, CASE WHEN a.cikaran_talep_id IS NOT NULL THEN 'BASKA_GOREV' WHEN a.cikarma_nedeni LIKE N'İzin onaylandı:%' THEN 'IZIN_CIKARILDI' ELSE 'GOREVDEN_CIKARILDI' END, a.tarih
    FROM gorev.atamalar a
    JOIN gorev.talepler t ON t.id = a.talep_id
    JOIN gorev.personel p ON p.sicil_no = a.sicil_no
    JOIN gorev.talep_gunleri g ON g.talep_id = a.talep_id AND g.tarih = a.tarih AND g.zaman_dilimi = a.zaman_dilimi
    WHERE a.durum = 'CIKARILDI' AND (a.cikaran_talep_id IS NOT NULL AND a.cikaran_talep_id <> a.talep_id OR a.cikarma_nedeni LIKE N'Yönetici çıkardı:%' OR a.cikarma_nedeni LIKE N'İzin onaylandı:%')
      AND a.tarih >= CAST(SYSDATETIME() AS DATE) AND t.durum IN ('ONAY_BEKLIYOR', 'KISMEN_ATANDI', 'TAMAMEN_ATANDI')
      AND (SELECT COUNT(*) FROM gorev.atamalar z WHERE z.talep_id = a.talep_id AND z.tarih = a.tarih AND z.zaman_dilimi = a.zaman_dilimi AND z.durum = 'AKTIF') < g.kisi_sayisi
    ) d
    GROUP BY d.talep_id, d.kod, d.sorumlu_sicil_no, d.sicil_no, d.adi_soyadi, d.neden;
GO

CREATE OR ALTER PROCEDURE gorev.sp_atama_ikame
    @talep_id INT,
    @eski     NVARCHAR(50),
    @yeni     NVARCHAR(50),
    @bastan   DATE = NULL,
    @karar    VARCHAR(10) = 'REDDET',
    @neden    NVARCHAR(300) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'İkame yalnız Merkez Yönetici tarafından yapılır.', 1;
    SET @eski = LTRIM(RTRIM(ISNULL(@eski, N''))); SET @yeni = LTRIM(RTRIM(ISNULL(@yeni, N'')));
    SET @karar = UPPER(LTRIM(RTRIM(ISNULL(@karar, 'REDDET'))));
    SET @neden = NULLIF(LTRIM(RTRIM(ISNULL(@neden, N''))), N'');
    IF @karar NOT IN ('REDDET','CIKAR') THROW 50024, N'Karar REDDET ya da CIKAR olmalı.', 1;
    IF @eski = @yeni THROW 50024, N'Eski ve yeni kişi aynı olamaz.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.personel WHERE sicil_no = @yeni AND aktif = 1) THROW 50024, N'Yeni kişi kadroda yok ya da pasif.', 1;
    SET @bastan = ISNULL(@bastan, CAST(SYSDATETIME() AS DATE));
    BEGIN TRANSACTION;
    DECLARE @durum VARCHAR(20), @kod NVARCHAR(20), @sahip NVARCHAR(50), @eski_ad NVARCHAR(200), @yeni_ad NVARCHAR(200);
    SELECT @durum = durum, @kod = kod, @sahip = sorumlu_sicil_no FROM gorev.talepler WITH (UPDLOCK) WHERE id = @talep_id;
    IF @@ROWCOUNT = 0 THROW 50024, N'Talep bulunamadı.', 1;
    IF @durum NOT IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') THROW 50024, N'Yalnız atama yapılmış talepte ikame yapılır.', 1;
    SELECT @eski_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @eski;
    SELECT @yeni_ad = adi_soyadi FROM gorev.personel WHERE sicil_no = @yeni;
    CREATE TABLE #m (atama_id INT NOT NULL, tarih DATE NOT NULL, zaman VARCHAR(3) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #m (atama_id, tarih, zaman)
    SELECT id, tarih, zaman_dilimi FROM gorev.atamalar WITH (UPDLOCK) WHERE talep_id = @talep_id AND sicil_no = @eski AND durum = 'AKTIF' AND tarih >= @bastan;
    -- Başka göreve atanıp çıkarılmış kişinin eksik kalan günleri (Dilim 54): eski kişi zaten çıkarılmıştır, yalnız yeni kişi atanır.
    DECLARE @baska BIT = 0;
    IF NOT EXISTS (SELECT 1 FROM #m)
    BEGIN
        INSERT INTO #m (atama_id, tarih, zaman)
        SELECT a.id, a.tarih, a.zaman_dilimi FROM gorev.atamalar a WITH (UPDLOCK)
        JOIN gorev.talep_gunleri g ON g.talep_id = a.talep_id AND g.tarih = a.tarih AND g.zaman_dilimi = a.zaman_dilimi
        WHERE a.talep_id = @talep_id AND a.sicil_no = @eski AND a.durum = 'CIKARILDI' AND (a.cikaran_talep_id IS NOT NULL OR a.cikarma_nedeni LIKE N'Yönetici çıkardı:%' OR a.cikarma_nedeni LIKE N'İzin onaylandı:%') AND a.tarih >= @bastan
          AND (SELECT COUNT(*) FROM gorev.atamalar z WHERE z.talep_id = a.talep_id AND z.tarih = a.tarih AND z.zaman_dilimi = a.zaman_dilimi AND z.durum = 'AKTIF') < g.kisi_sayisi;
        IF EXISTS (SELECT 1 FROM #m) SET @baska = 1;
    END;
    IF @durum = 'ONAY_BEKLIYOR' AND @baska = 0 THROW 50024, N'Yalnız atama yapılmış talepte ikame yapılır.', 1;
    IF NOT EXISTS (SELECT 1 FROM #m) THROW 50024, N'Eski kişinin bu talepte değiştirilecek aktif ataması yok.', 1;
    DECLARE @json NVARCHAR(MAX) = (SELECT @yeni AS sicil, CONVERT(CHAR(10), tarih, 23) AS tarih, zaman FROM #m ORDER BY tarih FOR JSON PATH);
    IF @karar = 'REDDET' AND EXISTS (SELECT 1 FROM gorev.fn_atama_cakisma(@talep_id, @json))
    BEGIN
        DECLARE @mesaj NVARCHAR(500) = N'Çakışma var: ' + ISNULL(STUFF((SELECT TOP (5) N'; ' + @yeni_ad + N' ' + CONVERT(CHAR(10), c.tarih, 104) + N' (' + t.kod + N')'
            FROM gorev.fn_atama_cakisma(@talep_id, @json) c JOIN gorev.talepler t ON t.id = c.cakisan_talep_id ORDER BY c.tarih
            FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'');
        THROW 50030, @mesaj, 1;
    END;
    IF @baska = 0
    UPDATE a SET durum = 'CIKARILDI', cikaran_hesap = ORIGINAL_LOGIN(), cikarma_tarihi = SYSDATETIME(), cikarma_nedeni = LEFT(N'İkame: ' + @yeni_ad + ISNULL(N' (' + @neden + N')', N''), 300)
    FROM gorev.atamalar a JOIN #m m ON m.atama_id = a.id;
    UPDATE gorev.talepler SET durum = gorev.fn_talep_durum(@talep_id) WHERE id = @talep_id;
    CREATE TABLE #r (talep_id INT, durum VARCHAR(20), atanan INT, cikarilan INT, uyari NVARCHAR(200) NULL);
    INSERT INTO #r EXEC gorev.sp_atama_onayla @talep_id, @json, @karar;
    DECLARE @n INT = (SELECT COUNT(*) FROM #m);
    IF @baska = 0
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@eski, 'IKAME_CIKTI', LEFT(@kod + N' görevinden ikame ile çıkarıldınız (' + @yeni_ad + N' atandı).', 500), @talep_id);
    INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@yeni, 'IKAME_ATANDI', LEFT(@kod + N' görevine ikame olarak atandınız (' + @eski_ad + N' yerine, ' + CAST(@n AS NVARCHAR(10)) + N' kişi-gün).', 500), @talep_id);
    IF @sahip <> ISNULL(gorev.fn_ben_sicil(), N'')
        INSERT INTO gorev.bildirimler (sicil_no, tur, mesaj, talep_id) VALUES (@sahip, 'IKAME', LEFT(@kod + N': ' + @eski_ad + N' yerine ' + @yeni_ad + N' atandı (' + CAST(@n AS NVARCHAR(10)) + N' kişi-gün).', 500), @talep_id);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ATAMA_IKAME', N'talepler', CAST(@talep_id AS NVARCHAR(60)), LEFT(CONCAT(@kod, N' ', @eski, N' -> ', @yeni, N' ', @n, N' kişi-gün'), 400));
    COMMIT TRANSACTION;
    SELECT @talep_id AS talep_id, durum, @n AS degisen, (SELECT TOP (1) cikarilan FROM #r) AS cikarilan, (SELECT TOP (1) uyari FROM #r) AS uyari FROM gorev.talepler WHERE id = @talep_id;
END;
GO

CREATE TABLE gorev.arayuz_ayar (
    anahtar     VARCHAR(40) NOT NULL CONSTRAINT PK_arayuz_ayar PRIMARY KEY,
    deger       NVARCHAR(MAX) NOT NULL,
    guncelleyen NVARCHAR(256) NULL,
    guncelleme  DATETIME2(0) NOT NULL CONSTRAINT DF_arayuz_ayar_guncelleme DEFAULT SYSDATETIME(),
    CONSTRAINT CK_arayuz_ayar_anahtar CHECK (anahtar IN ('pencere','logo')),
    CONSTRAINT CK_arayuz_ayar_json CHECK (ISJSON(deger) = 1),
    CONSTRAINT CK_arayuz_ayar_boyut CHECK (LEN(deger) <= 600000)
);
GO
CREATE OR ALTER PROCEDURE gorev.sp_arayuz_ayar_oku
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_kayitli_mi() = 0 THROW 50023, N'Bu işlem için yetkiniz yok.', 1;
    SELECT anahtar, deger FROM gorev.arayuz_ayar;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_arayuz_ayar_yaz
    @anahtar VARCHAR(40),
    @deger   NVARCHAR(MAX) = NULL      -- NULL: ayarı kaldır
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Arayüz ayarlarını yalnız Merkez Yönetici değiştirir.', 1;
    IF @anahtar NOT IN ('pencere','logo') THROW 50024, N'Bilinmeyen ayar anahtarı.', 1;
    IF @deger IS NOT NULL AND (ISJSON(@deger) = 0 OR LEN(@deger) > 600000) THROW 50024, N'Ayar değeri geçersiz ya da çok büyük.', 1;
    BEGIN TRANSACTION;
    IF @deger IS NULL DELETE FROM gorev.arayuz_ayar WHERE anahtar = @anahtar;
    ELSE IF EXISTS (SELECT 1 FROM gorev.arayuz_ayar WITH (UPDLOCK) WHERE anahtar = @anahtar)
        UPDATE gorev.arayuz_ayar SET deger = @deger, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE anahtar = @anahtar;
    ELSE INSERT INTO gorev.arayuz_ayar (anahtar, deger, guncelleyen) VALUES (@anahtar, @deger, ORIGINAL_LOGIN());
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'ARAYUZ_AYAR', N'arayuz_ayar', @anahtar, CASE WHEN @deger IS NULL THEN N'kaldırıldı' ELSE N'güncellendi (' + CAST(LEN(@deger) AS NVARCHAR(12)) + N' karakter)' END);
    COMMIT TRANSACTION;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'39', N'Dilim 56: rapor e-postaları, ikame genişletme, arayuz_ayar');
GO
