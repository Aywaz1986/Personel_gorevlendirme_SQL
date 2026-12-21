# Kabul listesi (rol × sekme) — birleştirmeden önce bir kez baştan sona

Otomatik denetimler (CI) şunlardır: `arayuz` iş akışı (komut/alan tutarlılığı, ESLint, duman testi), `sql-test` (yordamlar, yetki matrisi). Bu liste **gözle/elle** doğrulanacakları kapsar. Hata bulursan: sekme + düğme + ne bekledin / ne oldu → hata kaydı; düzeltince önce otomatik denetime karşılık gelen kontrolü ekleriz.
Her satır: ✔ çalışıyor · ✘ hata (not) · — uygulanamaz.

## Her rolde ortak
- [ ] Giriş: doğru ad/rol, doğru görünüm; kayıtsız kişi "yetkisiz" ekranı görür.
- [ ] Yenile: sekmenin verisi yenilenir; yetki/rol değişikliği uygulamayı kapatmadan yansır; açık pencere/yazı alanı bozulmaz.
- [ ] Koyu/açık tema, sekmeler arası geçiş, içerik alanı tam genişlik (logo soluna … Görünüm Geçişi sağına).
- [ ] Hata durumunda anlaşılır Türkçe mesaj (teknik metin / "undefined" yok).

## Yönetici
| Sekme | Kontrol |
|---|---|
| Bekleyen Talepler | Anlık arama (talep no, proje/faaliyet, talep sahibi, personel) · Revize & İkame Uyarıları açılır · İletişim varsayılan açık, gizle/göster · Atama onayı (çakışma seçenekleri) · Reddet/iptal · Yönet paneli: kişi çıkar, ikame, sorumlu devri, Revize (metin, saat, kişi sayısı, yeni son tarih → hafta sonu/tatil dahil), Erken bitir, Proje bağlamı, İptal |
| İzin Onayları | İzin/rapor kaydı, çakışma penceresi, ret, kısaltma, iptal, arşiv, CSV kaydı (Kaydet penceresi) |
| Haftalık Özet | Hazır görünümler (odak, süzgeç sıfırlama) · arama · bölüm/proje/yerleşke süzgeçleri · kartta Ana + Alt Proje · karta tıkla: Görevi yönet / Süre uzat-Revize · izin/rapor kartları |
| Ana Proje & Personel Analizi | Tablo/grafik açılır, süzgeçler çalışır |
| Proje Havuzu | Ekle, yeniden adlandır, Taşı/Birleştir (eforlar ve talepler hedefe geçer), Sil (efor 0 / bağlı talep mesajı), pasife al, arşiv |
| Bekleyen Talepler › Atanan | TLP numarasına göre yeniden eskiye · Yönet… › Devir/Erken/İptal/Revize/Proje formlarında Vazgeç ekranı kapatır |
| Proje Havuzu › Taşı / Birleştir | Hedef kutusunda yazarak arama; eşleşme yokken işlem yapılmaz |
| Vekâleten talep | Telefonun yanında (Talep Eden: Ad) |
| Akademik Takvim › Excel Şablonu İndir (.xlsx) | Gerçek Excel tarihi; yüklemede tarihler okunur |
| Ayarlar › Sistem › Canlıya geçiş | TEST'te 8 maddelik liste; CANLI'da yalnız "Sistem CANLI ortamda" satırı · Ayarlar'da Eski veri sekmesi yok |
| Ayarlar › İşlem Günlüğü (Denetim Merkezi) | 5 KPI kartı tıklanınca sekme+süzgeç · 3 sekme · alan haritası 8 kart · tarih/alan/tip/arama süzgeçleri · satır ayrıntısı (KVKK, zarf) · CSV kaydı (dışa aktarım olarak da yazılır) · saklama temizliği onay ister · Sorumlu/Saha'da sekme yok |
| Akademik Takvim | Ekle/düzenle/sil, tatil, Excel/CSV şablonu (Kaydet penceresi), yıl değişimi |
| Kullanıcı Yetki | İstisna ekle/aktif-pasif/sil · Saha personeli listesine ekle kutusu · kadro eşitleme · bölüm eşleştirme |
| Ayarlar | Bağlantı, görünüm tercihleri |

