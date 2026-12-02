# Dilim 48 sınama listesi (gerçek sunucu + Outlook, sınanmadı)
1. **Yönetici:** Ayarlar › Kadro › "Kadroyu Özlük'ten eşitle". Beklenen: tabloda E-posta sütunu dolar (Özlük `e_mail_int`, yoksa `e_mail`); adresi olmayanlar "Adres yok".
2. **Yönetici:** Kullanıcı Yetki › bir bölümün personel listesini aç. Beklenen: her kartta "✉ adres".
3. **Yönetici:** Ayarlar › E-posta. Beklenen: genel anahtar açık, tüm olaylar işaretli.
4. **Sorumlu A** (normal yetkiyle açılmış uygulama, Outlook açık): talep aç; **Yönetici** (Outlook açık) onaylayıp atama yapsın. Beklenen: atanan personele ve sorumluya ≤ 15 sn içinde posta gider; Yönetici'nin Gönderilmiş Öğeler'inde görünür; gönderen Yönetici'nin kendi hesabı.
5. **Yönetici:** Kendi sorumlusu olduğu talepte kendi işlemi. Beklenen: kendine posta gelmez.
6. **Yönetici:** Ayarlar › E-posta'da bir olayı kapat, o olayı oluştur. Beklenen: posta üretilmez; "Son postalar"da görünmez. Genel anahtarı kapat/aç da dene.
7. Adresi olmayan personele bildirim. Beklenen: "Atlandı (adres yok)" olarak listelenir; adres Özlük'te girilip kadro eşitlendikten sonra "Takılanları bu bilgisayara al" ile gider.
8. Uygulamayı **yönetici olarak** aç (Outlook normal). Beklenen: E-posta sekmesinde kırmızı uyarı; postalar HATA/Bekliyor kalır ve "Bekleyenleri şimdi gönder" yetki mesajı verir. Normal yetkiyle açınca gider.
9. Outlook kapalıyken işlem yap. Beklenen: Outlook arka planda açılır ve posta gider (ilk seferde yavaş olabilir).
10. İzin/rapor postalarında yalnız tarih ve durum yazar; sağlık ayrıntısı/evrak eki yoktur.
