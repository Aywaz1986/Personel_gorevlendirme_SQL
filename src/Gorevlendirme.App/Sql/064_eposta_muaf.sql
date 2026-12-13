-- Dilim 84: e-posta bilgilendirmesi almayacak kişiler (müdür, direktör gibi Yönetici statüsünde olup mail istemeyenler).
-- Bu kişilere olay e-postası, CC ve otomatik haftalık özet üretilmez; uygulama içi bildirimleri ve yetkileri aynen sürer.
-- sp_eposta_uret = 051 gövdesi + muaf süzgeci; sp_haftalik_ozet_plan = 063 gövdesi + muaf süzgeci. Sınanmadı (CI sql-test sınar).
CREATE TABLE gorev.eposta_muaf (
    sicil_no NVARCHAR(50) NOT NULL CONSTRAINT PK_eposta_muaf PRIMARY KEY CONSTRAINT FK_eposta_muaf_p REFERENCES gorev.personel (sicil_no),
    ekleyen  NVARCHAR(256) NOT NULL CONSTRAINT DF_eposta_muaf_e DEFAULT ORIGINAL_LOGIN(),
    zaman    DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_muaf_z DEFAULT SYSDATETIME()
);
GO
CREATE OR ALTER PROCEDURE gorev.sp_eposta_muaf_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'E-posta muaf listesini yalnız Merkez Yönetici görür.', 1;
    SELECT m.sicil_no, p.adi_soyadi AS ad, p.bolum FROM gorev.eposta_muaf m JOIN gorev.personel p ON p.sicil_no = m.sicil_no ORDER BY p.adi_soyadi;