- [ ] (Dilim 43) Giriş, kapanış ve 20 dk zaman aşımı olay_log'a düşer (Ayarlar › İşlem Günlüğü › Kullanıcı Hareketleri: OTURUM).

- [ ] Dilim 67 (ek): e-posta kısayolu ağ yoluyken postada tıklanır; sorumlu devrinden sonra Haftalık Özet'te yeni sorumluya Görevi Yönet; Ayarlar › E-posta'da Görev ertelendi taslağı (docs/test-dilim-67.md A–D)
- [ ] Dilim 68: eylem düğmeleri (talep gönder, atama, revize, devir, erteleme, izin/rapor...) önce Özet Onay Kutusu açar; Onayla sonrası kutuda "Gönderiliyor" + Outlook uyarısı, bitince kapanır (docs/test-dilim-68.md)
- [ ] Dilim 67: Görevi Yönet › Süre sekmesi › revize formunda "Görevi başka tarihe taşı — yeni ilk gün" (Sorumlu isteyebilir, Yönetici onaylar/uygular): görev ve atamalar kayar, revize bekleyenden kalkar; çakışan kişinin ataması çıkar (docs/test-dilim-67.md)
- [ ] Dilim 69: Gelen talepte Reddet'in yanında **Atanamadı** (kartta ve atama panelinde); işaretli günler talepten düşer, talep reddedilmez.
- [ ] Dilim 75: Görevi Yönet yeni arayüz: 5 sekme prototipteki gibi (KPI + çekmeceler + gün matrisi; kişi kartları + gün bazlı kadro; fark kartları + zaman tüneli); her sekmedeki işlemler eskisi gibi çalışır.
- [ ] Dilim 74: Görevi Yönet › Süre & Gün Planı: günlerin yanında "Günü çıkar" ve "Gün ekle" var; Pzt-Sal-Cum gibi gün atlayan revize istenir/uygulanır.
- [ ] Dilim 73: Kısmen atanmış görevde (2 kişi istendi, 1 atandı) Yönet… ekranında "Henüz atanmamış N kişi-gün" bandı ve "Personel ata…" görünür; tıklayınca atama paneli açılır, atama sonrası Görevi Yönet'e dönülür.
- [ ] Dilim 72: Ayarlar › E-posta: olay satırında "Alıcıyı değiştir" ve "CC’yi değiştir" düğmeleri ilgili bölümü açar; ek alıcı eklenip kaydedilir; standart alıcı kapatılabilir (zorunlu olayda kapalı değil).
- [ ] Dilim 71: Ayarlar › E-posta › Uygulama kısayolu: kaydedince önizleme (✔ bağlantı / ⚠ çıkmaz); tırnaklı yapıştırılan yol çalışır; postada işlem adı mavi, tıklanır.
- [ ] Dilim 71: 14 gün ufku — başlangıcı pencerede, ara vermeyen görev pencereyi aşan günlerine atanır; boşluklu görevde sınır sonrası engellenir (docs/test-dilim-71.md).
- [ ] Dilim 70: Onay kutusundan sonra sunucu hatası (çakışma vb.) gerçek mesajla gösterilir; ⟳ Yenile Bekleyen Talepler'i baştan kurar ve sekmeyi korur.
- [ ] Dilim 70: Kapalı sekmesinde Yönetici "🗑 Kalıcı sil" / "Kapalıların tümünü sil" (onay kutusuyla); açık görev silinmez (docs/test-dilim-70.md).
- [ ] Dilim 69: Revize & İkame › "İncele / Karar ver…" Geçmiş & Onaylar sekmesini açar; bekleyen revizesi olan görevde her sekmede karar bandı; Reddet… › ret nedeni › Reddi kaydet onay kutusuyla çalışır.
- [ ] Dilim 66: Atanamadı formunda eksik günler onay kutusuyla çoklu seçilir; Revize & İkame'de "Personeli eksik günler" kartı; Analiz › Atanamayan günler sekmesi; bildirilen talebin sorumlusuna e-posta (olay 19) (docs/test-dilim-66.md)
- [ ] Talep › Revize & İkame › Personel: eksik personeli olan gün/dilimde **Atanamadı** düğmesi; nedenle bildirince talep reddedilmeden gün düşer (Dilim 65, docs/test-dilim-65.md).

