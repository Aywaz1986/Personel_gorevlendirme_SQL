-- 033_eposta_bildirim: uygulama içi bildirimlerden otomatik e-posta (Outlook COM, işlemi yapan kişinin bilgisayarı gönderir).
-- Akış: gorev.bildirimler INSERT -> tetik -> gorev.eposta_kuyrugu (gonderen = işlemi yapan) -> o kişinin uygulaması sp_eposta_al ile alır,
-- Outlook ile gönderir, sp_eposta_sonuc ile sonucu yazar. Tür bazında açma/kapama: eposta_tur_ayar; genel anahtar: sistem_ayarlari EPOSTA_BILDIRIM.
-- Kişinin kendi işlemi için kendisine posta üretilmez. SINANMADI (gerçek sunucu).

CREATE TABLE gorev.eposta_tur_ayar (
    tur        VARCHAR(20)   NOT NULL CONSTRAINT PK_eposta_tur_ayar PRIMARY KEY,
    ad         NVARCHAR(100) NOT NULL,
    acik       BIT           NOT NULL CONSTRAINT DF_eposta_tur_ayar_acik DEFAULT 1,
    guncelleyen NVARCHAR(256) NULL,
    guncelleme DATETIME2(0)  NOT NULL CONSTRAINT DF_eposta_tur_ayar_guncelleme DEFAULT SYSDATETIME()
);
GO

INSERT INTO gorev.eposta_tur_ayar (tur, ad) VALUES
 ('ATANDI', N'Göreve atandınız'), ('ATAMA_IKAME', N'İkame ataması'), ('IKAME', N'İkame'),
 ('IKAME_ATANDI', N'İkame olarak atandınız'), ('IKAME_CIKTI', N'İkame görevinden çıkarıldınız'),
 ('CIKARILDI', N'Görevden çıkarıldınız'), ('GOREV_CIKARILDI', N'Görevden çıkarıldınız'),
 ('ATAMA_CIKAR_YONETICI', N'Görevden çıkarma (yönetici kararı)'), ('GOREV_UZATILDI', N'Görev uzatıldı'),
 ('GOREV_IPTAL', N'Görev iptal edildi'), ('TALEP_IPTAL', N'Talep iptal edildi'),
 ('ERKEN_BITIS', N'Görev erken bitirildi'), ('TALEP_ERKEN_BITIS', N'Talep erken bitirildi'),
 ('SORUMLU_DEVIR', N'Sorumlu devri'), ('PROJE_DEGISTI', N'Proje değişti'),
 ('REVIZE_ISTE', N'Revize istendi'), ('REVIZE_TALEP', N'Revize talebi'), ('REVIZE_ONAY', N'Revize onaylandı'),
 ('REVIZE_UYGULA', N'Revize uygulandı'), ('REVIZE_RET', N'Revize reddedildi'),
 ('IZIN_TALEP', N'İzin talebi'), ('IZIN_KAYDET', N'İzin kaydı'), ('IZIN_ONAY', N'İzin onaylandı'),
 ('IZIN_RET', N'İzin reddedildi'), ('IZIN_KISALT', N'İzin kısaltıldı'), ('IZIN_CIKARILDI', N'İzin günü çıkarıldı'),
 ('RAPOR_CAKISMA', N'Rapor çakışması'), ('REDDEDILDI', N'Talep reddedildi'), ('TALEP_RED', N'Talep reddedildi');
GO

INSERT INTO gorev.sistem_ayarlari (anahtar, deger, aciklama)
VALUES (N'EPOSTA_BILDIRIM', N'1', N'1 = bildirimler için otomatik e-posta üretilir; 0 = üretilmez');
GO

