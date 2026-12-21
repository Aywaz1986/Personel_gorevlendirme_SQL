-- Dilim 99: 14 günlük kadro tahmini ve yük dengesi raporu (yalnız Merkez Yönetici; yalnız okuma). Yalnız gorev nesneleri; dbo'ya dokunmaz.
-- Sınanmadı (CI sql-test sınar). Ağırlık: TAM = 1,0; ÖÖ/ÖS = 0,5 (kişi-gün). Tatil = hafta sonu ya da takvimde TAM gün tatil.

-- 1) Kadro tahmini: bugünden başlayarak @gun gün; her gün için gerekli / atanmış / eksik kişi-gün ve boştaki (müsait) saha personeli.
--    durum: TAMAM (eksik yok), ACIK (eksik var, müsait personel yetiyor), RISK (eksik müsait kişi-günden fazla; doldurulamayabilir).
CREATE OR ALTER PROCEDURE gorev.sp_kadro_tahmin
    @gun INT = 14
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Kadro tahminini yalnız Merkez Yönetici görür.', 1;
    IF @gun IS NULL OR @gun < 1 OR @gun > 31 SET @gun = 14;
    DECLARE @bas DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @bit DATE = DATEADD(DAY, @gun - 1, @bas);

    CREATE TABLE #gun (tarih DATE NOT NULL PRIMARY KEY, tatil BIT NOT NULL);
    INSERT INTO #gun (tarih, tatil)
    SELECT x.t,
           CASE WHEN DATEDIFF(DAY, '19000101', x.t) % 7 >= 5
                  OR EXISTS (SELECT 1 FROM gorev.takvim_tatil k WHERE k.zaman_dilimi = 'TAM' AND x.t BETWEEN k.baslangic AND k.bitis)
                THEN 1 ELSE 0 END
    FROM (SELECT TOP (@gun) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @bas) AS t FROM sys.all_objects) x;

    -- Görev günleri: gerekli kişi sayısı ve o güne atanmış (AKTİF) kişi sayısı.
    CREATE TABLE #tg (talep_id INT NOT NULL, tarih DATE NOT NULL, agirlik DECIMAL(3,1) NOT NULL, gerekli INT NOT NULL, atanan INT NOT NULL);
    INSERT INTO #tg (talep_id, tarih, agirlik, gerekli, atanan)
    SELECT g.talep_id, g.tarih, CASE g.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END, g.kisi_sayisi,
           (SELECT COUNT(*) FROM gorev.atamalar a WHERE a.talep_id = g.talep_id AND a.tarih = g.tarih AND a.zaman_dilimi = g.zaman_dilimi AND a.durum = 'AKTIF')
    FROM gorev.talep_gunleri g
    JOIN gorev.talepler t ON t.id = g.talep_id
    WHERE g.tarih BETWEEN @bas AND @bit AND t.durum IN ('ONAY_BEKLIYOR', 'KISMEN_ATANDI', 'TAMAMEN_ATANDI');

    -- Saha personelinin meşgul olduğu kişi-günler: atama + onaylı izin + aktif rapor.
    CREATE TABLE #mesgul (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, tarih DATE NOT NULL, w DECIMAL(3,1) NOT NULL);
    INSERT INTO #mesgul (sicil_no, tarih, w)
    SELECT a.sicil_no, a.tarih, CASE a.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END
    FROM gorev.atamalar a WHERE a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit;
    INSERT INTO #mesgul (sicil_no, tarih, w)
    SELECT i.sicil_no, d.tarih, CASE d.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END
    FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri i ON i.id = d.izin_id
    WHERE d.durum = 'ONAYLI' AND d.tarih BETWEEN @bas AND @bit;
    INSERT INTO #mesgul (sicil_no, tarih, w)
    SELECT r.sicil_no, g.tarih, 1.0
    FROM gorev.raporlar r JOIN #gun g ON g.tarih BETWEEN r.ilk_tarih AND r.son_tarih
    WHERE r.durum = 'AKTIF';

    CREATE TABLE #saha (sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY);
    INSERT INTO #saha (sicil_no) SELECT k.sicil_no FROM gorev.fn_rol_kisileri(N'SAHA') k;

    CREATE TABLE #kap (tarih DATE NOT NULL PRIMARY KEY, musait DECIMAL(9,1) NOT NULL);
    INSERT INTO #kap (tarih, musait)
    SELECT g.tarih,
           CAST(ISNULL(SUM(CASE WHEN g.tatil = 1 THEN 0.0 WHEN ISNULL(m.w, 0) >= 1 THEN 0.0 ELSE 1.0 - ISNULL(m.w, 0) END), 0) AS DECIMAL(9,1))
    FROM #gun g
    CROSS JOIN #saha s
    LEFT JOIN (SELECT sicil_no, tarih, SUM(w) AS w FROM #mesgul GROUP BY sicil_no, tarih) m ON m.sicil_no = s.sicil_no AND m.tarih = g.tarih
    GROUP BY g.tarih;

    SELECT CONVERT(CHAR(10), g.tarih, 23) AS tarih, g.tatil,
           CAST(ISNULL(x.gerekli, 0) AS DECIMAL(9,1)) AS gerekli,
           CAST(ISNULL(x.atanan, 0) AS DECIMAL(9,1)) AS atanan,
           CAST(ISNULL(x.eksik, 0) AS DECIMAL(9,1)) AS eksik,
           k.musait,
           CASE WHEN ISNULL(x.eksik, 0) = 0 THEN 'TAMAM' WHEN ISNULL(x.eksik, 0) > k.musait THEN 'RISK' ELSE 'ACIK' END AS durum,
           (SELECT t.talep_id AS talepId, tl.kod, tl.gorev_metni AS gorev, p.adi_soyadi AS sorumlu, t.gerekli - t.atanan AS eksik
            FROM #tg t
            JOIN gorev.talepler tl ON tl.id = t.talep_id
            JOIN gorev.personel p ON p.sicil_no = tl.sorumlu_sicil_no
            WHERE t.tarih = g.tarih AND t.gerekli > t.atanan
            ORDER BY t.talep_id FOR JSON PATH) AS talepler_json
    FROM #gun g
    JOIN #kap k ON k.tarih = g.tarih
    OUTER APPLY (SELECT SUM(t.gerekli * t.agirlik) AS gerekli,
                        SUM((CASE WHEN t.atanan > t.gerekli THEN t.gerekli ELSE t.atanan END) * t.agirlik) AS atanan,
                        SUM((CASE WHEN t.gerekli > t.atanan THEN t.gerekli - t.atanan ELSE 0 END) * t.agirlik) AS eksik
                 FROM #tg t WHERE t.tarih = g.tarih) x
    ORDER BY g.tarih;
END;
GO

-- 2) Yük dengesi: dönemde saha personelinin adam-günü, çalışılabilir gün (iş günü − izin − rapor) ve doluluk oranı.
--    durum: BOSTA (hiç görev yok), YUKSEK (ortalamanın 1,25 katından fazla ve en az 0,15 üstünde), DUSUK (ortalamanın yarısından az), DENGELI.
CREATE OR ALTER PROCEDURE gorev.sp_yuk_dengesi
    @bas   DATE,
    @bit   DATE,
    @bolum NVARCHAR(200) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Yük dengesi raporunu yalnız Merkez Yönetici görür.', 1;
    IF @bas IS NULL OR @bit IS NULL OR @bit < @bas THROW 50024, N'Bitiş tarihi başlangıçtan önce olamaz.', 1;
    IF DATEDIFF(DAY, @bas, @bit) > 366 THROW 50024, N'Tarih aralığı en fazla 1 yıl olabilir.', 1;
    SET @bolum = NULLIF(LTRIM(RTRIM(ISNULL(@bolum, N''))), N'');

    -- Dönemin iş günleri (hafta sonu ve tam gün tatiller dışarıda).
    CREATE TABLE #is (tarih DATE NOT NULL PRIMARY KEY);
    INSERT INTO #is (tarih)
    SELECT x.t
    FROM (SELECT TOP (DATEDIFF(DAY, @bas, @bit) + 1) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @bas) AS t FROM sys.all_objects) x
    WHERE DATEDIFF(DAY, '19000101', x.t) % 7 < 5
      AND NOT EXISTS (SELECT 1 FROM gorev.takvim_tatil k WHERE k.zaman_dilimi = 'TAM' AND x.t BETWEEN k.baslangic AND k.bitis);

    SELECT y.sicil_no, y.adi_soyadi, y.bolum, y.adam_gun, y.gun, y.gorev, y.izin_gun, y.rapor_gun, y.calisilabilir, y.doluluk, y.ortalama,
           CASE WHEN y.adam_gun = 0 THEN 'BOSTA'
                WHEN y.ortalama IS NULL OR y.doluluk IS NULL THEN 'DENGELI'
                WHEN y.doluluk > y.ortalama * 1.25 AND y.doluluk - y.ortalama >= 0.15 THEN 'YUKSEK'
                WHEN y.doluluk < y.ortalama * 0.5 THEN 'DUSUK'
                ELSE 'DENGELI' END AS durum
    FROM (
        SELECT x.*, CAST(AVG(x.doluluk) OVER () AS DECIMAL(6,2)) AS ortalama
        FROM (
            SELECT p.sicil_no, p.adi_soyadi, p.bolum,
                   CAST(ISNULL(g.adam, 0) AS DECIMAL(9,1)) AS adam_gun, ISNULL(g.gun, 0) AS gun, ISNULL(g.gorev, 0) AS gorev,
                   CAST(ISNULL(iz.n, 0) AS DECIMAL(9,1)) AS izin_gun, ISNULL(rp.n, 0) AS rapor_gun,
                   CAST(CASE WHEN (SELECT COUNT(*) FROM #is) - ISNULL(iz.n, 0) - ISNULL(rp.n, 0) < 0 THEN 0
                             ELSE (SELECT COUNT(*) FROM #is) - ISNULL(iz.n, 0) - ISNULL(rp.n, 0) END AS DECIMAL(9,1)) AS calisilabilir,
                   CAST(CASE WHEN (SELECT COUNT(*) FROM #is) - ISNULL(iz.n, 0) - ISNULL(rp.n, 0) > 0
                             THEN ISNULL(g.adam, 0) / ((SELECT COUNT(*) FROM #is) - ISNULL(iz.n, 0) - ISNULL(rp.n, 0)) END AS DECIMAL(6,2)) AS doluluk
            FROM gorev.personel p
            OUTER APPLY (SELECT SUM(CASE a.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END) AS adam, COUNT(DISTINCT a.tarih) AS gun, COUNT(DISTINCT a.talep_id) AS gorev
                         FROM gorev.atamalar a WHERE a.sicil_no = p.sicil_no AND a.durum = 'AKTIF' AND a.tarih BETWEEN @bas AND @bit) g
            OUTER APPLY (SELECT SUM(CASE d.zaman_dilimi WHEN 'TAM' THEN 1.0 ELSE 0.5 END) AS n
                         FROM gorev.izin_gunleri d JOIN gorev.izin_talepleri it ON it.id = d.izin_id JOIN #is i ON i.tarih = d.tarih
                         WHERE it.sicil_no = p.sicil_no AND d.durum = 'ONAYLI') iz
            OUTER APPLY (SELECT COUNT(*) AS n FROM #is i
                         WHERE EXISTS (SELECT 1 FROM gorev.raporlar r WHERE r.sicil_no = p.sicil_no AND r.durum = 'AKTIF' AND i.tarih BETWEEN r.ilk_tarih AND r.son_tarih)) rp
            WHERE p.aktif = 1
              AND p.sicil_no IN (SELECT k.sicil_no FROM gorev.fn_rol_kisileri(N'SAHA') k)
              AND (@bolum IS NULL OR p.bolum = @bolum)
        ) x
    ) y
    ORDER BY y.doluluk DESC, y.adi_soyadi;
END;
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'74', N'Dilim 99: kadro tahmini ve yük dengesi raporu');
GO
