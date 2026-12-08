# Dilim 67 sınama listesi (SQL 045 gerçek sunucuda sınanmadı; önce SST_Ozluk yedeği)
1. Yönetici: tek günlük (08.12) atanmış görevde Görevi Yönet › Süre & Gün Planı › "Görevi başka tarihe taşı": yeni ilk gün 10.12.2026, neden yazıp Taşı → onay sorusu, görev 10.12'ye taşınır, atanan kişi 10.12'de görünür.
2. Çok günlü görev (ör. 07–11 Aralık) 2 gün ertelenir → tüm günler ve atamalar +2 gün kayar (09–13 Aralık).
3. Atanan kişinin 10.12'de başka görevi/izni varsa: o kişinin ataması çıkar, gün açıkta kalır; sorumlunun bildiriminde "N atama çıkarıldı" yazar; "Personeli eksik günler" kartında görünür.
4. Atanan kişiler ve sorumlu "GOREV_ERTELENDI" bildirimi alır.
5. Geçmiş tarih, aynı tarih ya da nedensiz taşıma hata verir.
6. Proje Sorumlusu: Süre sekmesinde aynı "yeni ilk gün" alanıyla revize ister (onaya düşer); Yönetici onaylayınca günler ve atamalar kayar, "kişi sayısı azalıyor" sorusu çıkmaz, revize bekleyenler listesinden kalkar.
7. Bekleyen revize satırında "görev taşıma → GG.AA.YYYY" yazar.
(Not: 1–5. maddeler artık revize formundaki alandan yapılır; Yönetici için anında uygulanır.)
