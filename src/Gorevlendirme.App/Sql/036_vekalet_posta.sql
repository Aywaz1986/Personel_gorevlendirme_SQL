-- 036_vekalet_posta: vekâleten görev talebi onaya gönderilince hem Proje Sorumlusuna (talep sahibi) hem vekâleten açan kişiye e-posta (olay 16).
-- Vekâlet: talebi açan hesabın sicili (fn_hesap_sicil) talep sahibinden (sorumlu_sicil_no) farklıdır; eski araçtan aktarılan talepler (ESKI_ARAC) vekâlet sayılmaz.
-- İşlemi yapan kişi normalde kendine posta almaz; bu olayda vekâleten açan (işlemi yapan) de alır. SINANMADI (gerçek sunucu).
INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
 (16, N'Vekâleten talep gönderildi', N'Proje sorumlusu ve vekâleten talebi açan personel',
  N'[Görevlendirme] [{talep_no}] Vekâleten Görev Talebi Oluşturuldu — {proje}',
  N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}' + NCHAR(10) + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})',
  N'[Görevlendirme] [{talep_no}] Vekâleten Görev Talebi Oluşturuldu — {proje}',
  N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}' + NCHAR(10) + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})',
  1, 0);
INSERT INTO gorev.eposta_tur_ayar (tur, ad, acik, olay_no) VALUES ('TALEP_VEKALET', N'Vekâleten talep gönderildi', 1, 16);
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_uret
AS
-- islem_log: kuyruk satırları kaynak kaydın (bildirim/talep/atama) izini taşır, ayrıca günlüğe yazılmaz.
BEGIN
    SET NOCOUNT ON;
    INSERT INTO gorev.eposta_kuyrugu (bildirim_id, olay_no, tur, alici_sicil, alici_adres, cc, talep_id, konu, govde, durum, hata)
    SELECT k.bildirim_id, a.olay_no, k.tur, k.sicil_no AS alici_sicil, p.eposta AS alici_adres, cc.liste AS cc, k.talep_id,
           LEFT(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ISNULL(o.konu_sablon, N'[Görevlendirme] [{talep_no}] ' + ISNULL(a.ad, k.tur)), N'{alici_adi}', v.alici_adi), N'{talep_no}', v.talep_no), N'{proje}', v.proje), N'{yerleske}', v.yerleske), N'{tarih}', v.tarih), N'{saat}', v.saat), N'{sorumlu}', v.sorumlu), N'{sorumlu_tel}', v.sorumlu_tel), N'{mesaj}', v.mesaj), N'{islem_yapan}', v.islem_yapan), 200) AS konu,
           LEFT(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ISNULL(o.govde_sablon, N'Sayın {alici_adi},' + NCHAR(10) + NCHAR(10) + N'{mesaj}'), N'{alici_adi}', v.alici_adi), N'{talep_no}', v.talep_no), N'{proje}', v.proje), N'{yerleske}', v.yerleske), N'{tarih}', v.tarih), N'{saat}', v.saat), N'{sorumlu}', v.sorumlu), N'{sorumlu_tel}', v.sorumlu_tel), N'{mesaj}', v.mesaj), N'{islem_yapan}', v.islem_yapan), 4000) AS govde,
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
           ISNULL(k.mesaj, N'') AS mesaj,
           ISNULL((SELECT TOP (1) b.adi_soyadi FROM gorev.personel b WHERE b.sicil_no = gorev.fn_ben_sicil()), SUSER_SNAME()) AS islem_yapan) v
    WHERE (ISNULL((SELECT deger FROM gorev.sistem_ayarlari WHERE anahtar = N'EPOSTA_BILDIRIM'), N'1') = N'1' OR o.zorunlu = 1)
      AND (o.zorunlu = 1 OR (ISNULL(o.acik, 1) = 1 AND ISNULL(a.acik, 1) = 1))
      AND (k.tur = 'TALEP_VEKALET' OR k.sicil_no <> ISNULL(gorev.fn_ben_sicil(), N''));   -- vekâleten talebi açan kişi (işlemi yapan) bilgi postasını alır
END;
GO

CREATE OR ALTER TRIGGER gorev.tr_talep_eposta ON gorev.talepler AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #eposta_kaynak (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
    DECLARE @g TABLE (id INT PRIMARY KEY, kod NVARCHAR(50), sorumlu NVARCHAR(50), acan NVARCHAR(256), kaynak NVARCHAR(20));
    INSERT INTO @g (id, kod, sorumlu, acan, kaynak)
    SELECT i.id, i.kod, i.sorumlu_sicil_no, i.acan_hesap, i.kaynak FROM inserted i
    WHERE i.durum = 'ONAY_BEKLIYOR' AND NOT EXISTS (SELECT 1 FROM deleted d WHERE d.id = i.id AND d.durum = 'ONAY_BEKLIYOR');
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

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'36', N'Vekâleten talep postası: olay 16, tr_talep_eposta, sp_eposta_uret');
GO
