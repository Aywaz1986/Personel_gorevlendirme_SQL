-- Dilim 72 (050): e-posta ayarlarında ALICI (Kime) kuralları. Olay başına ek alıcı (Yöneticiler / Talep sorumlusu / Talebi açan / belirli kişi) ve
-- "standart alıcıya da gönder" anahtarı (zorunlu olaylarda kapatılamaz). CC mantığına dokunmaz. Yalnız gorev.*; dbo'ya dokunulmaz. Sunucuda SINANMADI (CI sql-test sınar).
ALTER TABLE gorev.eposta_taslak ADD standart_alici BIT NOT NULL CONSTRAINT DF_eposta_standart_alici DEFAULT 1;
GO
CREATE TABLE gorev.eposta_alici_kural (
    id          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_eposta_alici_kural PRIMARY KEY,
    olay_no     TINYINT NOT NULL CONSTRAINT FK_eposta_alici_olay REFERENCES gorev.eposta_taslak (olay_no),
    tip         VARCHAR(20) NOT NULL,
    sicil_no    NVARCHAR(50) NULL CONSTRAINT FK_eposta_alici_personel REFERENCES gorev.personel (sicil_no),
    guncelleyen NVARCHAR(256) NULL,
    guncelleme  DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_alici_guncelleme DEFAULT SYSDATETIME(),
    CONSTRAINT CK_eposta_alici_tip CHECK (tip IN ('YONETICILER','TALEP_SORUMLUSU','TALEP_ACAN','KISI')),
    CONSTRAINT CK_eposta_alici_kisi CHECK ((tip = 'KISI' AND sicil_no IS NOT NULL) OR (tip <> 'KISI' AND sicil_no IS NULL))
);
CREATE UNIQUE INDEX UX_eposta_alici_kural ON gorev.eposta_alici_kural (olay_no, tip, sicil_no);
GO
CREATE OR ALTER PROCEDURE gorev.sp_eposta_alici_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT c.olay_no, c.tip, c.sicil_no, p.adi_soyadi, p.eposta
    FROM gorev.eposta_alici_kural c LEFT JOIN gorev.personel p ON p.sicil_no = c.sicil_no
    ORDER BY c.olay_no, c.tip, p.adi_soyadi;
END;
GO
-- Olay listesi: 034'teki yordam + standart_alici ve ek alıcı sayısı.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_olay_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT o.olay_no, o.baslik, o.alici_kurali, o.konu_sablon, o.govde_sablon, o.konu_varsayilan, o.govde_varsayilan, o.acik, o.zorunlu,
           CAST(CASE WHEN o.konu_sablon <> o.konu_varsayilan OR o.govde_sablon <> o.govde_varsayilan THEN 1 ELSE 0 END AS BIT) AS degistirilmis,
           ISNULL(STUFF((SELECT N', ' + a.tur FROM gorev.eposta_tur_ayar a WHERE a.olay_no = o.olay_no ORDER BY a.tur FOR XML PATH(N'')), 1, 2, N''), N'') AS turler,
           (SELECT COUNT(*) FROM gorev.eposta_cc_kural c WHERE c.olay_no = o.olay_no) AS cc_sayisi,
           o.standart_alici
    FROM gorev.eposta_taslak o ORDER BY o.olay_no;
