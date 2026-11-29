# Dilim 42 sınama listesi

1. Klasörde eski `Gorevlendirme.baglanti.json` + `Gorevlendirme.pencere.json` varken uygulamayı aç. Beklenen: bağlanır; yüzen pencere eski kurum konumunda açılır.
2. Yönetici bağlantı penceresinde bir ayarı kaydet (Varsayılan olarak kaydet) veya 📌 iğnele. Beklenen: `Gorevlendirme.pencere.json` silinir, `Gorevlendirme.baglanti.json` içinde hem bağlantı alanları hem `pencere` bulunur.
3. 📌 iğneyi kaldır. Beklenen: dosyadan yalnız `pencere` kalkar, bağlantı çalışmaya devam eder.
4. Varsayılan bağlantıyı sil. Beklenen: konum (iğneliyse) kalır; ikisi de yoksa dosya kalkar.
5. Otomatik: CI `derle` BaglantiYapilandirmaTests (3 yeni test).
