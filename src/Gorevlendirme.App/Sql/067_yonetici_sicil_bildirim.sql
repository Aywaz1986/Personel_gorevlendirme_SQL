-- Dilim 90: Yönetici bildirimleri kaçıyordu. fn_yonetici_sicilleri yalnız istisna kaydında sicil_no dolu olanları veriyordu;
-- yönetici yetkisi yalnız Windows hesabıyla verilmiş (sicil_no boş) kişilere IZIN_TALEP / RAPOR_ONAY_BEKLIYOR bildirimi ve e-postası hiç yazılmıyordu.
-- Artık sicil_no boşsa hesap, kadrodaki kullanici_adi ile eşleştirilir (fn_ben_sicil ile aynı kural). Sunucuda SINANMADI (CI sql-test sınar).
CREATE OR ALTER FUNCTION gorev.fn_yonetici_sicilleri ()
RETURNS TABLE
AS
RETURN (SELECT DISTINCT x.sicil_no FROM (
            SELECT COALESCE(i.sicil_no, (SELECT TOP (1) p.sicil_no FROM gorev.personel p
                                          WHERE p.aktif = 1 AND gorev.fn_hesap_eslesir(p.kullanici_adi, i.hesap) = 1 ORDER BY p.id)) AS sicil_no
            FROM gorev.kullanici_yetki_istisna i
            WHERE i.aktif = 1 AND i.yonetici_mi = 1) x
        JOIN gorev.personel pk ON pk.sicil_no = x.sicil_no AND pk.aktif = 1
        WHERE x.sicil_no IS NOT NULL);
GO
INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'67', N'Dilim 90: fn_yonetici_sicilleri hesap eşleşmesi');
GO
