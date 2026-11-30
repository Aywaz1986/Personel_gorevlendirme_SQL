# Dilim 43 sınama listesi (Denetim Merkezi)

Ön koşul: yeni exe + Ayarlar › Sistem'den şema güncellemesi (028). Hesaplar: Yönetici (Y), Proje Sorumlusu (S), Saha (H). Sunucuda `gorev` şeması TEST'te olmalı.

**A. Kurulum ve yetki**
1. Y: Ayarlar › Sistem › şemayı güncelle. Beklenen: şema sürümü 28; hata yok.
2. S ve H: ⚙ Ayarlar. Beklenen: "İşlem Günlüğü" sekmesi YOK.
3. Y: Ayarlar › İşlem Günlüğü. Beklenen: "İşlem Günlüğü & Denetim Merkezi" açılır; 5 KPI kartı, 3 sekme, 8 alan kartı; KPI "Veri yazan N/N yordam islem_log kapsamında" (N/N eşit, eksik yoksa yeşil rozet).

**B. Oturum izleri**
4. S: uygulamayı aç, Yenile'ye bas, uygulamayı kapat. Y: Kullanıcı Hareketleri › OTURUM. Beklenen: S için `OTURUM_AC` (rol bilgisiyle, istemci sürümüyle) ve `OTURUM_KAPAT`; Yenile ek giriş satırı üretmez.
5. S: 20 dk hiçbir şey yapma. Beklenen: uygulama kapanır; Y'de `ZAMAN_ASIMI` satırı görünür (sorumlu kullanıcı adıyla).
6. Tanımsız bir Windows hesabıyla aç (yetkisiz ekran). Beklenen: `YETKISIZ_GIRIS`.

**C. Hassas okuma ve dışa aktarım**
7. Y: bir sağlık raporu evrakını aç/indir. Beklenen: OKUMA › `RAPOR_EVRAK_AC` (nesne no = rapor kodu, ayrıntıda personel adı/sicil). Evrakı açma yetkisi olmayan H'nin denemesi evrak izi yazmaz.
8. Y: Analiz › personel çekmecesi; İzin/Rapor listesi. Beklenen: `PERSONEL_DETAY_OKU`, `IZIN_LISTE_OKU`/`RAPOR_LISTE_OKU`.
9. Y: Haftalık Özet Excel, Analiz Excel, bir CSV kaydı. Beklenen: DIŞA AKTARIM satırları (dosya adı nesne no). Kayıt penceresinde İptal'e basılan dışa aktarım yazılmaz.
10. Y: Denetim Merkezi'nde CSV Olarak İndir. Beklenen: dosya iner; Denetim Merkezi'nde `LOG_CSV_AKTAR` ve açılış için `LOG_GORUNTULE` satırı vardır.

**D. Engel olayları**
11. S ile çakışan bir atamayı onaylamayı dene (veya Y ile izinli kişiye görev ver). Beklenen: ekranda mesaj; Y'de DOĞRULAMA › `CAKISMA_ENGELI` / `IZIN_RAPOR_ENGELI`.
12. H, SQL'e doğrudan bağlanıp yönetici yordamı çağırırsa (örn. SSMS: `EXEC gorev.sp_denetim_liste`) 50023 alır. Uygulamadan bu yol kapalı; yalnız sunucu davranışı için.

**E. Arayüz hareketleri**
13. S: birkaç sekme ve düğmeye tıkla, bir arama kutusuna "GIZLI123" yaz, 15 sn bekle. Y: ARAYÜZ. Beklenen: `UI_TOPLU_OLAY` (nesne no `YIGIN-n`) ayrıntısında `Sekme[…] → Düğme[…]`; "GIZLI123" HİÇBİR kayıtta yok.
14. Y: Denetim Merkezi'nde gezin. Beklenen: kendi tıklamaları (CSV, Uygula…) ARAYÜZ olarak yazılmaz.

**F. Ekran işlevleri**
15. KPI kartlarına tıkla. Beklenen: ilgili sekme ve süzgeç (YAZMA → Veri Değişiklikleri; OKUMA → Kullanıcı Hareketleri…).
16. Alan, işlem tipi ve arama süzgeçleri; "Alana Göre Grupla / Kronolojik" geçişi; Sıfırla.
17. Tarih aralığını daralt (Uygula). Beklenen: yalnız o aralık; 2000 kayıttan fazlaysa "en yeni 2000 kayıt" uyarısı.
18. Satıra tıkla. Beklenen: ayrıntı penceresi; kullanıcı + ad soyad, sunucu zamanı, KVKK satırı, zarf JSON.
19. Alan haritasında "Bu Alanın Kayıtlarını Aç →". Beklenen: o alana süzülmüş doğru sekme.

**G. Değiştirilemezlik ve saklama**
20. SSMS (db_owner): `UPDATE gorev.olay_log SET islem=N'X'` ve `DELETE FROM gorev.olay_log`. Beklenen: 50010 "değiştirilemez".
21. Y: "Saklama süresi dolan olay kayıtlarını temizle" (onay). Beklenen: "0 olay kaydı silindi" (12 aydan eski yoksa); islem_log sayısı değişmez; islem_log'da `OLAY_TEMIZLE` satırı.
22. Y: bir bildirimi okundu işaretle. Beklenen: Veri Değişiklikleri'nde `BILDIRIM_OKUNDU` (TALEP alanı).

**H. Dışa dönük kapsam**
23. Kontrol: Alan haritasındaki rozet "3/3" gibi tüm yazan yordamları kapsıyorsa yeşil; eksik varsa sarı ve üzerine gelince yordam adları görünür.

Otomatik (CI): xUnit `DenetimTests`, SqlTests `DenetimTests` (+ `IzinRaporTests` evrak izi), arayüz senaryoları `denetim_merkezi`, `denetim_yetki`, `olay_yakalama`, `olay_zaman_asimi_sirasi`; `arayuz_denetim`, `kontrol_tarama`, `yetki_haritasi`.
