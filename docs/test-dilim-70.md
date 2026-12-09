# Dilim 70 sınama listesi (SQL gerektirir; önce SST_Ozluk yedeği alın)
1. Yönetici: Bekleyen Talepler › Kapalı → kapalı görev kartında **🗑 Kalıcı sil** → Özet Onay Kutusu ("kalıcı silinsin mi? geri alınamaz") → Kalıcı sil → görev listeden ve Analiz'den kalkar.
2. Yönetici: Kapalı sekmesinde **🗑 Kapalıların tümünü sil** → "TÜM" uyarılı onay → hepsi silinir; açık görevler (onay bekleyen, atanmış, taslak) yerinde kalır.
3. Açık görev kartında Kalıcı sil düğmesi yoktur. Proje Sorumlusu / Saha kullanıcısı düğmeyi görmez.
4. Denetim Merkezi: her silme için `TALEP_SIL` satırı (kim, hangi TLP, durum) görünür.
5. Silinen görevin bildirimleri/e-posta kuyruğu kayıtları da gitmiştir (Posta durumu penceresinde görünmez).