END;
GO
-- Bir olayın ek alıcılarını bütünüyle değiştirir. @liste: [{"tip":"YONETICILER"},{"tip":"KISI","sicilNo":"123"}]; @standart: asıl alıcıya da gönderilsin mi.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_alici_kaydet
    @olay_no  TINYINT,
    @liste    NVARCHAR(MAX),
    @standart BIT = 1
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no) THROW 50024, N'Olay bulunamadı.', 1;
    IF @liste IS NULL OR ISJSON(@liste) = 0 THROW 50024, N'Alıcı listesi geçersiz.', 1;
    SET @standart = ISNULL(@standart, 1);
    DECLARE @y TABLE (tip VARCHAR(20) NOT NULL, sicil_no NVARCHAR(50) NULL);
    INSERT INTO @y (tip, sicil_no)
    SELECT DISTINCT j.tip, CASE WHEN j.tip = 'KISI' THEN j.sicil_no END
    FROM OPENJSON(@liste) WITH (tip VARCHAR(20) '$.tip', sicil_no NVARCHAR(50) '$.sicilNo') j;
    IF EXISTS (SELECT 1 FROM @y WHERE tip NOT IN ('YONETICILER','TALEP_SORUMLUSU','TALEP_ACAN','KISI')) THROW 50024, N'Bilinmeyen alıcı türü.', 1;
    IF EXISTS (SELECT 1 FROM @y y WHERE y.tip = 'KISI' AND (y.sicil_no IS NULL OR NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = y.sicil_no)))
        THROW 50024, N'Alıcı kişisi bulunamadı.', 1;
    IF @standart = 0 AND EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no AND zorunlu = 1)
        THROW 50024, N'Zorunlu bildirimde standart alıcı kapatılamaz.', 1;
    IF @standart = 0 AND NOT EXISTS (SELECT 1 FROM @y)
        THROW 50024, N'Standart alıcı kapatılırsa en az bir ek alıcı seçilmelidir (aksi halde posta kimseye gitmez).', 1;
    BEGIN TRANSACTION;
    DELETE FROM gorev.eposta_alici_kural WHERE olay_no = @olay_no;
    INSERT INTO gorev.eposta_alici_kural (olay_no, tip, sicil_no, guncelleyen) SELECT @olay_no, tip, sicil_no, ORIGINAL_LOGIN() FROM @y;
    UPDATE gorev.eposta_taslak SET standart_alici = @standart, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE olay_no = @olay_no;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_ALICI', N'eposta_alici_kural', CAST(@olay_no AS NVARCHAR(10)), N'Alıcı listesi güncellendi (' + CAST((SELECT COUNT(*) FROM @y) AS NVARCHAR(10)) + N' ek alıcı kuralı, standart alıcı ' + CASE WHEN @standart = 1 THEN N'açık)' ELSE N'kapalı)' END);
    COMMIT TRANSACTION;