CREATE TABLE gorev.eposta_kuyrugu (
    id          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_eposta_kuyrugu PRIMARY KEY,
    bildirim_id INT NOT NULL CONSTRAINT FK_eposta_kuyrugu_bildirim REFERENCES gorev.bildirimler (id),
    alici_sicil NVARCHAR(50) NOT NULL,
    alici_adres NVARCHAR(320) NULL,
    konu        NVARCHAR(200) NOT NULL,
    govde       NVARCHAR(1000) NOT NULL,
    talep_id    INT NULL,
    durum       VARCHAR(12) NOT NULL CONSTRAINT DF_eposta_kuyrugu_durum DEFAULT 'BEKLIYOR',
    deneme      INT NOT NULL CONSTRAINT DF_eposta_kuyrugu_deneme DEFAULT 0,
    hata        NVARCHAR(400) NULL,
    gonderen    NVARCHAR(256) NOT NULL CONSTRAINT DF_eposta_kuyrugu_gonderen DEFAULT ORIGINAL_LOGIN(),
    olusturma   DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_kuyrugu_olusturma DEFAULT SYSDATETIME(),
    guncelleme  DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_kuyrugu_guncelleme DEFAULT SYSDATETIME(),
    gonderim    DATETIME2(0) NULL,
    CONSTRAINT CK_eposta_kuyrugu_durum CHECK (durum IN ('BEKLIYOR','GONDERILIYOR','GONDERILDI','HATA','ATLANDI'))
);
GO
CREATE INDEX IX_eposta_kuyrugu_gonderen ON gorev.eposta_kuyrugu (gonderen, durum, id);
GO

CREATE TRIGGER gorev.tr_bildirim_eposta ON gorev.bildirimler AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL((SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'EPOSTA_BILDIRIM'), N'1') <> N'1' RETURN;
    DECLARE @ben NVARCHAR(50) = gorev.fn_ben_sicil();
    INSERT INTO gorev.eposta_kuyrugu (bildirim_id, alici_sicil, alici_adres, konu, govde, talep_id, durum, hata)
    SELECT i.id, i.sicil_no, p.eposta,
           LEFT(N'Görevlendirme: ' + ISNULL(a.ad, i.tur), 200),
           LEFT(i.mesaj + ISNULL(N'  (' + t.kod + N')', N''), 1000),
           i.talep_id,
           CASE WHEN p.eposta IS NULL OR p.aktif = 0 THEN 'ATLANDI' ELSE 'BEKLIYOR' END,
           CASE WHEN p.aktif = 0 THEN N'Personel pasif' WHEN p.eposta IS NULL THEN N'E-posta adresi yok (Özlük''te tanımlı değil)' END
    FROM inserted i
    JOIN gorev.personel p ON p.sicil_no = i.sicil_no
    LEFT JOIN gorev.eposta_tur_ayar a ON a.tur = i.tur
    LEFT JOIN gorev.talepler t ON t.id = i.talep_id
    WHERE ISNULL(a.acik, 1) = 1
      AND i.sicil_no <> ISNULL(@ben, N'');
END;
GO

