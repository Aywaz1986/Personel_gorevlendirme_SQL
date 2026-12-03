# Dilim 50 sınama listesi (Windows, sınanmadı)
1. Exe'ye sağ tık › Yönetici olarak çalıştır: bir an sonra normal yetkili pencere açılır, yönetici örneği kapanır; E-posta ekranında yetki uyarısı yok.
2. Aynı exe'yi çift tıkla (normal): tek pencere, yeniden başlatma yok.
3. Ağ klasöründen yönetici olarak aç: normal yetkili örnek yerel kopyayla (Dilim 46) açılır.
4. Outlook açıkken bir işlem yap (ör. atama): posta kuyruğunda GONDERILDI olur.
5. UAC kapalı/yerleşik yönetici hesabı: pencere yine yönetici açılırsa (döngü yok, 30 sn içinde ikinci deneme yapılmaz) uyarı sürer; uygulamayı normal hesapla açın.
6. E-posta ekranında **Outlook sınaması**: normal yetkide Outlook açıkken sınıflandırma penceresi çıkarsa onayla → "Gönderim çalışıyor", kendi gelen kutuna sınama postası düşer.
7. Pencereyi 45 sn onaylama → "Outlook yanıt vermedi… sınıflandırma penceresini onaylayın" uyarısı; sonra onaylayınca posta yine gelir.
8. Uygulamayı yönetici, Outlook'u normal aç (UAC kapalı değilse): sınama "YÖNETİCİ yetkisiyle çalışıyor… normal açın" der; ekranda yetki satırında "uygulama YÖNETİCİ, Outlook normal" görünür.
9. Outlook kapalıyken sınama: Outlook arka planda açılır, sonuç gelir.
10. Yönetici olarak aç → normal yetkili pencere açılmalı. Açılmazsa: Outlook sınamasında "Yetki düşürme günlüğü" satırını (ya da `%LocalAppData%\Gorevlendirme\yetki_dusur.log`) bana ilet; neden orada yazar (kabuk belirteci hatası, 30 sn işareti vb.).
11. Yönetici olarak aç; yine yönetici açılırsa birkaç saniye bekle (yöntemler sırayla denenir, her yeniden başlatma ~birkaç sn). Sonunda Outlook sınamasındaki "Yetki düşürme günlüğü" satırında tanı (`belirteç tipi`, `kabuk yükseltilmiş`, `EnableLUA`, `RUNASADMIN`) görünür; bunu ilet.
12. Masaüstündeki ve ortak klasördeki exe'yi AYRI AYRI (arada en az 15 sn) yönetici olarak aç; ikisi de normal yetkili açılmalı. Ortak klasördekinde pencere birkaç sn geç gelebilir (yerel kopya).