END;
GO
-- sp_eposta_uret: 041 gövdesi + ek alıcı ön adımı.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_uret
AS
-- islem_log: kuyruk satırları kaynak kaydın (bildirim/talep/atama) izini taşır, ayrıca günlüğe yazılmaz.
BEGIN
    SET NOCOUNT ON;
    -- Dilim 72: ek alıcılar (Kime) ve "standart alıcıya da gönder" anahtarı. Ek alıcı kuralı olan olayda her kaynak satır için ek alıcı satırları eklenir;
    -- standart alıcı kapalıysa (zorunlu olmayan olayda) asıl alıcı satırları düşer. Alıcı kendisi, işlemi yapan ve pasif/adressiz kişiler aşağıdaki süzgeçlerle elenir.
    IF EXISTS (SELECT 1 FROM gorev.eposta_alici_kural) OR EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE standart_alici = 0)
    BEGIN
        CREATE TABLE #ek (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
        INSERT INTO #ek (bildirim_id, tur, sicil_no, talep_id, mesaj)
        SELECT DISTINCT k.bildirim_id, k.tur, e.sicil_no, k.talep_id, k.mesaj
        FROM #eposta_kaynak k
        JOIN gorev.eposta_tur_ayar a ON a.tur = k.tur
        JOIN gorev.eposta_alici_kural c ON c.olay_no = a.olay_no
        LEFT JOIN gorev.talepler t ON t.id = k.talep_id
        CROSS APPLY (
            SELECT y.sicil_no FROM gorev.fn_yonetici_sicilleri() y WHERE c.tip = 'YONETICILER'
            UNION ALL SELECT t.sorumlu_sicil_no WHERE c.tip = 'TALEP_SORUMLUSU' AND t.sorumlu_sicil_no IS NOT NULL
            UNION ALL SELECT pe.sicil_no FROM gorev.personel pe WHERE c.tip = 'TALEP_ACAN' AND gorev.fn_hesap_eslesir(t.acan_hesap, pe.kullanici_adi) = 1
            UNION ALL SELECT c.sicil_no WHERE c.tip = 'KISI') e
        WHERE e.sicil_no <> k.sicil_no;
        DELETE k FROM #eposta_kaynak k JOIN gorev.eposta_tur_ayar a ON a.tur = k.tur JOIN gorev.eposta_taslak o ON o.olay_no = a.olay_no
        WHERE o.standart_alici = 0 AND o.zorunlu = 0;
        INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj)
        SELECT e.bildirim_id, e.tur, e.sicil_no, e.talep_id, e.mesaj FROM #ek e
        WHERE NOT EXISTS (SELECT 1 FROM #eposta_kaynak z WHERE ISNULL(z.bildirim_id, 0) = ISNULL(e.bildirim_id, 0) AND z.sicil_no = e.sicil_no AND z.tur = e.tur);
    END;
    INSERT INTO gorev.eposta_kuyrugu (bildirim_id, olay_no, tur, alici_sicil, alici_adres, cc, talep_id, konu, govde, durum, hata)
    SELECT k.bildirim_id, a.olay_no, k.tur, k.sicil_no AS alici_sicil, p.eposta AS alici_adres, cc.liste AS cc, k.talep_id,
           LEFT(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ISNULL(o.konu_sablon, N'HASC Görevlendirme - ' + ISNULL(a.ad, k.tur)), N'{talep_no}', v.talep_no), N'{proje}', v.proje), N'{yerleske}', v.yerleske), N'{tarih}', v.tarih), N'{saat}', v.saat), N'{sorumlu}', v.sorumlu), N'{sorumlu_tel}', v.sorumlu_tel), N'{islem_yapan}', v.islem_yapan), N'{konum}', v.konum), N'{proje_adi}', v.proje_adi), N'{faaliyet}', v.faaliyet), N'{tarih_araligi}', v.tarih_araligi), N'{saha_personeli}', v.saha_personeli), N'{vekalet_acan}', v.vekalet_acan), N'{uygulama_linki}', v.uygulama_linki), N'{izin_sahibi}', v.izin_sahibi), N'{izin_turu}', v.izin_turu), N'{izin_tarih}', v.izin_tarih), N'{izin_kapsami}', v.izin_kapsami), N'{isbasi}', v.isbasi), N'{rapor_sahibi}', v.rapor_sahibi), N'{rapor_tarih}', v.rapor_tarih), N'{rapor_dosya}', v.rapor_dosya), N'{karar}', v.karar), N'{karar_buyuk}', v.karar_buyuk), N'{ret_nedeni}', v.ret_nedeni), N'{izin_aciklama}', v.izin_aciklama), N'{rapor_aciklama}', v.rapor_aciklama), N'{mesaj}', v.mesaj), N'{alici_adi}', v.alici_adi), 200),
           LEFT(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ISNULL(o.govde_sablon, N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}'), N'{talep_no}', v.talep_no), N'{proje}', v.proje), N'{yerleske}', v.yerleske), N'{tarih}', v.tarih), N'{saat}', v.saat), N'{sorumlu}', v.sorumlu), N'{sorumlu_tel}', v.sorumlu_tel), N'{islem_yapan}', v.islem_yapan), N'{konum}', v.konum), N'{proje_adi}', v.proje_adi), N'{faaliyet}', v.faaliyet), N'{tarih_araligi}', v.tarih_araligi), N'{saha_personeli}', v.saha_personeli), N'{vekalet_acan}', v.vekalet_acan), N'{uygulama_linki}', v.uygulama_linki), N'{izin_sahibi}', v.izin_sahibi), N'{izin_turu}', v.izin_turu), N'{izin_tarih}', v.izin_tarih), N'{izin_kapsami}', v.izin_kapsami), N'{isbasi}', v.isbasi), N'{rapor_sahibi}', v.rapor_sahibi), N'{rapor_tarih}', v.rapor_tarih), N'{rapor_dosya}', v.rapor_dosya), N'{karar}', v.karar), N'{karar_buyuk}', v.karar_buyuk), N'{ret_nedeni}', v.ret_nedeni), N'{izin_aciklama}', v.izin_aciklama), N'{rapor_aciklama}', v.rapor_aciklama), N'{mesaj}', v.mesaj), N'{alici_adi}', v.alici_adi), 4000),
           CASE WHEN p.aktif = 0 OR p.eposta IS NULL THEN 'ATLANDI' ELSE 'BEKLIYOR' END AS durum,
           CASE WHEN p.aktif = 0 THEN N'Personel pasif' WHEN p.eposta IS NULL THEN N'E-posta adresi yok (Özlük''te tanımlı değil)' END AS hata
    FROM #eposta_kaynak k
    JOIN gorev.personel p ON p.sicil_no = k.sicil_no
    LEFT JOIN gorev.eposta_tur_ayar a ON a.tur = k.tur
    LEFT JOIN gorev.eposta_taslak o ON o.olay_no = a.olay_no
    LEFT JOIN gorev.talepler t ON t.id = k.talep_id
    LEFT JOIN gorev.personel sp ON sp.sicil_no = t.sorumlu_sicil_no
    LEFT JOIN gorev.proje_havuzu h4 ON h4.id = t.havuz_id
    LEFT JOIN gorev.proje_havuzu h3 ON h3.id = h4.ust_id
    LEFT JOIN gorev.proje_havuzu h2 ON h2.id = h3.ust_id
    LEFT JOIN gorev.proje_havuzu h1 ON h1.id = h2.ust_id
    OUTER APPLY (SELECT CASE WHEN k.mesaj LIKE N'IZN-[0-9]%' OR k.mesaj LIKE N'RPR-[0-9]%'
                             THEN REPLACE(LEFT(k.mesaj, CHARINDEX(N' ', k.mesaj + N' ') - 1), N':', N'') END AS kod) kk
    LEFT JOIN gorev.izin_talepleri iz ON iz.kod = kk.kod AND kk.kod LIKE N'IZN-%'
    LEFT JOIN gorev.raporlar rp ON rp.kod = kk.kod AND kk.kod LIKE N'RPR-%'
    LEFT JOIN gorev.personel izp ON izp.sicil_no = iz.sicil_no
    LEFT JOIN gorev.personel rpp ON rpp.sicil_no = rp.sicil_no
    OUTER APPLY (
        SELECT STUFF((SELECT DISTINCT N'; ' + x.adres FROM (
              SELECT pe.eposta AS adres, pe.sicil_no FROM gorev.eposta_cc_kural c JOIN gorev.fn_yonetici_sicilleri() y ON c.tip = 'YONETICILER'
                     JOIN gorev.personel pe ON pe.sicil_no = y.sicil_no WHERE c.olay_no = o.olay_no
              UNION ALL
              SELECT pe.eposta, pe.sicil_no FROM gorev.eposta_cc_kural c JOIN gorev.personel pe ON pe.sicil_no = t.sorumlu_sicil_no
                     WHERE c.olay_no = o.olay_no AND c.tip = 'TALEP_SORUMLUSU'
              UNION ALL
              SELECT pe.eposta, pe.sicil_no FROM gorev.eposta_cc_kural c JOIN gorev.personel pe ON gorev.fn_hesap_eslesir(t.acan_hesap, pe.kullanici_adi) = 1
                     WHERE c.olay_no = o.olay_no AND c.tip = 'TALEP_ACAN'
              UNION ALL
              SELECT pe.eposta, pe.sicil_no FROM gorev.eposta_cc_kural c JOIN gorev.personel pe ON pe.sicil_no = c.sicil_no
                     WHERE c.olay_no = o.olay_no AND c.tip = 'KISI') x
            WHERE x.adres IS NOT NULL AND x.adres <> ISNULL(p.eposta, N'') AND x.sicil_no <> k.sicil_no
              AND x.sicil_no <> ISNULL(gorev.fn_ben_sicil(), N'')
              AND EXISTS (SELECT 1 FROM gorev.personel z WHERE z.sicil_no = x.sicil_no AND z.aktif = 1)
            FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(2000)'), 1, 2, N'') AS liste) cc
    CROSS APPLY (SELECT
           p.adi_soyadi AS alici_adi,
           ISNULL(t.kod, N'-') AS talep_no,
           ISNULL(STUFF(ISNULL(N' › ' + h1.ad, N'') + ISNULL(N' › ' + h2.ad, N'') + ISNULL(N' › ' + h3.ad, N''), 1, 3, N''), N'-') AS proje,
           ISNULL(h4.ad, N'-') AS yerleske,
           ISNULL(CONVERT(CHAR(10), t.ilk_tarih, 104) + CASE WHEN t.son_tarih <> t.ilk_tarih THEN N' – ' + CONVERT(CHAR(10), t.son_tarih, 104) ELSE N'' END, N'-') AS tarih,
           ISNULL(LEFT(CONVERT(CHAR(8), t.saat_baslangic, 108), 5) + N' - ' + LEFT(CONVERT(CHAR(8), t.saat_bitis, 108), 5), N'-') AS saat,
           ISNULL(sp.adi_soyadi, N'-') AS sorumlu,
           ISNULL(sp.gsm_no, N'-') AS sorumlu_tel,
           ISNULL(h4.ad, N'-') AS konum,
           ISNULL(h1.ad + CASE WHEN h2.ad IS NOT NULL AND h2.ad <> N'Genel' THEN N' › ' + h2.ad ELSE N'' END, N'-') AS proje_adi,
           ISNULL(h3.ad, N'-') AS faaliyet,
           CASE WHEN t.id IS NULL THEN N'-' ELSE gorev.fn_tarih_aralik(t.ilk_tarih, t.son_tarih, (SELECT COUNT(DISTINCT g.tarih) FROM gorev.talep_gunleri g WHERE g.talep_id = t.id)) END AS tarih_araligi,
           ISNULL(NULLIF(STUFF((SELECT DISTINCT N', ' + pa.adi_soyadi FROM gorev.atamalar aa JOIN gorev.personel pa ON pa.sicil_no = aa.sicil_no WHERE aa.talep_id = t.id AND aa.durum = 'AKTIF' FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N''),
                  ISNULL(NULLIF(STUFF((SELECT DISTINCT N', ' + po.adi_soyadi FROM gorev.talep_oneri oo JOIN gorev.personel po ON po.sicil_no = oo.sicil_no WHERE oo.talep_id = t.id FOR XML PATH(N''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, N''), N'') + N' (Önerilen)', N'-')) AS saha_personeli,
           ISNULL((SELECT TOP (1) va.adi_soyadi FROM gorev.personel va WHERE va.sicil_no = gorev.fn_hesap_sicil(t.acan_hesap)), N'-') AS vekalet_acan,
           ISNULL(NULLIF((SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'UYGULAMA_KISAYOL'), N''), N'-') AS uygulama_linki,
           ISNULL(izp.adi_soyadi, N'-') AS izin_sahibi,
           ISNULL(iz.tur, N'-') AS izin_turu,
           CASE WHEN iz.id IS NULL THEN N'-' ELSE ISNULL((SELECT gorev.fn_tarih_aralik(MIN(x.tarih), MAX(x.tarih), COUNT(DISTINCT x.tarih)) FROM gorev.izin_gunleri x WHERE x.izin_id = iz.id), N'-') END AS izin_tarih,
           CASE WHEN iz.id IS NULL THEN N'-' ELSE ISNULL((SELECT CASE WHEN SUM(CASE WHEN x.zaman_dilimi = 'TAM' THEN 1 ELSE 0 END) = COUNT(*) THEN N'Tam Gün'
                  WHEN SUM(CASE WHEN x.zaman_dilimi = 'OO' THEN 1 ELSE 0 END) = COUNT(*) THEN N'Sabah (ÖÖ)'
                  WHEN SUM(CASE WHEN x.zaman_dilimi = 'OS' THEN 1 ELSE 0 END) = COUNT(*) THEN N'Öğleden Sonra (ÖS)' ELSE N'Tam gün / yarım gün karışık' END
                  FROM gorev.izin_gunleri x WHERE x.izin_id = iz.id), N'-') END AS izin_kapsami,
           CASE WHEN iz.id IS NOT NULL THEN ISNULL((SELECT gorev.fn_isbasi_tr(MAX(x.tarih)) FROM gorev.izin_gunleri x WHERE x.izin_id = iz.id), N'-')
                WHEN rp.id IS NOT NULL THEN gorev.fn_isbasi_tr(rp.son_tarih) ELSE N'-' END AS isbasi,
           ISNULL(rpp.adi_soyadi, ISNULL(izp.adi_soyadi, N'-')) AS rapor_sahibi,
           CASE WHEN rp.id IS NULL THEN N'-' ELSE gorev.fn_tarih_aralik(rp.ilk_tarih, rp.son_tarih, NULL) END AS rapor_tarih,
           ISNULL(rp.evrak_adi, N'-') AS rapor_dosya,
           CASE WHEN k.tur IN ('IZIN_ONAY', 'RAPOR_ONAY', 'REVIZE_ONAY', 'REVIZE_UYGULA') THEN N'Onaylandı'
                WHEN k.tur IN ('IZIN_RET', 'RAPOR_RED', 'REVIZE_RET') THEN N'Reddedildi'
                WHEN k.tur = 'IZIN_KISALT' THEN N'Kısaltıldı' WHEN k.tur = 'IZIN_CIKARILDI' THEN N'Çıkarıldı' ELSE N'Güncellendi' END AS karar,
           CASE WHEN k.tur IN ('IZIN_ONAY', 'RAPOR_ONAY', 'REVIZE_ONAY', 'REVIZE_UYGULA') THEN N'ONAYLANDI'
                WHEN k.tur IN ('IZIN_RET', 'RAPOR_RED', 'REVIZE_RET') THEN N'REDDEDİLDİ'
                WHEN k.tur = 'IZIN_KISALT' THEN N'KISALTILDI' WHEN k.tur = 'IZIN_CIKARILDI' THEN N'ÇIKARILDI' ELSE N'GÜNCELLENDİ' END AS karar_buyuk,
           ISNULL(t.ret_nedeni, N'-') AS ret_nedeni,
           ISNULL(iz.aciklama, N'-') AS izin_aciklama,
           ISNULL(rp.aciklama, N'-') AS rapor_aciklama,
           ISNULL(k.mesaj, N'') AS mesaj,
           ISNULL((SELECT TOP (1) b.adi_soyadi FROM gorev.personel b WHERE b.sicil_no = gorev.fn_ben_sicil()), SUSER_SNAME()) AS islem_yapan) v
    WHERE (ISNULL((SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'EPOSTA_BILDIRIM'), N'1') = N'1' OR o.zorunlu = 1)
      AND (o.zorunlu = 1 OR (ISNULL(o.acik, 1) = 1 AND ISNULL(a.acik, 1) = 1))
      AND (k.tur = 'TALEP_VEKALET' OR k.sicil_no <> ISNULL(gorev.fn_ben_sicil(), N''));   -- vekâleten talebi açan kişi (işlemi yapan) bilgi postasını alır
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'50', N'Dilim 72: e-posta alıcı kuralları');
GO