-- Bu bilgisayarın göndereceği postaları alır (yalnız işlemi yapan kişinin kendi satırları). Takılı kalmış (10 dk) satırlar yeniden sıraya girer.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_al
    @adet INT = 20
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ben NVARCHAR(256) = ORIGINAL_LOGIN();
    IF @adet IS NULL OR @adet < 1 SET @adet = 20;
    IF @adet > 100 SET @adet = 100;
    UPDATE gorev.eposta_kuyrugu SET durum = 'BEKLIYOR', guncelleme = SYSDATETIME()
    WHERE gonderen = @ben AND durum = 'GONDERILIYOR' AND guncelleme < DATEADD(MINUTE, -10, SYSDATETIME());
    IF @@ROWCOUNT > 0   -- takılı kalmış (uygulama yarıda kapanmış) satırlar yeniden sıraya alındı: iz bırak
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'EPOSTA_TAKILAN', N'eposta_kuyrugu', N'-', N'Takılı kalan postalar yeniden sıraya alındı');
    ;WITH k AS (
        SELECT TOP (@adet) * FROM gorev.eposta_kuyrugu WITH (UPDLOCK, READPAST)
        WHERE gonderen = @ben AND durum = 'BEKLIYOR' AND deneme < 5 ORDER BY id)
    UPDATE k SET durum = 'GONDERILIYOR', deneme = deneme + 1, guncelleme = SYSDATETIME()
    OUTPUT inserted.id, inserted.alici_sicil, inserted.alici_adres, inserted.konu, inserted.govde, inserted.talep_id, inserted.deneme;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_sonuc
    @id    INT,
    @ok    BIT,
    @hata  NVARCHAR(400) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE gorev.eposta_kuyrugu
       SET durum = CASE WHEN @ok = 1 THEN 'GONDERILDI' WHEN deneme >= 5 THEN 'HATA' ELSE 'BEKLIYOR' END,
           hata = CASE WHEN @ok = 1 THEN NULL ELSE LEFT(@hata, 400) END,
           gonderim = CASE WHEN @ok = 1 THEN SYSDATETIME() ELSE gonderim END,
           guncelleme = SYSDATETIME()
     WHERE id = @id AND gonderen = ORIGINAL_LOGIN() AND durum = 'GONDERILIYOR';
    IF @@ROWCOUNT > 0 AND (@ok = 1 OR EXISTS (SELECT 1 FROM gorev.eposta_kuyrugu WHERE id = @id AND durum = 'HATA'))
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
        SELECT CASE WHEN @ok = 1 THEN N'EPOSTA_GONDER' ELSE N'EPOSTA_HATA' END, N'eposta_kuyrugu', CAST(@id AS NVARCHAR(20)),
               LEFT(N'Alıcı sicil ' + k.alici_sicil + N': ' + k.konu + CASE WHEN @ok = 1 THEN N'' ELSE N' — ' + ISNULL(k.hata, N'') END, 400)
        FROM gorev.eposta_kuyrugu k WHERE k.id = @id;
END;
GO

-- Özet: kendi bekleyenlerim; Yönetici için tüm kuyruk.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_ozet
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ben NVARCHAR(256) = ORIGINAL_LOGIN(), @yon BIT = gorev.fn_yonetici_mi();
    SELECT
      (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE gonderen = @ben AND durum IN ('BEKLIYOR','GONDERILIYOR')) AS benim_bekleyen,
      (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum IN ('BEKLIYOR','GONDERILIYOR') AND @yon = 1) AS toplam_bekleyen,
      (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum = 'HATA' AND @yon = 1) AS toplam_hata,
      (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum = 'ATLANDI' AND @yon = 1) AS toplam_atlanan,
      (SELECT COUNT(*) FROM gorev.eposta_kuyrugu WHERE durum = 'GONDERILDI' AND @yon = 1) AS toplam_gonderilen,
      CAST(CASE WHEN ISNULL((SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'EPOSTA_BILDIRIM'), N'1') = N'1' THEN 1 ELSE 0 END AS BIT) AS genel_acik,
      CAST(CASE WHEN EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = gorev.fn_ben_sicil() AND p.eposta IS NOT NULL) THEN 1 ELSE 0 END AS BIT) AS adresim_var;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_liste
    @durum VARCHAR(12) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT TOP (200) k.id, k.durum, k.deneme, k.hata, p.adi_soyadi AS alici, k.alici_adres, k.konu,
           CONVERT(CHAR(16), k.olusturma, 120) AS olusturma, CONVERT(CHAR(16), k.gonderim, 120) AS gonderim, k.gonderen
    FROM gorev.eposta_kuyrugu k JOIN gorev.personel p ON p.sicil_no = k.alici_sicil
    WHERE @durum IS NULL OR k.durum = @durum
    ORDER BY k.id DESC;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_tur_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT a.tur, a.ad, a.acik FROM gorev.eposta_tur_ayar a
    UNION ALL
    SELECT DISTINCT b.tur, b.tur, CAST(1 AS BIT) FROM gorev.bildirimler b
    WHERE NOT EXISTS (SELECT 1 FROM gorev.eposta_tur_ayar a WHERE a.tur = b.tur)
    ORDER BY 2;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_tur_kaydet
    @tur  VARCHAR(20),
    @acik BIT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF @tur IS NULL OR LEN(LTRIM(RTRIM(@tur))) = 0 OR @acik IS NULL THROW 50024, N'Bildirim türü ya da durum eksik.', 1;
    IF EXISTS (SELECT 1 FROM gorev.eposta_tur_ayar WHERE tur = @tur)
        UPDATE gorev.eposta_tur_ayar SET acik = @acik, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE tur = @tur;
    ELSE IF EXISTS (SELECT 1 FROM gorev.bildirimler WHERE tur = @tur)
        INSERT gorev.eposta_tur_ayar (tur, ad, acik, guncelleyen) VALUES (@tur, @tur, @acik, ORIGINAL_LOGIN());
    ELSE THROW 50024, N'Bilinmeyen bildirim türü.', 1;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_AYAR', N'eposta_tur_ayar', @tur, CASE WHEN @acik = 1 THEN N'e-posta açıldı' ELSE N'e-posta kapatıldı' END);
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_genel_kaydet
    @acik BIT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF @acik IS NULL THROW 50024, N'Durum eksik.', 1;
    UPDATE gorev.sistem_ayarlari SET deger = CASE WHEN @acik = 1 THEN N'1' ELSE N'0' END, guncelleme = SYSDATETIME() WHERE anahtar = N'EPOSTA_BILDIRIM';
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_AYAR', N'sistem_ayarlari', N'EPOSTA_BILDIRIM', CASE WHEN @acik = 1 THEN N'otomatik e-posta açıldı' ELSE N'otomatik e-posta kapatıldı' END);
END;
GO

