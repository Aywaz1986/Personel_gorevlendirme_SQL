# Dilim 46 sınama listesi
Ön koşul: yeni exe ortak klasörde; saha makinesi (daha önce "pre-login handshake" hatası alan). Geçici `Gorevlendirme_Baslat.cmd` kullanılmasın.

1. **Saha kullanıcısı:** `Gorevlendirme.exe`'ye ortak klasörden çift tıkla. Beklenen: uygulama açılır ve **bağlanır** (ilk açılışta bir iki sn gecikme olabilir). Pencere başlığı/ekran normal.
2. **Saha kullanıcısı:** Ayarlar › Sistem (yetkisi varsa) ya da Yönetici: "Çalışma yeri" satırı **Yerel kopya** yazar.
3. **Saha kullanıcısı:** `%LocalAppData%\Gorevlendirme\app\Gorevlendirme.exe` dosyası var.
4. **Yönetici:** Ortak klasördeki exe'yi yeni sürümle değiştir. Saha kullanıcısı uygulamayı kapatıp yeniden açınca yeni sürüm çalışır (Sistem › Uygulama sürümü).
5. **Aynı kullanıcı iki pencere:** ikincisini açınca bir hata çıkmaz; ikinci pencere de açılır (yerel kopya kilitliyse önceki sürüm kullanılır, "Çalışma yeri" satırında not görünür).
6. **Yönetici:** `Gorevlendirme.baglanti.json` içine `"yerelCalistir": false` ekle. Saha makinesinde exe ağdan açılır; "Çalışma yeri": Ağ klasöründen (yerel kopya kapalı). Ardından ayarı sil/true yap.
7. **Yönetici:** `"zamanAsimi": 60` ekle; bağlantı normal. Sunucu adını bilerek yanlış yazıp aç: hata ekranı ~60 sn sonra çıkar.
8. **Hata ekranı:** Bağlantı hatası ekranında "Tanı bilgisini göster" → metin görünür (sürüm, çalışma yeri, sunucu, hata zinciri, ön yorum; parola yok). "Tanı bilgisini kopyala" → panoya; Not Defteri'ne yapıştır.
9. **Yerel diskten açan kullanıcı** (ör. Murat): davranış değişmez; "Çalışma yeri": Yerel disk.
10. **Güvenlik yazılımı:** Kopyalama/yeniden başlatma uyarı ya da engel çıkarırsa not et (sınanmadı: gerçek ortamda görülecek). Engel varsa uygulama ağdan açılır; `Gorevlendirme_Baslat.cmd` yedek yoldur.
