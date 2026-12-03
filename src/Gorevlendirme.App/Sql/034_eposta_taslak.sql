-- 034_eposta_taslak: 15 olay için yönetilebilir e-posta taslakları (konu/gövde + yer tutucular), olay bazında CC kuralları (rol ve kişi),
-- zorunlu olay kilidi, talep gönderme ve kişiye atama kaynaklı postalar (tetikle; uygulama içi bildirim üretmez). SINANMADI (gerçek sunucu).

ALTER TABLE gorev.eposta_kuyrugu ALTER COLUMN bildirim_id INT NULL;
ALTER TABLE gorev.eposta_kuyrugu ALTER COLUMN govde NVARCHAR(4000) NOT NULL;
ALTER TABLE gorev.eposta_kuyrugu ADD tur VARCHAR(20) NULL, olay_no TINYINT NULL, cc NVARCHAR(2000) NULL;
ALTER TABLE gorev.eposta_tur_ayar ADD olay_no TINYINT NULL;
GO

CREATE TABLE gorev.eposta_taslak (
    olay_no          TINYINT       NOT NULL CONSTRAINT PK_eposta_taslak PRIMARY KEY,
    baslik           NVARCHAR(100) NOT NULL,
    alici_kurali     NVARCHAR(200) NOT NULL,
    konu_sablon      NVARCHAR(300) NOT NULL,
    govde_sablon     NVARCHAR(3500) NOT NULL,
    konu_varsayilan  NVARCHAR(300) NOT NULL,
    govde_varsayilan NVARCHAR(3500) NOT NULL,
    acik             BIT NOT NULL CONSTRAINT DF_eposta_taslak_acik DEFAULT 1,
    zorunlu          BIT NOT NULL CONSTRAINT DF_eposta_taslak_zorunlu DEFAULT 0,
    guncelleyen      NVARCHAR(256) NULL,
    guncelleme       DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_taslak_guncelleme DEFAULT SYSDATETIME(),
    CONSTRAINT CK_eposta_taslak_olay CHECK (olay_no BETWEEN 1 AND 99),
    CONSTRAINT CK_eposta_taslak_zorunlu_acik CHECK (zorunlu = 0 OR acik = 1)
);
GO

CREATE TABLE gorev.eposta_cc_kural (
    id          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_eposta_cc_kural PRIMARY KEY,
    olay_no     TINYINT NOT NULL CONSTRAINT FK_eposta_cc_olay REFERENCES gorev.eposta_taslak (olay_no),
    tip         VARCHAR(20) NOT NULL,
    sicil_no    NVARCHAR(50) NULL CONSTRAINT FK_eposta_cc_personel REFERENCES gorev.personel (sicil_no),
    guncelleyen NVARCHAR(256) NULL,
    guncelleme  DATETIME2(0) NOT NULL CONSTRAINT DF_eposta_cc_guncelleme DEFAULT SYSDATETIME(),
    CONSTRAINT CK_eposta_cc_tip CHECK (tip IN ('YONETICILER','TALEP_SORUMLUSU','TALEP_ACAN','KISI')),
    CONSTRAINT CK_eposta_cc_kisi CHECK ((tip = 'KISI' AND sicil_no IS NOT NULL) OR (tip <> 'KISI' AND sicil_no IS NULL))
);
GO
CREATE UNIQUE INDEX UX_eposta_cc_kural ON gorev.eposta_cc_kural (olay_no, tip, sicil_no);
GO