## Proje Sorumlusu
- [ ] Yeni talep (proje yolu, günler, kişi sayısı), aktif taleplerim, geri çekme, revize isteği, sorumlu devri isteği.
- [ ] Haftalık Özet ve Akademik Takvim **salt okunur** (ekleme/silme yok; boş günde "tıkla" ipucu yok).
- [ ] İzin / Rapor Bilgisi: yalnız görüntüleme.

## Saha Personeli
- [ ] Görevlerim: kendi görevleri, izin talebi, rapor beyanı (belge yükleme 10 MB sınırı), iptal.
- [ ] "Saha personeli listesine ekle" işareti kaldırılmış kişi: ekranlar açılır, ama listelerde/atama adaylarında yoktur.
- [ ] Haftalık Özet ve Akademik Takvim salt okunur.

## Yetki sınırı (negatif)
- [ ] Sorumlu/Saha yönetici ekranlarına ve komutlarına ulaşamaz (arayüzde menü yok; zorlansa bile sunucu yetki hatası verir — `YetkiMatrisiTests` otomatik doğrular).

- [ ] Revize > Yeni son tarih ile uzatma: atanmış kişiler yeni günlere otomatik atanır, Haftalık Özet'te görünür; atlananlar bildirimde sayılır (Dilim 32).
- [ ] Her tarih kutusunun yanında 📅 seçici var (Dilim 32).

- [ ] Ayarlar yalnız Yenile yanındaki düğmeden açılır; Bekleyen Talepler alt sekmeleri Atanmış/Bekleyen/Revize/İzin Onayları (Dilim 33).
- [ ] Sorumlu/Saha 20 dk boşta uygulama kapanır, Yönetici kapanmaz (Dilim 33).

- [ ] Sorumlu vekâleten başka Sorumlu adına talep açar; açan listede görür (Dilim 34).
- [ ] Takvimde aynı güne ÖÖ + ÖS eklenir ve ikisi görünür; Şablon Yükle önizlemeli (Dilim 34).

- [ ] Görev kartı > Görev / Durum Detayı > ⚙️ Görevi Yönet (5 sekme); Bekleyen Talepler > Yönet… aynı ekran; Özeti Kopyala/.eml; Aynı Ekiple Devam Talebi (Dilim 35).
- [ ] Analiz: 5 KPI kartı (sürükle-bırak), Görsel efor paneli, 4 sekme (Proje adam-gün ağacı, Kırılım, Personel, Arşiv), ▾ sırala/süz, personel satırı > sağ çekmece (zaman çizelgesi).

## Dilim 46 – Çalışma yeri ve bağlantı tanısı
- Ağ klasöründen açılan exe yerel kopyadan yeniden başlar; Ayarlar › Sistem'de "Çalışma yeri" satırı.
- Bağlantı hata ekranında "Tanı bilgisini göster" ve "Tanı bilgisini kopyala" düğmeleri.
- `Gorevlendirme.baglanti.json`: `yerelCalistir` (false = kapat), `zamanAsimi` (sn).

## Dilim 61 – Atama Hepsi kutusu
Bkz. docs/test-dilim-61.md.

## Dilim 60 – Yazı kapsamı
Bkz. docs/test-dilim-60.md.

## Dilim 59 – E-posta şablonları
Bkz. docs/test-dilim-59.md.

## Dilim 58 – Postada talep no
Bkz. docs/test-dilim-58.md.

## Dilim 57 – Sol menü
Bkz. docs/test-dilim-57.md.

## Dilim 56 – Posta, ikame, ayar
Bkz. docs/test-dilim-56.md: rapor postaları, İzin/Rapor rozeti, çıkarılan kişinin ikame listesi, kutu konumu ve logo (boyut) herkeste aynı.

