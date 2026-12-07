# Dilim 65 sınama listesi (SQL 043 + arayüz)
0. Yedek al (docs/SQL.md §8); uygulamayı aç, 043 uygulanır.
1. Üç günlük bir talep aç, personeli tüm günlere ata. Aynı personeli başka bir talebin ortadaki gününe "çakışan görevden çıkar ve ata" ile geçir.
2. Revize & İkame uyarılarında ilk talep "başka göreve atandı" olarak görünür. Talebi aç › Personel sekmesi: boşalan gün satırında **Atanamadı** düğmesi var, dolu günlerde yok.
3. Atanamadı › neden yaz (zorunlu) › Bildir. Talep reddedilmez; durum TAMAMEN_ATANDI olur, o gün tablodan düşer, uyarı listesinden kalkar.
4. Proje sorumlusunun bildirimlerinde "…için N kişilik personel atanamadı (neden)" görünür.
5. Çok kişilik günde (ör. 3 kişi istenen, 2 atanan) Atanamadı: istenen kişi sayısı 2'ye iner.
6. Talebin tek günüyse Atanamadı bildirilemez, talebi reddetme/iptal yolu kalır.
7. Nedensiz Bildir uyarı verir; Proje Sorumlusu hesabında düğme görünmez.