INSERT INTO gorev.eposta_taslak (olay_no, baslik, alici_kurali, konu_sablon, govde_sablon, konu_varsayilan, govde_varsayilan, acik, zorunlu) VALUES
(1, N'Talep gönderildi, onay bekliyor', N'Yöneticiler', N'[Görevlendirme] [{talep_no}] Onay Bekleyen Görev Talebi — {proje}', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Sisteme onayınızı bekleyen yeni bir personel görevlendirme talebi iletilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Atama işlemi için uygulamadaki "Bekleyen Talepler" sekmesini açabilirsiniz.', N'[Görevlendirme] [{talep_no}] Onay Bekleyen Görev Talebi — {proje}', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Sisteme onayınızı bekleyen yeni bir personel görevlendirme talebi iletilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Atama işlemi için uygulamadaki "Bekleyen Talepler" sekmesini açabilirsiniz.', 1, 0),
(2, N'Atama onaylandı', N'Atanan personel ve talep sorumlusu', N'[Görevlendirme] [{talep_no}] Görev Atamanız Onaylandı — {yerleske}', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıda bilgileri yer alan görevlendirme talebine atama yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Ayrıntıları uygulamadaki "Görevlerim" veya "Haftalık Özet" ekranından görebilirsiniz.', N'[Görevlendirme] [{talep_no}] Görev Atamanız Onaylandı — {yerleske}', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıda bilgileri yer alan görevlendirme talebine atama yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Ayrıntıları uygulamadaki "Görevlerim" veya "Haftalık Özet" ekranından görebilirsiniz.', 1, 0),
(3, N'Talep reddedildi', N'Talep sahibi ve vekâlet varsa açan', N'[Görevlendirme] [{talep_no}] Görev Talebi Reddedildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Oluşturduğunuz görevlendirme talebi incelenmiş ve reddedilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Gerekli düzenlemeleri yaparak talebi yeniden gönderebilirsiniz.', N'[Görevlendirme] [{talep_no}] Görev Talebi Reddedildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Oluşturduğunuz görevlendirme talebi incelenmiş ve reddedilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Gerekli düzenlemeleri yaparak talebi yeniden gönderebilirsiniz.', 1, 0),
(4, N'İkame', N'Giren ve çıkan personel, sorumlu', N'[Görevlendirme] [{talep_no}] Personel İkame Bildirimi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Devam eden görevlendirmede personel ikame (değişiklik) işlemi yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] [{talep_no}] Personel İkame Bildirimi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Devam eden görevlendirmede personel ikame (değişiklik) işlemi yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(5, N'Çakışmada görevden çıkarma', N'Çıkarılan personel ve çakışan görevin sorumlusu', N'[ZORUNLU BİLDİRİM] [{talep_no}] Görevden Çıkarma', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Çakışma karar kuralı gereğince aşağıdaki aktif atama kaydı kaldırılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Proje Sorumlusunun yeni personel ihtiyacı varsa ikame talep etmesi rica olunur.', N'[ZORUNLU BİLDİRİM] [{talep_no}] Görevden Çıkarma', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Çakışma karar kuralı gereğince aşağıdaki aktif atama kaydı kaldırılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Proje Sorumlusunun yeni personel ihtiyacı varsa ikame talep etmesi rica olunur.', 1, 1),
(6, N'Görev uzatıldı', N'Atanan personel', N'[Görevlendirme] [{talep_no}] Görev Süresi Uzatıldı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Atanmış olduğunuz görevin süresi uzatılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] [{talep_no}] Görev Süresi Uzatıldı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Atanmış olduğunuz görevin süresi uzatılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(7, N'Talep/görev iptali', N'Atanmış personeller ve sorumlu', N'[Görevlendirme] [{talep_no}] Görevlendirme İptal Edildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıda bilgileri yer alan görevlendirme iptal edilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'İlgili tarihlerdeki takvim kayıtlarınız müsait duruma güncellenmiştir.', N'[Görevlendirme] [{talep_no}] Görevlendirme İptal Edildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıda bilgileri yer alan görevlendirme iptal edilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'İlgili tarihlerdeki takvim kayıtlarınız müsait duruma güncellenmiştir.', 1, 0),
(8, N'Erken bitiş', N'Atanmış personeller ve sorumlu', N'[Görevlendirme] [{talep_no}] Görev Erken Bitirildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Devam eden görevlendirme planlanandan önce tamamlandığı için erken bitiş uygulanmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] [{talep_no}] Görev Erken Bitirildi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Devam eden görevlendirme planlanandan önce tamamlandığı için erken bitiş uygulanmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(9, N'Sorumlu devri', N'Eski ve yeni sorumlu', N'[Görevlendirme] [{talep_no}] Proje Sorumluluğu Devir Bildirimi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıdaki görevlendirmenin sorumluluğu devredilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] [{talep_no}] Proje Sorumluluğu Devir Bildirimi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Aşağıdaki görevlendirmenin sorumluluğu devredilmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(10, N'Revize istendi', N'Yöneticiler', N'[Görevlendirme] [{talep_no}] Onay Bekleyen Revize Talebi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Atanmış bir görevlendirme üzerinde değişiklik (revize) talebi oluşturulmuştur.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'İncelemek için uygulamadaki revize ekranını kullanabilirsiniz.', N'[Görevlendirme] [{talep_no}] Onay Bekleyen Revize Talebi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Atanmış bir görevlendirme üzerinde değişiklik (revize) talebi oluşturulmuştur.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'İncelemek için uygulamadaki revize ekranını kullanabilirsiniz.', 1, 0),
(11, N'Revize onay, uygulama, ret', N'Sorumlu ve etkilenen personel', N'[Görevlendirme] [{talep_no}] Revize Talebi Sonuçlandı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'İletilen revize talebi sonuçlandırılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Güncel görev bilgilerini uygulamadan kontrol edebilirsiniz.', N'[Görevlendirme] [{talep_no}] Revize Talebi Sonuçlandı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'İletilen revize talebi sonuçlandırılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Güncel görev bilgilerini uygulamadan kontrol edebilirsiniz.', 1, 0),
(12, N'İzin talebi/kaydı', N'Yönetici ve ilgili sorumlu', N'[Görevlendirme] Yeni İzin Talebi / Kaydı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Bir izin talebi / kaydı oluşturulmuştur.' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Onay işlemi için uygulamadaki "İzin Onayları" sekmesini kullanabilirsiniz.', N'[Görevlendirme] Yeni İzin Talebi / Kaydı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Bir izin talebi / kaydı oluşturulmuştur.' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}' + NCHAR(10) + N'' + NCHAR(10) + N'Onay işlemi için uygulamadaki "İzin Onayları" sekmesini kullanabilirsiniz.', 1, 0),
(13, N'İzin onay, ret, kısaltma, çıkarma', N'Personel ve sorumlu', N'[Görevlendirme] İzin Kaydınız Güncellendi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'İzin talebiniz / kaydınız üzerinde bir işlem yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] İzin Kaydınız Güncellendi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'İzin talebiniz / kaydınız üzerinde bir işlem yapılmıştır.' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(14, N'Rapor/izin çakışması', N'Yönetici ve ilgili sorumlu', N'[ACİL İKAME UYARISI] [{talep_no}] Rapor Kaydı Aktif Görevle Çakıştı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Sisteme girilen bir rapor kaydı aktif bir görevlendirmeyle çakışmaktadır. İlgili günler için ikame personel planlaması gerekebilir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[ACİL İKAME UYARISI] [{talep_no}] Rapor Kaydı Aktif Görevle Çakıştı', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Sisteme girilen bir rapor kaydı aktif bir görevlendirmeyle çakışmaktadır. İlgili günler için ikame personel planlaması gerekebilir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0),
(15, N'Proje değişti', N'Sorumlu', N'[Görevlendirme] [{talep_no}] Görev Proje Bağlamı Güncellendi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Görevlendirmenin proje bağlamı güncellenmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', N'[Görevlendirme] [{talep_no}] Görev Proje Bağlamı Güncellendi', N'Sayın {alici_adi},' + NCHAR(10) + N'' + NCHAR(10) + N'Görevlendirmenin proje bağlamı güncellenmiştir.' + NCHAR(10) + N'' + NCHAR(10) + N'• Talep No: {talep_no}' + NCHAR(10) + N'• Proje: {proje}' + NCHAR(10) + N'• Konum: {yerleske}' + NCHAR(10) + N'• Tarih / Saat: {tarih} ({saat})' + NCHAR(10) + N'• Proje Sorumlusu: {sorumlu} (Tel: {sorumlu_tel})' + NCHAR(10) + N'' + NCHAR(10) + N'{mesaj}', 1, 0);
GO

UPDATE gorev.eposta_tur_ayar SET olay_no = 1 WHERE tur IN (N'TALEP_GONDER');
UPDATE gorev.eposta_tur_ayar SET olay_no = 2 WHERE tur IN (N'ATAMA_KISI', N'ATANDI');
UPDATE gorev.eposta_tur_ayar SET olay_no = 3 WHERE tur IN (N'REDDEDILDI', N'TALEP_RED');
UPDATE gorev.eposta_tur_ayar SET olay_no = 4 WHERE tur IN (N'IKAME', N'IKAME_ATANDI', N'IKAME_CIKTI', N'ATAMA_IKAME');
UPDATE gorev.eposta_tur_ayar SET olay_no = 5 WHERE tur IN (N'GOREV_CIKARILDI', N'CIKARILDI', N'ATAMA_CIKAR_YONETICI');
UPDATE gorev.eposta_tur_ayar SET olay_no = 6 WHERE tur IN (N'GOREV_UZATILDI');
UPDATE gorev.eposta_tur_ayar SET olay_no = 7 WHERE tur IN (N'TALEP_IPTAL', N'GOREV_IPTAL');
UPDATE gorev.eposta_tur_ayar SET olay_no = 8 WHERE tur IN (N'ERKEN_BITIS', N'TALEP_ERKEN_BITIS');
UPDATE gorev.eposta_tur_ayar SET olay_no = 9 WHERE tur IN (N'SORUMLU_DEVIR');
UPDATE gorev.eposta_tur_ayar SET olay_no = 10 WHERE tur IN (N'REVIZE_ISTE', N'REVIZE_TALEP');
UPDATE gorev.eposta_tur_ayar SET olay_no = 11 WHERE tur IN (N'REVIZE_ONAY', N'REVIZE_UYGULA', N'REVIZE_RET');
UPDATE gorev.eposta_tur_ayar SET olay_no = 12 WHERE tur IN (N'IZIN_TALEP', N'IZIN_KAYDET');
UPDATE gorev.eposta_tur_ayar SET olay_no = 13 WHERE tur IN (N'IZIN_ONAY', N'IZIN_RET', N'IZIN_KISALT', N'IZIN_CIKARILDI');
UPDATE gorev.eposta_tur_ayar SET olay_no = 14 WHERE tur IN (N'RAPOR_CAKISMA');
UPDATE gorev.eposta_tur_ayar SET olay_no = 15 WHERE tur IN (N'PROJE_DEGISTI');

INSERT INTO gorev.eposta_tur_ayar (tur, ad, acik, olay_no) VALUES
 ('TALEP_GONDER', N'Talep gönderildi, onay bekliyor', 1, 1), ('ATAMA_KISI', N'Göreve atandınız', 1, 2);
-- Prototip: #1 vekâleten açıldıysa sorumluya bilgi, #5 Merkez Yöneticiye bilgi, #6 Proje Sorumlusuna bilgi.
INSERT INTO gorev.eposta_cc_kural (olay_no, tip) VALUES (1, 'TALEP_SORUMLUSU'), (5, 'YONETICILER'), (6, 'TALEP_SORUMLUSU');
GO


-- Kaynak satırlardan (bildirim / talep gönderme / atama) e-posta satırlarını üretir: taslak + yer tutucular + CC.
-- Zorunlu olay genel anahtardan ve olay kapalılığından bağımsız gider. Kişinin kendi işlemi için kendine posta üretilmez.
-- Çağıran tetik #eposta_kaynak geçici tablosunu doldurur (bildirim_id, tur, sicil_no, talep_id, mesaj). islem_log: kuyruk satırları kaynak kaydın (bildirim/talep/atama) izini taşır, ayrıca günlüğe yazılmaz.
CREATE PROCEDURE gorev.sp_eposta_uret
AS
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
      AND k.sicil_no <> ISNULL(gorev.fn_ben_sicil(), N'');
END;
GO

-- Bildirim tetiği (Dilim 48'dekinin yerine): taslak ve CC kuralları sp_eposta_uret üzerinden uygulanır.
CREATE OR ALTER TRIGGER gorev.tr_bildirim_eposta ON gorev.bildirimler AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #eposta_kaynak (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj) SELECT id, tur, sicil_no, talep_id, mesaj FROM inserted;
    EXEC gorev.sp_eposta_uret;
END;
GO

-- Talep onaya gönderildi (durum ONAY_BEKLIYOR'a geçti): Yöneticilere (olay 1). Uygulama içi bildirim üretmez.
CREATE TRIGGER gorev.tr_talep_eposta ON gorev.talepler AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #eposta_kaynak (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj)
    SELECT NULL, 'TALEP_GONDER', y.sicil_no, i.id, i.kod + N' onayınızı bekliyor.'
    FROM inserted i CROSS JOIN gorev.fn_yonetici_sicilleri() y
    WHERE i.durum = 'ONAY_BEKLIYOR' AND NOT EXISTS (SELECT 1 FROM deleted d WHERE d.id = i.id AND d.durum = 'ONAY_BEKLIYOR');
    IF NOT EXISTS (SELECT 1 FROM #eposta_kaynak) RETURN;
    EXEC gorev.sp_eposta_uret;
END;
GO

-- Kişiye atama yapıldı (olay 2): yalnız uygulama içinden yapılan (kaynak NULL) aktif atamalar; talep/kişi başına tek posta. Uygulama içi bildirim üretmez.
CREATE TRIGGER gorev.tr_atama_eposta ON gorev.atamalar AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #eposta_kaynak (bildirim_id INT NULL, tur VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL, sicil_no NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL, talep_id INT NULL, mesaj NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL);
    INSERT INTO #eposta_kaynak (bildirim_id, tur, sicil_no, talep_id, mesaj)
    SELECT NULL, 'ATAMA_KISI', i.sicil_no, i.talep_id,
           LEFT(t.kod + N' görevine atandınız (' + CONVERT(CHAR(10), MIN(i.tarih), 104) + CASE WHEN MIN(i.tarih) <> MAX(i.tarih) THEN N' – ' + CONVERT(CHAR(10), MAX(i.tarih), 104) ELSE N'' END + N').', 500)
    FROM inserted i JOIN gorev.talepler t ON t.id = i.talep_id
    WHERE i.kaynak IS NULL AND i.durum = 'AKTIF'
    GROUP BY i.sicil_no, i.talep_id, t.kod;
    IF NOT EXISTS (SELECT 1 FROM #eposta_kaynak) RETURN;
    EXEC gorev.sp_eposta_uret;
END;
GO

-- Postaları alırken CC de döner.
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
    IF @@ROWCOUNT > 0
        INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'EPOSTA_TAKILAN', N'eposta_kuyrugu', N'-', N'Takılı kalan postalar yeniden sıraya alındı');
    ;WITH k AS (
        SELECT TOP (@adet) * FROM gorev.eposta_kuyrugu WITH (UPDLOCK, READPAST)
        WHERE gonderen = @ben AND durum = 'BEKLIYOR' AND deneme < 5 ORDER BY id)
    UPDATE k SET durum = 'GONDERILIYOR', deneme = deneme + 1, guncelleme = SYSDATETIME()
    OUTPUT inserted.id, inserted.alici_sicil, inserted.alici_adres, inserted.konu, inserted.govde, inserted.talep_id, inserted.deneme, inserted.cc;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_liste
    @durum VARCHAR(12) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT TOP (200) k.id, k.durum, k.deneme, k.hata, p.adi_soyadi AS alici, k.alici_adres, k.cc, k.olay_no, k.konu,
           CONVERT(CHAR(16), k.olusturma, 120) AS olusturma, CONVERT(CHAR(16), k.gonderim, 120) AS gonderim, k.gonderen
    FROM gorev.eposta_kuyrugu k JOIN gorev.personel p ON p.sicil_no = k.alici_sicil
    WHERE @durum IS NULL OR k.durum = @durum
    ORDER BY k.id DESC;
END;
GO

-- Tür listesi olay numarasıyla; zorunlu olayın türleri kapatılamaz.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_tur_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT a.tur, a.ad, a.acik, a.olay_no FROM gorev.eposta_tur_ayar a
    UNION ALL
    SELECT DISTINCT b.tur, b.tur, CAST(1 AS BIT), CAST(NULL AS TINYINT) FROM gorev.bildirimler b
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
    IF @acik = 0 AND EXISTS (SELECT 1 FROM gorev.eposta_tur_ayar a JOIN gorev.eposta_taslak o ON o.olay_no = a.olay_no WHERE a.tur = @tur AND o.zorunlu = 1)
        THROW 50024, N'Zorunlu bildirim kapatılamaz.', 1;
    IF EXISTS (SELECT 1 FROM gorev.eposta_tur_ayar WHERE tur = @tur)
        UPDATE gorev.eposta_tur_ayar SET acik = @acik, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE tur = @tur;
    ELSE IF EXISTS (SELECT 1 FROM gorev.bildirimler WHERE tur = @tur)
        INSERT gorev.eposta_tur_ayar (tur, ad, acik, guncelleyen) VALUES (@tur, @tur, @acik, ORIGINAL_LOGIN());
    ELSE THROW 50024, N'Bilinmeyen bildirim türü.', 1;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_AYAR', N'eposta_tur_ayar', @tur, CASE WHEN @acik = 1 THEN N'e-posta açıldı' ELSE N'e-posta kapatıldı' END);
END;
GO

-- 15 olay: taslak, durum, bağlı türler, CC özeti.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_olay_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT o.olay_no, o.baslik, o.alici_kurali, o.konu_sablon, o.govde_sablon, o.konu_varsayilan, o.govde_varsayilan, o.acik, o.zorunlu,
           CAST(CASE WHEN o.konu_sablon <> o.konu_varsayilan OR o.govde_sablon <> o.govde_varsayilan THEN 1 ELSE 0 END AS BIT) AS degistirilmis,
           ISNULL(STUFF((SELECT N', ' + a.tur FROM gorev.eposta_tur_ayar a WHERE a.olay_no = o.olay_no ORDER BY a.tur FOR XML PATH(N'')), 1, 2, N''), N'') AS turler,
           (SELECT COUNT(*) FROM gorev.eposta_cc_kural c WHERE c.olay_no = o.olay_no) AS cc_sayisi
    FROM gorev.eposta_taslak o ORDER BY o.olay_no;
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_olay_kaydet
    @olay_no TINYINT,
    @konu    NVARCHAR(300),
    @govde   NVARCHAR(3500)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SET @konu = LTRIM(RTRIM(ISNULL(@konu, N''))); SET @govde = LTRIM(RTRIM(ISNULL(@govde, N'')));
    IF LEN(@konu) = 0 OR LEN(@govde) = 0 THROW 50024, N'Konu ve gövde boş olamaz.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no) THROW 50024, N'Olay bulunamadı.', 1;
    UPDATE gorev.eposta_taslak SET konu_sablon = @konu, govde_sablon = @govde, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE olay_no = @olay_no;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'EPOSTA_TASLAK', N'eposta_taslak', CAST(@olay_no AS NVARCHAR(10)), N'taslak düzenlendi');
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_olay_sifirla
    @olay_no TINYINT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    UPDATE gorev.eposta_taslak SET konu_sablon = konu_varsayilan, govde_sablon = govde_varsayilan, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME() WHERE olay_no = @olay_no;
    IF @@ROWCOUNT = 0 THROW 50024, N'Olay bulunamadı.', 1;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'EPOSTA_TASLAK', N'eposta_taslak', CAST(@olay_no AS NVARCHAR(10)), N'taslak varsayılana döndürüldü');
END;
GO

-- @olay_no NULL: tüm zorunlu olmayan olaylar. Zorunlu olay kapatılamaz.
CREATE OR ALTER PROCEDURE gorev.sp_eposta_olay_ac
    @olay_no TINYINT = NULL,
    @acik    BIT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF @acik IS NULL THROW 50024, N'Durum eksik.', 1;
    IF @olay_no IS NOT NULL AND NOT EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no) THROW 50024, N'Olay bulunamadı.', 1;
    IF @acik = 0 AND @olay_no IS NOT NULL AND EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no AND zorunlu = 1)
        THROW 50024, N'Zorunlu bildirim kapatılamaz.', 1;
    UPDATE gorev.eposta_taslak SET acik = @acik, guncelleyen = ORIGINAL_LOGIN(), guncelleme = SYSDATETIME()
    WHERE (@olay_no IS NULL OR olay_no = @olay_no) AND (@acik = 1 OR zorunlu = 0);
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_AYAR', N'eposta_taslak', ISNULL(CAST(@olay_no AS NVARCHAR(10)), N'*'), CASE WHEN @acik = 1 THEN N'olay açıldı' ELSE N'olay kapatıldı' END);
END;
GO

CREATE OR ALTER PROCEDURE gorev.sp_eposta_cc_listele
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    SELECT c.olay_no, c.tip, c.sicil_no, p.adi_soyadi, p.eposta
    FROM gorev.eposta_cc_kural c LEFT JOIN gorev.personel p ON p.sicil_no = c.sicil_no
    ORDER BY c.olay_no, c.tip, p.adi_soyadi;
END;
GO

-- Bir olayın CC listesini bütünüyle değiştirir. @liste: [{"tip":"YONETICILER"},{"tip":"KISI","sicilNo":"123"}]
CREATE OR ALTER PROCEDURE gorev.sp_eposta_cc_kaydet
    @olay_no TINYINT,
    @liste   NVARCHAR(MAX)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    IF gorev.fn_yonetici_mi() = 0 THROW 50023, N'Bu işlem için Merkez Yönetici yetkisi gerekir.', 1;
    IF NOT EXISTS (SELECT 1 FROM gorev.eposta_taslak WHERE olay_no = @olay_no) THROW 50024, N'Olay bulunamadı.', 1;
    IF @liste IS NULL OR ISJSON(@liste) = 0 THROW 50024, N'CC listesi geçersiz.', 1;
    DECLARE @y TABLE (tip VARCHAR(20) NOT NULL, sicil_no NVARCHAR(50) NULL);
    INSERT INTO @y (tip, sicil_no)
    SELECT DISTINCT j.tip, CASE WHEN j.tip = 'KISI' THEN j.sicil_no END
    FROM OPENJSON(@liste) WITH (tip VARCHAR(20) '$.tip', sicil_no NVARCHAR(50) '$.sicilNo') j;
    IF EXISTS (SELECT 1 FROM @y WHERE tip NOT IN ('YONETICILER','TALEP_SORUMLUSU','TALEP_ACAN','KISI')) THROW 50024, N'Bilinmeyen CC türü.', 1;
    IF EXISTS (SELECT 1 FROM @y y WHERE y.tip = 'KISI' AND (y.sicil_no IS NULL OR NOT EXISTS (SELECT 1 FROM gorev.personel p WHERE p.sicil_no = y.sicil_no)))
        THROW 50024, N'CC kişisi bulunamadı.', 1;
    BEGIN TRANSACTION;
    DELETE FROM gorev.eposta_cc_kural WHERE olay_no = @olay_no;
    INSERT INTO gorev.eposta_cc_kural (olay_no, tip, sicil_no, guncelleyen) SELECT @olay_no, tip, sicil_no, ORIGINAL_LOGIN() FROM @y;
    INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti)
    VALUES (N'EPOSTA_CC', N'eposta_cc_kural', CAST(@olay_no AS NVARCHAR(10)), N'CC listesi güncellendi (' + CAST((SELECT COUNT(*) FROM @y) AS NVARCHAR(10)) + N' kural)');
    COMMIT TRANSACTION;
END;
GO

INSERT INTO gorev.islem_log (islem, nesne, nesne_id, ayrinti) VALUES (N'SEMA', N'sema_surumleri', N'34', N'E-posta taslakları: eposta_taslak, eposta_cc_kural, sp_eposta_uret, tr_talep_eposta, tr_atama_eposta, sp_eposta_olay_*, sp_eposta_cc_*');
GO