## Dilim 55 – Rapor onayı
- Saha raporu "Yönetici onayı bekliyor"; Yönetici onayla (tarih düzeltmeli) / reddet; onaydan önce izin ve atama etkilenmez.

## Dilim 54 – Düzeltmeler
- Revize formunda Proje sorumlusu devri alanı; ikame ekranında "Başka göreve atandı"; logo/filigran ve bağlantı kutusu tüm personelde aynı.

## Dilim 53 – Vekâleten talepte posta
- Vekâleten talep onaya gönderilince sorumlu ve açan kişiye posta kuyruğa girer; Ayarlar › E-posta'da olay 16 görünür.

## Dilim 52 – Posta durumu (bağlantı penceresi)
- Bağlantı penceresinde "Posta" satırı: aktifse ✔ ve yeşil kutu; yetki uyuşmazlığı / klasik Outlook yok → ✖ ve kırmızı kutu; belirsiz → ⚠ ve turuncu kutu.

## Dilim 51 – Gönderim takibi
- Her rolde: posta varken köşede "✉ Gönderiliyor/Gönderilemedi" rozeti; tıklayınca durum penceresi (tablo, Tekrar dene, Hatalıları tekrar dene, Outlook'u öne getir, Hata uyarısını gizle). ≥10 sn bekleyen postada üstte onay uyarı bandı.

## Dilim 50 – Yetki düşürme
- Exe sağ tık "Yönetici olarak çalıştır" ile açılınca kısa süre sonra normal yetkili pencere açılır; E-posta ekranında yetki uyarısı çıkmaz.

## Dilim 49 – E-posta taslakları ve CC
- Ayarlar › E-posta (yalnız Yönetici): 15 olay tablosu (açık/kapalı, Zorunlu kilidi, CC özeti), "Taslak / CC" düzenleyici (konu, gövde, yer tutucular, önizleme, varsayılana döndür, CC rolleri + kişi arama), "Tümünü aç/kapat".

## Dilim 48 – Otomatik e-posta
- Ayarlar › E-posta (yalnız Yönetici): genel anahtar, tür bazında açma/kapama, sayılar, "Bekleyenleri şimdi gönder", "Takılanları bu bilgisayara al", son postalar.
- Kullanıcı Yetki › Bölüm Personelleri kartlarında ve Ayarlar › Kadro tablosunda e-posta adresi (Özlük'ten).
- Bildirim oluşunca ilgili kişiye (kendi işlemi hariç) posta kuyruğa düşer; işlemi yapanın uygulaması 15 sn içinde Outlook ile gönderir.
- [ ] Dilim 76: Yönetici, herhangi bir onay kutusunda "Bilgilendirme e-postası gönder" tikini varsayılan işaretli görür; tik kaldırılıp onaylanınca işlem yapılır, e-posta kuyruğuna satır düşmez; Yönetici olmayan kullanıcıda tik görünmez.
- [ ] Dilim 77: Görevi Yönet › Personel: gün satırı "İkame…" yalnız o günü değiştirir (tik kalkınca bu günden itibaren); Geçmiş & Onaylar'da Yönetici "Tam denetim günlüğü" tablosunu görür, Sorumlu görmez.
- [ ] Dilim 79: Ayarlar › Sistem'de Asgari uygulama sürümü ve Atama ufku kaydedilir (onay kutusunda e-posta tiki yok); çalışan sürümden büyük asgari sürüm reddedilir; kadro eşitleme onay kutusu ister; hatalı e-posta varsa Yönetici ana ekranda kırmızı kart görür; görev denetim günlüğü süzülür ve CSV iner.
- [ ] Dilim 80: Yönetici ana ekranda eksik kadrolu yakın görevler için kart görür; Görevi Yönet › Personel › Takvim aylık görünüm açar; denetim günlüğünde Görevden çıkarma satırı geri alınır; Ayarlar › Sistem'de güncelleme yolu ve veri bekletme çalışır; Cuma+Pazartesi görevine ufuk istisnası uygulanır.
- [ ] Bekleyen Talepler: Yönetici görev kartlarında seçim kutusu; toplu personel atama ve toplu iptal tek onayla çalışır, sonuç kutusu görünür (Dilim 80).
- [ ] Haftalık Özet: ✉ E-postayla gönder — adres boşken gitmez; onay sonrası ekrandaki hafta/süzgeçle tablo e-postayla gelir (Dilim 81).
- [ ] Haftalık Özet: kayıtlı adres listesi kaydet/seç/sil; 🖨 Yazdır / PDF tabloyu yazdırır (Dilim 82).
- [ ] Görevi Yönet › Geçmiş: ikame satırında ↩ İkameyi geri al; Bekleyen Talepler: ➖ Seçililerden personel çıkar (Dilim 82).
- [ ] Geçmiş güne düşen rapor onaylanınca o günün ataması "Atanamadı" (Personel sağlık raporu iletildi) olur, ikame istemez; gelecek günler ikame bekler (Dilim 91).
- [ ] İzin/Rapor arşivinde tarihler gg.aa.yyyy ve gün sayısı doğru; bekleyen rapor "İzin / Rapor Onayları" sayacında; rapor yüklenince yöneticiye bildirim düşer (Dilim 90).
- [ ] Kapalı › Atanamadı görevde ↩ Yeniden aç (neden zorunlu) → Onay bekliyor; Kullanıcı Yetki'de muaf rozeti; Ayarlar › E-posta'da adresi eksik kişiler kartı (Dilim 89).
- [ ] Görevin tüm günleri için Atanamadı bildirimi: talep reddedilmez, Kapalı listesinde "Atanamadı" olur; sahibine bildirim gider (Dilim 88).
- [ ] Ana ekran Eksik Kadro kartı (5 gün) › tıklayınca Bekleyen Talepler yalnız eksik kadrolu görevleri gösterir; Süzgeci kaldır (Dilim 86).
- [ ] Görevi Yönet › Süre › Erken bitir: neden kutusu var; atanmış kişi varken nedensiz uygulanmaz (Dilim 85).
- [ ] Kullanıcı Yetki › E-posta bilgilendirmesi almayacak kişiler: kişi ekle/çıkar/kaydet; muaf kişiye e-posta ve haftalık özet gitmez, yetkisi sürer (Dilim 84).
- [ ] Ayarlar › E-posta › 📅 Haftalık özet e-postası… düğmesi (pencere): ayar/ek kişi kaydı, alıcı önizleme, Şimdi gönder; Pazartesi sabahı otomatik gider (Dilim 83).

- [ ] Dilim 92: yazma işleminden sonra rozetler anında, başkasının işlemi ≤10 sn içinde güncellenir; değişiklik yokken liste yenilenmez.
- [ ] Dilim 95: Haftalık Özet ekranında e-posta düğmesi; bu hafta/önümüzdeki hafta seçilip önizleme ve gönderim yapılır.
- [ ] Dilim 96: e-posta tablosu Haftalık Özet ekranı gibi renkli kartlı görünümde (Outlook'ta kontrol edilir).
- [ ] Dilim 97: e-posta formunda alıcı adı yazınca Özlük adresleri önerilir; içerik seçimi (tablo/görev listesi); Önizleme penceresi.
- [ ] Dilim 98: haftalık özette "Daha önce gönderilenlere de tekrar gönder" kutusu; önizleme ve gönderim tekrar kapsar.
- [ ] Dilim 99: Yönetici menüsünde "Kadro Tahmini & Yük"; Kadro tahmini sekmesi gün gün gerekli/atanmış/eksik/müsait ve RISK uyarısı gösterir; "Göster" eksik görevleri açar; Yük dengesi sekmesi doluluk ve durum (Yüksek/Düşük/Boşta) gösterir; Proje Sorumlusu ve Saha menüsünde yoktur.
- [ ] Dilim 99: Kadro tahmini, Yük dengesi ve Bekleyen Talepler ekranlarındaki "⬇ Excel" dosyayı kaydeder; Excel'de sayı sütunları sayısaldır.
- [ ] Dilim 100: vekâleten açılan talep onaylanınca (ve reddedilince) e-posta proje sorumlusuna, atanan saha personeline ve talebi açana gider; açan sorumluyla aynı kişiyse ek posta gitmez.
