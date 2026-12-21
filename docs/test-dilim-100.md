# Dilim 100 sınama listesi
SQL 075 sunucuda sınanmadı (CI sql-test sınar). Önce şema kurulum ekranı 075'i uygular. E-posta gönderimi açık ve kişilerin Özlük e-posta adresi dolu olmalı.

| Kim | Ne yapar | Beklenen |
|---|---|---|
| Yönetici A | Proje Sorumlusu B adına vekâleten talep açar ve gönderir | Mevcut davranış: B ve yöneticiler "vekâleten talep" postasını alır |
| Yönetici C | Talebi onaylar (atama yapar) | Proje sorumlusu B'ye onay postası gider; atanan saha personeline kendi atama postası gider; **talebi açan A'ya da onay postası gider** |
| Yönetici A | Talebi kendisi onaylar | A'ya posta gitmez (işlemi yapan alıcı olmaz); B ve saha personeli alır |
| Yönetici | Vekâleten açılmış talebi reddeder | B'ye ret postası gider; açan başka bir yöneticiyse ona da gider |
| Proje Sorumlusu B | Kendi açtığı talep onaylanır | B'ye tek posta gider (ikinci kopya yok) |
| Yönetici | E-posta ayarlarında olay 2'ye "Talebi açan" ek alıcısı da ekler | Açan yine tek posta alır |
| Yönetici | E-posta takip ekranına bakar | Açan için ayrı kuyruk satırı görünür; saha personeli kişi başına tek posta alır |