END;
GO
-- Listeyi bütünüyle değiştirir. @liste: sicil dizisi (JSON).
CREATE OR ALTER PROCEDURE gorev.sp_eposta_muaf_kaydet
    @liste NVARCHAR(MAX)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'E-posta muaf listesini yalnız Merkez Yönetici değiştirir.', 1;
    IF ISJSON(ISNULL(@liste, N'')) = 0 THROW 50024, N'Liste okunamadı.', 1;
    CREATE TABLE #l (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT PRIMARY KEY);
    INSERT INTO #l SELECT DISTINCT LTRIM(RTRIM(value)) FROM OPENJSON(@liste) WHERE NULLIF(LTRIM(RTRIM(value)), N'') IS NOT NULL;
    IF (SELECT COUNT(*) FROM #l) > 300 THROW 50024, N'En fazla 300 kişi seçilebilir.', 1;
    IF EXISTS (SELECT 1 FROM #l l WHERE NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = l.sicil)) THROW 50024, N'Listede kadroda olmayan kişi var.', 1;
    BEGIN TRANSACTION;
    DELETE FROM gorev.eposta_muaf WHERE sicil_no NOT IN (SELECT sicil FROM #l);
    INSERT INTO gorev.eposta_muaf (sicil_no) SELECT sicil FROM #l WHERE sicil NOT IN (SELECT sicil_no FROM gorev.eposta_muaf);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'EPOSTA_MUAF', N'eposta_muaf', N'-', CONCAT((SELECT COUNT(*) FROM #l), N' kişi e-posta bilgilendirmesi dışında'));
    COMMIT TRANSACTION;
END;
GO
CREATE OR ALTER PROCEDURE gorev.sp_eposta_uret
AS
-- islem_log: kuyruk satırları kaynak kaydın (bildirim/talep/atama) izini taşır, ayrıca günlüğe yazılmaz.
BEGIN
    SET NOCOUNT ON;
    -- Dilim 76: Yönetici onay kutusunda "bilgilendirme e-postası gönder" işaretini kaldırdıysa bu işlem için posta üretilmez (uygulama içi bildirim etkilenmez). Yalnız Yönetici için geçerlidir.
    IF TRY_CAST(SESSION_CONTEXT(N'eposta_sus') AS INT) = 1 AND gorev.fn_yonetici_mi() = 1 RETURN;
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
    -- Dilim 84: e-posta almayacak kişiler (müdür/direktör vb.) hiçbir alıcı satırına girmez; uygulama içi bildirim etkilenmez.
    DELETE k FROM #eposta_kaynak k WHERE EXISTS (SELECT 1 FROM gorev.eposta_muaf m WHERE m.sicil_no = k.sicil_no);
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
              AND NOT EXISTS (SELECT 1 FROM gorev.eposta_muaf mu WHERE mu.sicil_no = x.sicil_no)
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
CREATE OR ALTER PROCEDURE gorev.sp_haftalik_ozet_plan
    @bas DATE = NULL, @zorla BIT = 0, @yaz BIT = 1
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Haftalık özeti yalnız Merkez Yönetici gönderir.', 1;
    DECLARE @bugun DATE = CAST(SYSDATETIME() AS DATE);
    SET @bas = gorev.fn_hafta_basi(ISNULL(@bas, @bugun));
    DECLARE @bit DATE = DATEADD(DAY, 6, @bas);
    DECLARE @acik NVARCHAR(10), @saat NVARCHAR(10), @sorumlu NVARCHAR(10), @saha NVARCHAR(10), @ek NVARCHAR(10), @telafi NVARCHAR(10);
    SELECT @acik = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_ACIK' THEN deger END), @saat = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAAT' THEN deger END),
           @sorumlu = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SORUMLU' THEN deger END), @saha = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_SAHA' THEN deger END),
           @ek = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_EK' THEN deger END), @telafi = MAX(CASE WHEN anahtar = N'HAFTALIK_OZET_TELAFI' THEN deger END)
    FROM gorev.sistem_ayarlari WHERE anahtar LIKE N'HAFTALIK_OZET_%';
    IF @zorla = 0
    BEGIN
        DECLARE @gun INT = DATEDIFF(DAY, @bas, @bugun);   -- 0 = Pazartesi
        IF ISNULL(@acik, N'0') <> N'1' OR @bugun < @bas OR @bugun > @bit OR @gun > CASE WHEN ISNULL(@telafi, N'1') = N'1' THEN 2 ELSE 0 END
           OR (@gun = 0 AND CAST(SYSDATETIME() AS TIME) < ISNULL(TRY_CONVERT(TIME, @saat), CAST('08:00' AS TIME)))
        BEGIN
            SELECT CAST(NULL AS DATE) AS hafta_bas, CAST(NULL AS NVARCHAR(50)) AS sicil_no, CAST(NULL AS NVARCHAR(200)) AS ad, CAST(NULL AS NVARCHAR(320)) AS eposta, CAST(NULL AS VARCHAR(10)) AS tur WHERE 1 = 0;
            RETURN;
        END;
    END;
    CREATE TABLE #a (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL, oncelik INT NOT NULL);
    IF ISNULL(@ek, N'1') = N'1' INSERT INTO #a SELECT sicil_no, 'EK', 1 FROM gorev.haftalik_ozet_ek_alici;
    IF ISNULL(@sorumlu, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT t.sorumlu_sicil_no, 'SORUMLU', 2 FROM gorev.talepler t
        WHERE t.durum IN ('ONAY_BEKLIYOR','KISMEN_ATANDI','TAMAMEN_ATANDI') AND EXISTS (SELECT 1 FROM gorev.talep_gunleri g WHERE g.talep_id = t.id AND g.tarih BETWEEN @bas AND @bit);
    IF ISNULL(@saha, N'1') = N'1'
        INSERT INTO #a SELECT DISTINCT a.sicil_no, 'SAHA', 3 FROM gorev.atamalar a WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit;
    CREATE TABLE #s (sicil NVARCHAR(50) COLLATE DATABASE_DEFAULT PRIMARY KEY, tur VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL);
    INSERT INTO #s SELECT sicil, tur FROM (SELECT sicil, tur, ROW_NUMBER() OVER (PARTITION BY sicil ORDER BY oncelik) AS sira FROM #a) z WHERE sira = 1;
    -- Dilim 84: e-posta almayacak kişiler
    DELETE s FROM #s s WHERE EXISTS (SELECT 1 FROM gorev.eposta_muaf m WHERE m.sicil_no = s.sicil);
    -- Zaten kaydı olanlar
    DELETE s FROM #s s JOIN gorev.haftalik_ozet_gonderim g ON g.hafta_bas = @bas AND g.sicil_no = s.sicil AND (g.durum IN ('GONDERILDI','ATLANDI') OR @zorla = 0);
    IF @yaz = 1
        INSERT INTO gorev.haftalik_ozet_gonderim (hafta_bas, sicil_no, tur, durum, hata)
        SELECT @bas, s.sicil, s.tur, 'ATLANDI', CASE WHEN p.aktif = 0 THEN N'Personel pasif' WHEN p.sicil_no IS NULL THEN N'Kadroda yok' ELSE N'E-posta adresi yok (Özlük''te tanımlı değil)' END
        FROM #s s LEFT JOIN gorev.personel p ON p.sicil_no = s.sicil
        WHERE (p.sicil_no IS NULL OR p.aktif = 0 OR NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NULL)
          AND NOT EXISTS (SELECT 1 FROM gorev.haftalik_ozet_gonderim g WHERE g.hafta_bas = @bas AND g.sicil_no = s.sicil);
    DECLARE @atl INT = @@ROWCOUNT;
    IF @yaz = 1 AND @atl > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'HAFTALIK_OZET_ATLANDI', N'haftalik_ozet_gonderim', CONVERT(NVARCHAR(10), @bas, 23), CONCAT(@atl, N' alıcı atlandı (adres yok/pasif)'));
    SELECT @bas AS hafta_bas, s.sicil AS sicil_no, p.adi_soyadi AS ad, p.eposta, s.tur
    FROM #s s JOIN gorev.personel p ON p.sicil_no = s.sicil
    WHERE p.aktif = 1 AND NULLIF(LTRIM(RTRIM(ISNULL(p.eposta, N''))), N'') IS NOT NULL
    ORDER BY CASE s.tur WHEN 'EK' THEN 1 WHEN 'SORUMLU' THEN 2 ELSE 3 END, p.adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'64', N'Dilim 84: e-posta almayacak kişiler');
GO