-- Hata veren, adresi sonradan tanımlanan ya da başka bilgisayara bağlı kalmış (1 saatten eski) postaları bu bilgisayara üstlenir.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_ustlen
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    UPDATE k SET alici_adres = ISNULL(p.eposta, k.alici_adres), durum = 'BEKLIYOR', deneme = 0, hata = NULL,
                 gonderen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME()
    FROM gorev.eposta_kuyrugu k JOIN gorev.personel p ON p.sicil_no = k.alici_sicil
    WHERE (k.durum = 'HATA'
           OR (k.durum = 'ATLANDI' AND p.eposta IS NOT NULL AND p.aktif = 1)
           OR (k.durum IN ('BEKLIYOR','GONDERILIYOR') AND k.gonderen <> ORIGINAL_LOGIN() AND k.guncelleme < DATEADD(HOUR, -1, SYSDATETIME())));
    SELECT @@ROWCOUNT AS adet;
END;
GO

-- sp_kadro_listele: e-posta adresi de döner (Yetki ekranı, Bölüm Personelleri).
CREATE OR ALTER PROCEDURE gorev.sp_kadro_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT p.sicil_no, p.adi_soyadi, p.bolum, p.kullanici_adi, p.aktif,
           CASE WHEN ist.id IS NOT NULL THEN N'ISTISNA' ELSE e.rol END AS rol,
           CAST(CASE WHEN h.sicil_no IS NOT NULL THEN 1 ELSE 0 END AS BIT) AS haric,
           p.eposta
    FROM gorev.personel p
    LEFT JOIN gorev.rol_bolum_eslestirme e ON e.bolum = p.bolum
    LEFT JOIN gorev.rol_personel_haric h ON h.sicil_no = p.sicil_no
    OUTER APPLY (SELECT TOP (1) i.id FROM gorev.kullanici_yetki_istisna i
                 WHERE i.aktif = 1 AND (i.sicil_no = p.sicil_no
                    OR gorev.fn_hesap_eslesir(i.hesap, p.kullanici_adi) = 1
                    OR gorev.fn_hesap_eslesir(p.kullanici_adi, i.hesap) = 1)) ist
    ORDER BY p.adi_soyadi;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'33', N'E-posta bildirimleri: eposta_kuyrugu, eposta_tur_ayar, tr_bildirim_eposta, sp_eposta_*');
GO
