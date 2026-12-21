# Değişiklik günlüğü

Her değişiklik önce **Yayınlanmamış** bölümüne yazılır; sürüm yükselince bölüm sürüm başlığına dönüştürülür.

## Yayınlanmamış
### Dilim 100 – Vekâleten açılan talepte onay ve ret e-postası açana da gider (2026-12-21) — dal `dilim-100-eposta-talep-acan` (doğrudan `main`)
- İstek (Murat): vekâleten talep açılmışsa görev onayı e-postası talep edene, proje sorumlusuna ve saha personeline gitmeli. Önceki durum: sorumluya (ATANDI) ve atanan saha personeline (ATAMA_KISI) gidiyordu; vekâleten açan yalnız "Talebi açan" ek alıcı kuralı eklenirse alıyordu.
- SQL 075: `sp_eposta_uret` (070 gövdesi) + varsayılan açan alıcısı: `ATANDI` (olay 2, onay) ve `REDDEDILDI` (olay 3, ret) bildirimlerinde talebi açan kişi (açan, talep sorumlusundan farklıysa) da alıcı olur. İşlemi yapan, muaf kişiler ve kapalı olay/tür süzgeçleri eskisi gibi uygulanır; "Talebi açan" ek alıcı kuralı da varsa tek posta gider. Kişiye özel atama postası (ATAMA_KISI) açana gitmez. Olay 2'nin alıcı açıklaması güncellendi.
- Kapsam dışı (isteğe bağlı sonraki adım): iptal (olay 7) ve erken bitiş (olay 8) bilgisinin açana gitmesi.
- Test: SQL `Dilim100Tests` (4 senaryo). SQL 075 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 99 – Kadro tahmini, yük dengesi ve Excel dışa aktarım (2026-12-20) — dal `dilim-99-kadro-tahmin-yuk` (doğrudan `main`)
- İstek (Murat): önerilen 1 (kadro tahmini), 2 (yük dengesi raporu) ve 5 (Excel dışa aktarım) uygulansın. Not: haftalık matris, proje/personel analizi ve geçmiş görev Excel'i zaten vardı; bu dilimde yalnız eksikler eklendi.
- **Yeni ekran "Kadro Tahmini & Yük" (yalnız Merkez Yönetici; menüde Ana Proje & Personel Analizi'nin yanında):**
  - *Kadro tahmini:* bugünden 7/14/21/28 gün; her gün için gerekli / atanmış / eksik kişi-gün ve müsait saha kişi-günü. Eksik müsaitten fazlaysa gün **RISK** (doldurulamayabilir), eksik varsa **ACIK**, yoksa **TAMAM**. Eksik görevler gün satırında listelenir; "Göster" Bekleyen Talepler'i yalnız o görevlerle açar (Eksik Kadro kartıyla aynı yol).
  - *Yük dengesi:* dönem (son 30/90 gün, bu ay, önümüzdeki 14/30 gün) için aktif saha personelinde adam-gün, görev günü, izin, rapor, çalışılabilir gün ve **doluluk** (adam-gün ÷ çalışılabilir gün). Ortalamanın 1,25 katından fazlası "Yüksek yük", yarısından azı "Düşük yük", hiç görevi olmayan "Boşta". Durum süzgeci vardır.
- **Excel:** her iki sekmede `⬇ Excel`; Bekleyen Talepler ekranında `⬇ Excel` (görebildiğin tüm talepler). Dışa aktarımlar olay günlüğüne `DISA_AKTARIM` olarak yazılır.
- SQL 074: `sp_kadro_tahmin`, `sp_yuk_dengesi` (ikisi de yalnız Yönetici, yalnız okur). Köprü: `kadroTahmin`, `yukDengesi`, `planlamaExcel`, `talepListeExcel`.
- Tatil tanımı: hafta sonu ya da takvimde TAM gün tatil; yarım gün (ÖÖ/ÖS) tatiller yok sayılır. Ağırlık: Tam gün = 1,0; ÖÖ/ÖS = 0,5.
- Test: `PlanlamaTabloTests` (tablo üreticileri), SQL `Dilim99Tests` (yetki, ACIK→RISK, boşta), UI senaryo `planlama`. SQL 074 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 98 – Haftalık özet: değişiklikten sonra tekrar gönder (2026-12-17) — dal `dilim-98-ozet-tekrar-gonder` (doğrudan `main`)
- Hata (Murat): özet bir kez gönderildikten sonra değişiklik yapılınca tekrar göndermek istendi; "Alıcıları göster" boş geliyordu (gönderilmiş kişiler plandan düşüyor).
- Haftalık özet penceresine **"Daha önce gönderilenlere de tekrar gönder"** kutusu (`#hz-tekrar`). İşaretliyken önizleme ve "Şimdi gönder" daha önce gönderilmiş (ve atlanmış) kişileri de kapsar; onay kutusu "TEKRAR gönderilir" yazar. İşaretsizken eskisi gibi (gönderilmişe gitmez). Önizleme boşsa nedenini ve kutuyu söyler.
- SQL 073: `sp_haftalik_ozet_plan` `@tekrar` (yalnız elle gönderimde etkili; otomatik Pazartesi gönderimi her kişiye bir kez gider). Köprü `haftalikOzetOnizle`/`haftalikOzetGonder` `tekrar` alır.
- Test: SQL `Dilim98_tekrar_secenegi_gonderilenleri_yeniden_plana_alir`, UI senaryo `ozet_hafta_sec` (tekrar iletimi). SQL 073 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 97 – E-posta: alıcıyı adla bul, görev listesi ekle, önizleme (2026-12-17) — dal `dilim-97-eposta-alici-onizleme` (Dilim 96 üzerine; #100 önce birleşmeli)
- İstek (Murat): E-postayla gönder özlükteki maillere bağlansın (isim yazınca adresler gelsin); haftanın görev tablosu da gönderilebilsin; mail önizleme ekranı gelsin.
- **Alıcı önerisi:** Kime/CC kutusuna ad ya da adres parçası (≥2 harf) yazınca Özlük kadrosundaki (aktif, e-postalı) kişiler önerilir; tıklayınca adres kutuya eklenir. SQL 072 `sp_personel_eposta_ara` (yalnız Yönetici, en çok 15), köprü `personelEpostaAra`.
- **İçerik seçimi:** "Haftalık tablo" (kişi × gün, görsel) ve/veya "Haftanın görev listesi" (her talep bir satır: talep no, ana proje/faaliyet, yerleşke, günler, saat, sorumlu, görevli personel; ekrandaki süzgeçlerle). Köprü `matrisEposta`/`matrisEpostaOnizle` `icerik` (`tablo`, `gorev`, `tablo,gorev`) alır.
- **Önizleme:** formdaki `👁 Önizleme` gönderilecek e-postayı (konu, kime, cc, tablo) iframe içinde gösterir; hiçbir şey göndermez; "Düzenle" ya da "Gönder". Köprü `matrisEpostaOnizle`.
- Test: `MatrisPostaGorselTests` (görev listesi), SQL `Dilim97Tests`, UI senaryo `eposta_alici_onizleme`. SQL 072 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 96 – E-posta tablosu Haftalık Özet görünümünde (2026-12-16) — dal `dilim-96-eposta-tablo` (doğrudan `main`)
- İstek (Murat): e-postadaki tablo Haftalık Özet ekranındaki gibi görsel ve yapısal olsun.
- Yeni `MatrisPosta.Gorsel`: her kişi bir satır, PZT…PAZ sütunları (tarihli); hücrelerde renkli kartlar — görev (ana proje, faaliyet, 📍 yerleşke, 🕒 saat, talep no, 👤 sorumlu + GSM), izin, rapor, ● müsait, tatil (Akademik Takvim); ÖÖ/ÖS ayrı kartlar, hafta sonu açık mor zemin; alt lejant. Outlook uyumlu (iç içe tablo + bgcolor + satır içi stil).
- Kullanıldığı yerler: Haftalık Özet › E-postayla gönder, Yazdır/PDF (`matrisHtml`) ve toplu haftalık özet e-postası (`HaftalikOzetService`). Excel çıktısı değişmedi. Eski `MatrisPosta.Html` yerinde (testler için).
- Yazdır: A4 yatayda sığması için %80 yakınlaştırma.
- Test: `MatrisPostaGorselTests`. Outlook'ta gerçek görünüm sunucu/Outlook gelmeden görülmedi.
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın Outlook'ta görsel kontrolü.
### Dilim 95 – Haftalık özet e-postası: hafta seçimi + Haftalık Özet ekranında düğme (2026-12-16) — dal `dilim-95-ozet-hafta-sec` (doğrudan `main`)
- İstek (Murat): "Haftalık özet e-postası" düğmesi Haftalık Özet ekranında da olsun; bilgilendirme bu hafta ya da önümüzdeki hafta için istendiğinde gönderilebilsin (önümüzdeki haftanın atamaları tamamlandı, şimdiden bildirilmek isteniyor).
- Haftalık Özet ekranına `📅 Haftalık özet e-postası…` düğmesi (`#mp-haftalik`, yalnız Yönetici); pencere ekranda seçili haftayı varsayılan alır (bu/önümüzdeki hafta ise). E-posta sayfasındaki düğme aynı pencereyi açar (`haftalikPencere`).
- Pencerede **Hafta** seçimi (`#hz-hafta`: Bu hafta / Önümüzdeki hafta); "Alıcıları göster" ve "Şimdi gönder" seçilen haftaya uygulanır; onay kutusu haftayı yazar.
- Köprü: `haftalikOzetOnizle` ve `haftalikOzetGonder` isteğe bağlı `hafta` (yyyy-MM-dd) alır; sunucu tarafında (C#) yalnız bu hafta/önümüzdeki hafta kabul edilir (`HaftalikOzetService.HaftaDogrula`). SQL değişikliği yok (plan yordamı zaten hafta alıyordu); gönderim kaydı hafta bazlı olduğundan aynı hafta için tekrar gitmez.
- Otomatik Pazartesi gönderimi değişmedi (cari hafta).
- Test: `HaftalikOzetHaftaTests` (birim), UI senaryo `ozet_hafta_sec`.
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 92 – Rozet/liste güncelliği: hafif nabız yoklaması + yazma sonrası anında rozet (2026-12-16) — dal `dilim-92-nabiz-rozet` (doğrudan `main`)
- İstek (Murat): kendi işleminden sonra üst rozetler geç güncelleniyordu; başkasının işlemi 30 sn gecikmeyle görünüyordu. Sunucuya yük bindirmeden ikisi de çözülsün.
- Yazma komutu başarılı olunca (okuma komutları hariç) rozetler/KPI 500 ms birleştirmeyle anında yenilenir (`Kopru.kanca.yazildi` → `S.yazildi`); nabız taban değeri de güncellenir (çifte yenileme yok).
- SQL 069 `sp_nabiz`: yalnız 4 sayı döner (islem_log son id, kişinin son bildirim id'si, okunmamış bildirim sayısı, giden posta özeti). Köprü `nabiz`.
- Arayüz: 30 sn'lik tam yenileme yerine ~10 sn nabız. Değer değişmediyse hiçbir şey yenilenmez; değiştiyse rozetler + yalnız açık sayfa yenilenir (pencere/alan doluysa sayfa yenilemesi bekler, rozetler yine güncellenir). Güvenlik ağı: 5 dk'da bir tam yenileme. Gizli pencerede durur. Yetki/kimlik denetimi ~30 sn'de bir.
- Posta izleyici: 5 sn'de bir tam liste çekmez; yalnız gönderim sürerken ya da nabızdaki posta işaretçisi değişince çeker.
- Bilerek yapılmadı: liste satırı/rozetin sunucu yanıtından önce iyimser güncellenmesi (çakışma/ret/yetki kararı sunucuda).
- Test: SQL `Dilim92Tests`; UI senaryo `nabiz_rozet`. SQL 069 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — SQL/köprü/arayüz/test/belge; yapılacak — CI, Murat'ın sınaması.
### Dilim 94 – İptal nedeni Kapalı listesinde (2026-12-16) — dal `dilim-93-revize-eposta` (Dilim 93 ile aynı PR)
- Hata (Murat): Kapalı listesinde iptal edilen görevin iptal nedeni görünmüyordu. Neden: `sp_talep_iptal` nedeni yalnız bildirim/günlüğe yazıyordu, `talepler.ret_nedeni` boştu.
- SQL 071: iptal nedeni `ret_nedeni`'ne yazılır; eski iptaller `islem_log`'dan tamamlanır. Arayüz: iptalde "İptal nedeni:" etiketi.
- Test: `Dilim93Tests.Iptal_nedeni_talepte_saklanir`.

### Dilim 93 – Revize e-postalarında istenen değişiklikler (2026-12-16) — dal `dilim-93-revize-eposta` (doğrudan `main`)
- İstek (Murat): revize talebi maillerinde revize istenen bilgiler de yazsın.
- SQL 070: yeni şablon değişkeni `{revize_ozeti}` (revize kodu, neden, görev metni, nitelik, saat, yeni proje sorumlusu, gün planı, ret gerekçesi — yalnız dolu olanlar). `sp_eposta_uret` = 064 gövdesi + özet. Olay 10 (revize talebi) ve 11 (revize sonucu) şablonlarına satır eklenir; özelleştirilmiş gövdeye de eklenir.
- Arayüz: E-posta şablonu değişken listesine "Revize özeti" ve örnek değer.
- Test: SQL `Dilim93Tests`. SQL 070 sunucuda sınanmadı (CI sql-test sınar). **Not:** SQL 069 (Dilim 92, PR #97) önce birleştirilmeli.
- **Oturum devir notu**: yapıldı — SQL/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 91 – Geçmiş güne düşen rapor: otomatik "Atanamadı" (2026-12-15) — dal `dilim-91-rapor-gecmis-atanamadi` (Dilim 90 üzerine)
- İstek (Murat): 9.12.2026 için rapor geldi; görev geçmişte tamamlanmış, personel rahatsızlandığı için gelememiş. "İkame gerekli" deniyor ama ikame taleplerine düşmüyor. Böyle durumda görev otomatik **Atanamadı** listesine "Personel sağlık raporu iletildi" açıklamasıyla gitsin.
- Neden: ikame listesi yalnız bugün ve sonrasını kapsıyor; rapor onayı bildirimi ise geçmiş günleri de "İkame gerekli" diye sayıyordu.
- SQL 068: `sp_rapor_gecmis_isle` (iç yordam). Rapor onaylanınca (ya da yönetici doğrudan aktif rapor girince) rapor aralığındaki geçmiş günlerin atamaları `CIKARILDI` ("Sağlık raporu iletildi: RPR-…") olur, gün `talep_gun_atanamadi`'ya "Personel sağlık raporu iletildi (RPR-…)" nedeniyle yazılır, `RAPOR_GECMIS_ATANAMADI` log düşer. Bildirimdeki "ikame gerekli" sayısı yalnız bugün/gelecek günleri sayar. Mevcut onaylı raporlar için geriye dönük bir kerelik işleme de 068'de (9.12 kaydı dahil). Talep durumu değişmez.
- Test: SQL `Dilim91_…` (Dilim55Tests). SQL 068 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — SQL/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 90 – İzin/rapor tarihleri, rapor onayı sayacı, yönetici bildirimi (2026-12-15) — dal `dilim-90-tarih-rapor-bildirim` (Dilim 89 üzerine)
- Hata (Murat, ekran görüntüsü): İzin/Rapor arşivinde tarihler `09T00:00:00.12.2026`, süre "NaN gün" görünüyordu. Neden: `DATE` sütunları (rapor listesi) arayüze `2026-12-09T00:00:00` olarak gidiyordu. Düzeltme: `SqlService` tüm `date` sütunlarını `yyyy-MM-dd` metni verir; arayüz tarih yardımcıları da ilk 10 karakteri alır.
- Hata: bekleyen rapor onayı "İzin Onayları (0)" sayacında yoktu (rozet yalnız Sağlık raporları sekmesinde 1). Chip artık **İzin / Rapor Onayları** ve izin + rapor bekleyenlerin toplamını gösterir.
- Hata: rapor onayı yöneticinin bildirimlerine düşmüyordu. Neden: `fn_yonetici_sicilleri` yalnız istisna kaydında `sicil_no` dolu olanları veriyordu; yönetici yetkisi yalnız Windows hesabıyla verilen kişiye IZIN_TALEP/RAPOR_ONAY_BEKLIYOR bildirimi ve e-postası yazılmıyordu. SQL 067: sicil boşsa hesap, kadro `kullanici_adi` ile eşleştirilir (`fn_ben_sicil` kuralı). Önceden kaçan bildirimler geriye dönük oluşmaz.
- Test: SQL `Dilim90_…` (Dilim55Tests); UI `bekleyen_talepler` yeni etiketle. SQL 067 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI (tüm iş akışları), Murat'ın sınaması.

### Dilim 89 – Yeniden aç, muaf rozeti, e-posta eksik raporu (2026-12-15) — dal `dilim-89-oneriler-3` (Dilim 88 üzerine)
- **Atanamadı görevi yeniden aç**: Kapalı listede ATANAMADI görevde "↩ Yeniden aç" (neden ≥3 karakter, onay); görev ONAY_BEKLIYOR'a döner, atanamadı günü kayıtları silinir, geçmiş `islem_log`'da (`TALEP_YENIDEN_AC`) kalır. SQL 066 `sp_talep_yeniden_ac`, köprü `talepYenidenAc`.
- **Muaf rozeti**: Kullanıcı Yetki'de e-posta bilgilendirmesi almayan kişinin yanında "✉ yok".
- **E-posta eksik raporu**: Ayarlar › E-posta'da, adresi boş olup 14 gün içinde görevi olan / açık görev sorumlusu / Merkez Yönetici kişiler kartı (yoksa görünmez). SQL 066 `sp_eposta_eksik_kisiler`, köprü `epostaEksikListe`.
- Test: SQL `Dilim89_…` (Dilim65Tests), UI `yeniden_ac_eposta_eksik`. SQL 066 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI (tüm iş akışları bitene kadar), Murat'ın sınaması.

### Dilim 88 – "Atanamadı" her göreve uygulanabilir: ATANAMADI durumu (2026-12-14) — dal `dilim-88-atanamadi-her-gorev`
- Hata/istek (Murat): standarda uyan bir görevin tüm günleri için personel bulunamıyorsa "Reddet ya da geri çekin" uyarısı çıkıyordu; Atanamadı bu görevlerde de yapılabilmeli; Reddet/Geri çek yalnız standarda uymayan hatalı görevler için kalmalı.
- SQL 065: `talepler.durum`'a yeni **ATANAMADI** değeri (CK genişletildi). `sp_gun_atanamadi_coklu`: tüm günler işaretlenince talep reddedilmez; durum ATANAMADI olur, günler `talep_gun_atanamadi`'ya yazılır, talep sahibine mevcut "personel atanamadı" bildirimi/e-postası gider. `sp_gun_atanamadi` (tek gün) çoklu yordama devreder. `sp_talep_sil` ATANAMADI görevi de siler.
- Arayüz: durum etiketi "Atanamadı", Kapalı listesi/silme kapsamında; form açıklaması güncellendi.
- Test: SQL `Dilim65Tests` (son gün → ATANAMADI) güncellendi; UI atanamadı senaryoları geçer. SQL 065 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — SQL/UI/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 87 – Haftalık özet e-postası ayarı E-posta sayfasına taşındı (2026-12-14) — dal `dilim-87-ozet-eposta-tasi`
- İstek (Murat): haftalık özet e-postası Sistem'deydi; bir düğmeye bağlanıp e-posta bölümüne taşınsın.
- Ayarlar › Sistem'den kaldırıldı; **Ayarlar › E-posta** sayfasında "📅 Haftalık özet e-postası…" düğmesi (`#hz-ac`) aynı kartı pencerede açar (ayar, ek kişi, önizleme, Şimdi gönder, geçmiş). İşlev/SQL aynı, yalnız yer değişti.
- Test: UI `haftalik_ozet` yeni yolu kullanır. Kılavuz ve görüntü 34 güncellendi.
- **Oturum devir notu**: yapıldı — taşıma+test+belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 86 – Eksik Kadro: 5 gün + kartta doğrudan liste (2026-12-14) — dal `dilim-86-eksik-kadro`
- İstek (Murat): süre 5 gün olsun; karta basınca kadrosu eksik görevler gelsin (listeden aratmak gerekmesin).
- Ana ekran "Eksik Kadro" kartı artık önümüzdeki **5** günü tarar. Karta basınca Bekleyen Talepler yalnız kadrosu eksik görevleri gösterir; üstte "Kadrosu eksik görevler" bandı ve **Süzgeci kaldır** düğmesi; bir sekmeye geçince süzgeç kalkar. SQL değişikliği yok (yordam 0–30 gün kabul eder).
- Test: UI `eksik_kadro_liste`.
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 85 – Erken bitiş nedeni kutusu (2026-12-14) — dal `dilim-85-erken-bitis-neden`
- Hata (Murat): Görevi Yönet › Süre & Gün Planı › Erken bitir'de atanmış kişi varken "Erken bitiş nedeni en az 3 karakter olmalı" uyarısı çıkıyor ama yazılacak alan yok (neden kutusu sayfanın altındaki revize çubuğundaydı, bu formdan görünmüyordu).
- Düzeltme: forma **Erken bitiş nedeni** kutusu eklendi; atanmış kişi varken boş/3 karakterden kısaysa sunucuya gitmeden uyarı verir. SQL değişikliği yok.
- Test: UI `erken_bitis_neden` (kutu var, nedensiz çağrı gitmez, nedenle `talepErkenBitir` neden taşır).
- **Oturum devir notu**: yapıldı — düzeltme+test+belge; yapılacak — CI, Murat'ın sınaması.

### Dilim 84 – E-posta almayacak kişiler (müdür/direktör muafiyeti) (2026-12-13) — dal `dilim-84-eposta-muaf`
- İstek (Murat): Yönetici statüsünde olup mail gitmemesi gereken kişiler (müdür, direktör) Kullanıcı Yetki alanından ayarlansın.
- Kullanıcı Yetki sayfasının altına **✉ E-posta bilgilendirmesi almayacak kişiler** kartı: kişi ara-ekle, ✕ ile çıkar, Kaydet (onay kutusu). Rolden bağımsız (Yönetici, Sorumlu, Saha, bölümden gelen yetki — hepsi için çalışır); yetki ve uygulama içi bildirimler aynen sürer.
- Sunucu tarafı: muaf kişiye olay e-postası (kuyruk), bilgi (CC), ek alıcı kuralı ve otomatik haftalık özet üretilmez. SQL 064: `gorev.eposta_muaf`, `sp_eposta_muaf_listele/kaydet` (yalnız Yönetici, `EPOSTA_MUAF` log), `sp_eposta_uret` ve `sp_haftalik_ozet_plan` muaf süzgeciyle yeniden tanımlı (051/063 gövdeleri + süzgeç). Köprü `epostaMuafListe/epostaMuafKaydet`.
- Not: ekrandan elle yazılan ✉ (Haftalık Özet e-postayla gönder) muafiyete bakmaz; gönderen kişi adresi kendisi seçer.
- Test: SQL `Dilim84_eposta_muaf_…`; UI `eposta_muaf`. SQL 064 sunucuda sınanmadı (CI sql-test sınar).
- **Oturum devir notu**: yapıldı — kod/test/belge; yapılacak — CI sonucu, Murat'ın sınaması.

### Dilim 83 – Pazartesi sabahı otomatik haftalık özet e-postası (2026-12-13) — dal `dilim-82-oneriler-2` (Dilim 82 ile aynı PR)
- İstek (Murat): otomatik gönderim yalnız PAZARTESİ sabahı, talep yapan proje sorumlularına ve saha personeline, ek olarak Murat'ın belirlediği kişilere.
- Alıcılar: **Sorumlu** = o hafta günü olan görevi (ONAY_BEKLIYOR/KISMEN/TAMAMEN) bulunan Proje Sorumlusu → sorumlu olduğu görevlerdeki kişiler + kendisi; **Saha** = o hafta aktif ataması olan kişi → yalnız kendi satırı; **Ek** = Yönetici'nin seçtiği kişiler → tüm tablo. Kişi başı tek posta (öncelik Ek > Sorumlu > Saha). E-postası olmayan/pasif kişi "ATLANDI" olarak kaydedilir.
- Zamanlama: uygulama içi 5 dk'lık denetim (yalnız Yönetici'nin makinesinde etkin; diğerlerinde sunucu yetki hatası verir, bağlantı değişene dek sorulmaz). Ayar açık + Pazartesi + saat gelmişse gönderir; "telafi" açıksa Salı/Çarşamba ilk açılışta. Aynı hafta için kişi başı kayıt tutulur (tekrar gitmez); HATA olanlar otomatik tekrar denenmez, "Şimdi gönder" ile denenir. Outlook kalıcı hata verirse tur durur.
- Ayarlar › Sistem › **Haftalık özet e-postası**: açık/kapalı, saat, sorumlu/saha/ek/telafi tikleri, ek kişi seçimi, "Bu haftanın alıcılarını göster", "Şimdi gönder (bu hafta)", son gönderimler.
- SQL 063: `haftalik_ozet_ek_alici`, `haftalik_ozet_gonderim`, 6 `HAFTALIK_OZET_*` ayar; 7 yordam (yalnız Yönetici). İçerik `sp_matris_hafta` çıktısından süzülür; `dbo` okunmaz. Köprü: `haftalikOzetAyar/AyarKaydet/EkListe/EkKaydet/Gecmis/Onizle/Gonder`; `HaftalikOzetService`, `MainForm` zamanlayıcı.
- Not: gönderen Yönetici'nin Outlook hesabıdır; Yönetici o sabah uygulamayı açmazsa özet gitmez (telafi günlerinde gider). Uygulama kapalıyken gönderim için sunucu tarafı (SQL Agent/Database Mail) ayrı iştir.
- Test: SQL `Dilim83_haftalik_ozet_…` (taklit gönderici); UI `haftalik_ozet`. SQL 061–063 sunucuda sınanmadı; gerçek Outlook/zamanlayıcı sınanmadı.
- **Oturum devir notu**: yapıldı — Dilim 82 ve 83 kod/test/belge; yapılacak — CI sonucu, Murat'ın sahada sınaması.

### Dilim 82 – Kayıtlı adres listeleri, yazdır/PDF, ikame geri alma, toplu çıkarma, kılavuz görüntüleri (2026-12-13) — dal `dilim-82-oneriler-2`
- İstek (Murat): öneri 2, 3, 4, 5 (6 hariç).
- **Kayıtlı adres listeleri (2)**: Haftalık Özet › ✉ E-postayla gönder formunda kişiye özel liste seç / adla kaydet / sil; seçilen liste Kime'ye eklenir. SQL 062 `gorev.adres_listesi` + 3 yordam (sahip = `ORIGINAL_LOGIN()`; en çok 50 liste); köprü `adresListeleri/adresListeKaydet/adresListeSil`.
- **Yazdır / PDF (3)**: Haftalık Özet'te **🖨 Yazdır / PDF**; e-postadakiyle aynı tablo (`matrisHtml`) yalnız yazdırma görünümünde gösterilir, A4 yatay; yazdır penceresinde "PDF olarak kaydet". Olay `MATRIS_YAZDIR`.
- **İkame geri alma (4)**: denetim günlüğünde "İkame:" satırında **↩ İkameyi geri al**; SQL 061 `sp_ikame_geri_al` (yerine atanan çıkar, eski kişi AKTIF; çakışma/izin/rapor kontrolü; bildirim yok); köprü `ikameGeriAl`.
- **Toplu çıkarma (4)**: Bekleyen Talepler toplu çubuğuna **➖ Seçililerden personel çıkar…** (kişi + neden; her görev için `atamaCikar`, sorunlular listelenir).
- **Kılavuz görüntüleri (5)**: toplu işlem, kişi takvimi, geri alma, e-posta formu için 4 yeni görüntü; betik yeni arayüze uyarlıydı (Dilim 81 sonrası).
- Test: UI `matris_eposta` (liste+yazdır), `toplu_islem` (çıkarma), `ikame_geri_al`; SQL `Dilim82_ikame_geri_alma_ve_adres_listeleri`. SQL 061–062 sunucuda sınanmadı (CI sql-test sınar). Gerçek yazdırma/Outlook sınanmadı.
- **Oturum devir notu**: yapıldı — yukarıdakilerin hepsi; yapılacak — Dilim 83 (Pazartesi otomatik haftalık özet).

### Dilim 81 – Haftalık Özet tablosunu e-postayla gönderme (2026-12-13) — dal `dilim-81-matris-eposta`
- İstek (Murat): Haftalık Özet ekranındaki tablo aynı şekilde e-postayla aktarılabilsin.
- Haftalık Özet üst çubuğunda **✉ E-postayla gönder**: kime / CC / konu / not; ekrandaki hafta ve süzgeçler (bölüm, ana proje, yerleşke, görevli/müsait/saha) aynı tablo biçiminde (personel × 7 gün, görev mavi · izin turuncu · rapor kırmızı · boş gri) HTML olarak gider. Onay kutusu çıkar (veri kurum dışına çıkabilir).
- Köprü `matrisEposta`; gönderen işlemi yapanın kendi Outlook hesabıdır (kuyruk kullanılmaz, anında gider; Outlook yoksa/yetki uyuşmazsa hata gösterilir). Yetki `matrisHafta` ile aynı (sunucu kapsamı süzer). Denetim olayı `DISA_AKTARIM / MATRIS_EPOSTA`. En çok 30 adres; adres doğrulanır.
- Yeni: `Services/MatrisPosta.cs` (HTML + adres doğrulama), `OutlookGonderici.GonderHtmlAsync`, `MatrisCommands.TabloAlAsync` (Excel ile ortak). SQL değişikliği YOK.
- Test: birim `MatrisPostaTests`; UI `matris_eposta`. Gerçek Outlook'ta gönderim sınanmadı (Murat sahada sınar).

### Dilim 80 – Öneri paketi: eksik kadro uyarısı, çıkarma geri alma, kişi takvimi, güncelleme yolu, veri bekletme, hafta sonu kuralı (2026-12-12) — dal `dilim-80-oneriler`
- İstek (Murat): öneri listesindeki 2–9 numaralı maddeler (1. haftalık özet e-postası kapsamlı çalışma olarak BEKLETİLDİ).
- **Eksik kadro uyarısı (2)**: başlamasına ≤3 gün kalıp kadrosu eksik görev varsa Yönetici ana ekranda "Eksik Kadro" kartı (üstüne gelince ilk 5 görev); tıklayınca Bekleyen Talepler. SQL 056 `sp_eksik_kontenjan_uyari`, köprü `eksikKontenjan`.
- **Kişi takvimi (4)**: Görevi Yönet › Personel kartlarında "📅 Takvim": aylık ızgara; görev, onaylı izin, rapor; çakışan gün kırmızı çerçeve; ay ileri/geri. SQL 059 `sp_personel_takvim`, köprü `personelTakvim` (yalnız Yönetici).
- **Güncelleme yolu (5)**: Ayarlar › Sistem'de "Güncelleme yolu" (paylaşım yolu/adres). Asgari sürümün altındaki exe'nin hata mesajı "Yeni sürümü şuradan alın: …" der. SQL 060 (`sp_surum_bilgi` + `guncelleme_yolu`, ayar yordamlarına anahtar).
- **Veri bekletme (6)**: Ayarlar › Sistem › Veri bekletme: N aydan eski gönderilmiş/atlanmış e-posta kuyruğu satırlarını Say → Sil (onay kutusu). **İşlem günlüğü (`islem_log`) bilinçli olarak silinmez/arşivlenmez**: değişmezlik (INSTEAD OF tetikleyici) denetim güvencesidir. SQL 058 `sp_eski_kayit_temizle`, köprü `eskiKayitTemizle`.
- **Çıkarmayı geri alma (7)**: Tam denetim günlüğünde "Görevden çıkarma" satırında "↩ Geri al": kayıtlar yeniden aktif olur (yalnız bugün ve sonrası günler; çakışan görev/izin/rapor ya da dolu kontenjan varsa reddedilir; ikame sonrası önce yeni kişi çıkarılmalı); bildirim/e-posta gönderilmez; günlüğe `ATAMA_CIKARMA_GERI_AL` yazılır. SQL 057 `sp_atama_cikarma_geri_al` (+ `sp_talep_denetim` sicil/zamanHam), köprü `atamaCikarmaGeriAl`. Ayrı bir "ikameyi geri al" yoktur.
- **Hafta sonu kuralı (8)**: atama ufku kesintisiz görev istisnasında yalnız Cumartesi/Pazar ile bölünmüş görev (Cuma + Pazartesi) kesintisiz sayılır. SQL 055 (`sp_atama_onayla` 049 gövdesi + `@hs`).
- **Toplu işlem (3)**: Bekleyen Talepler’de (yalnız Yönetici) görev kartlarında seçim kutusu; “Seçililere personel ata…” ve “Seçilileri iptal et…” tek onayla çalışır, görev başına sonuç listelenir.
- **Kılavuz görüntüleri (9)**: `tools/kilavuz/ekran_goruntusu.py` yeni arayüze uyarlandı (Ayarlar sekmeleri `.ayar-kok`, Bekleyen Talepler adı, Görevi Yönet sekmeleri, açık pencere kapatma); 37 görüntü yenilendi, docx yeniden üretildi.
- Test: UI `oneriler_dilim80`; birim `SurumTests.Eski_uygulama_mesajinda…`; SQL `Dilim80_eksik_kontenjan_geri_al_takvim_ve_temizlik`, `Dilim80_hafta_sonu_boslugu…` (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — 2,4,5,6,7,8 (SQL/C#/UI/test). Tamamlandı — 3, 9, belgeler, CI, PR #84.

### Dilim 79 – Sistem ayarları, e-posta hata kartı, denetim süzgeci, kadro eşitleme onayı (2026-12-12) — dal `dilim-79-ayarlar-gunluk`
- İstek (Murat): öneri listesinden 3, 4, 5, 7, 8 uygulansın.
- **Sistem ayarları** (Ayarlar › Sistem, yalnız Yönetici): Asgari uygulama sürümü ve Atama ufku (gün) kutuları; kaydetmeden önce onay kutusu. SQL 054 `sp_sistem_ayar_listele/kaydet` (yalnız bu iki anahtar; ufuk 1–365, sürüm biçimi 1.2.3; `islem_log` SISTEM_AYAR). Asgari sürüm, çalışan exe sürümünden büyük girilemez (kendi kendini kilitleme koruması; C# `SistemAyarService.KendiniKilitler`). Köprü: `sistemAyarListe`, `sistemAyarKaydet`.
- **Kadro eşitleme** artık Özet Onay Kutusu'ndan geçer. Onay kutusunda e-posta tiki yalnız e-posta üretebilecek işlemlerde görünür (TANIM `eposta:false` ile gizlenir: kadro eşitleme, sistem ayarı).
- **E-posta hata kartı**: Yönetici ana ekranında, herhangi bir göndericinin gönderilemeyen e-postası varsa kırmızı "E-posta Hatası" kartı; tıklayınca Ayarlar › E-posta açılır (mevcut posta izleme yalnız kişinin kendi postasını izliyordu).
- **Görev denetim günlüğü**: işlem türü süzgeci, kullanıcı/ayrıntı arama ve CSV indirme (Dilim 77 tablosuna).
- Test: UI `sistem_ayar_gunluk`; birim `SistemAyarTests`; SQL `Dilim79_sistem_ayari_…` (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — SQL/C#/UI/test/belge. Yapılacak — CI, PR, Murat sınaması.

### Dilim 78 – Proje havuzu işlem günlüğü paneli boş geliyordu (2026-12-11) — dal `dilim-68-onay-kutusu`
- Neden: panel `logListe`'yi `q='proje_havuzu'` ile çağırıyor, ama `sp_log_listele` aramayı yalnız kullanıcı/ayrıntı/nesne_id/ad alanlarında yapıyordu; `nesne` sütununda aramıyordu → hiç satır dönmüyordu. (Yönetici olmayanda yordam yetki hatası verir; panel boş görünür — beklenen.)
- Düzeltme: SQL 053 — `sp_log_listele` arama `nesne` adında da bakar. Test: `Islem_gunlugu_…` içine nesne adı araması eklendi (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — SQL/test/belge. Yapılacak — CI, Murat sınaması.

### Dilim 77 – Tek günlük ikame + görev bazlı tam denetim günlüğü (2026-12-11) — dal `dilim-68-onay-kutusu`
- İstek (Murat): prototipte olup eklenmeyen iki özelliğin tamamlanması.
- **Tek günlük ikame**: Personel sekmesinde gün satırındaki "İkame…" artık varsayılan olarak "yalnız bu gün" işaretli açılır; işaret kalkarsa eskisi gibi bu günden itibaren. `sp_atama_ikame` (SQL 052) `@sadece_gun` alır; köprü `atamaIkame` `gun?`. Onay kutusu "Kapsam: Yalnız GG.AA.YYYY" gösterir. "Tüm günlerde ikame" aynen.
- **Tam denetim günlüğü**: Geçmiş & Onaylar'da (yalnız Yönetici) "🗂 Tam denetim günlüğü" tablosu: atama, çıkarma, ikame, revize, devir, iptal, erken bitiş kayıtları. Yeni yordam `sp_talep_denetim` (yalnız Yönetici), köprü `talepDenetim`.
- Hata yakalandı/düzeltildi: tek gün tiki kişi seçilince yeniden çizimde sıfırlanıyordu (durum st.ikame.tek'te tutuluyor).
- Test: UI `ikame_tek_gun`; SQL `Dilim77_tek_gunluk_ikame_…` (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — SQL/C#/UI/test/belge. Yapılacak — CI, Murat sınaması.

### Dilim 76 – Onay kutusunda "Bilgilendirme e-postası gönder" tiki (2026-12-11) — dal `dilim-68-onay-kutusu`
- İstek (Murat): karmaşık süreç değişikliklerinde çok sayıda bilgilendirme e-postası karışıklık yaratıyor; Yönetici işlemi e-posta atmadan yapabilsin.
- Özet Onay Kutusu'nda (yalnız Yönetici görünümü) **varsayılan işaretli** "Bilgilendirme e-postası gönder" tiki. Kaldırılırsa işlem yapılır, e-posta üretilmez/gönderilmez; uygulama içi bildirimler ve işlem günlüğü aynen sürer.
- Teknik: arayüz komuta `epostaYok:true` ekler; köprü bunu o isteğin yordam çağrılarında oturum bağlamı bayrağına (`eposta_sus`) çevirir (`SqlService.EpostaSus`); `sp_eposta_uret` (SQL 051 = 050 gövdesi + bayrak) bayrak açık ve çağıran Yönetici ise çıkar. Yönetici olmayanda bayrak yok sayılır (zorunlu olaylar dahil susturulabilir; bilinçli karar).
- Test: UI `onay_eposta_tik`; SQL `Dilim76_yonetici_epostayi_susturunca_…` (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — SQL/C#/UI/test/belge. Yapılacak — CI, Murat sınaması.

### Dilim 75 – Görevi Yönet yeni arayüz (Murat'ın tasarım prototipi) (2026-12-11) — dal `dilim-68-onay-kutusu`
- İstek: "Görevi Yönet" prototipinin (gorevi_yonet_tam_prototip.html) uygulamaya aktarılması.
- **Görev Bilgileri**: proje yolu + yerleşke + görev açıklaması + saha notu tek kartta; "N alan değiştirildi" rozeti; tek kayıt (proje değişimi `talepProjeDegistir`, metin/nitelik `revizeIste`).
- **Süre & Gün Planı**: 4 KPI kartı; araç çubuğu (Süre uzat / Erken bitir / Ara gün ekle / Tarihe taşı / Mesai saati) ve çekmeceler; gün matrisi (TAM·ÖÖ·ÖS segmenti, kişi +/−, doluluk çubuğu, ekip rozetleri, günü çıkar, çoklu seçim + toplu dilim); tek kayıt çubuğu ("Süre planını doğrudan uygula" / "onaya gönder").
- **Personel**: kişi bazlı kartlar (gün, adam-gün, tüm günlerde ikame, görevden çıkar = `atamaCikar` tarihsiz), gün bazlı kadro tablosu (İkame… / Çıkar / + Personel ata), eksik kontenjan bandı (Personel ata / Kalan eksikleri atanamadı bildir).
- **Devir & İptal**: iki kolon (sorumlu devri — Yönetici doğrudan, Sorumlu onaya düşer; kırmızı tehlike kartı). Erken bitirme Süre sekmesine taşındı.
- **Geçmiş & Onaylar**: Eski → Yeni fark kartları (Onayla / Reddet / Geri çek) + zaman tüneli (revize ve sorumlu devri kayıtları).
- Sunucu tarafı değişmedi; prototipteki "tek günlük ikame" ve görev bazlı tam denetim günlüğü sunucuda karşılığı olmadığından eklenmedi (ikame: seçilen günden itibaren; zaman tüneli: revize + devir).
- Test: UI `yonet_personel_kartlari` + güncellenen `revize_korunur`, `revize_gun_atla`, `gorev_tasi`, `atanan_sirala_vazgec`.
- Dilim 75 eki: Personel sekmesinde gün satırında "+ Personel ata" yanına **⚠ Atanamadı** düğmesi (o gün seçili atanamadı formunu açar).
- Oturum devir notu: yapıldı — UI/test/belge. Yapılacak — CI, Murat sınaması; kılavuz ekran görüntüleri yenilenmedi (metin güncellendi).

### Dilim 74 – Revizede gün atlayarak plan (Pzt-Sal-Cum) (2026-12-10) — dal `dilim-68-onay-kutusu`
- Hata (Murat): Ahmet Çar-Per A projesinde, Pzt B projesinde; B için Pzt-Sal-Cum revize istenemiyordu.
- Neden: revize formu yalnız "Yeni son tarih" (kesintisiz uzat/kısalt) ve "taşı" sunuyordu; tek tek gün ekleyip çıkarma yoktu. Sunucu (`sp_revize_iste/uygula`) gün listesini zaten kesintisiz olmak zorunda tutmuyordu.
- Çözüm (arayüz): Süre & Gün Planı'nda her günün yanında **Günü çıkar** (atanmış kişi varsa kapalı, en az 1 gün kalır) ve **Gün ekle** (tarih + dilim). Eklenen günlere görevdeki kişiler uygunsa otomatik atanır; izin/rapor/başka görev çakışması olan atlanır (mevcut davranış).
- Test: UI `revize_gun_atla`; SQL `Dilim74_gun_atlayan_revize_…` (CI; sunucuda sınanmadı).
- Oturum devir notu: yapıldı — UI/test/belge. Yapılacak — CI, Murat sınaması.

### Dilim 73 – Görevi Yönet'ten boş kontenjana doğrudan personel atama (2026-12-10) — dal `dilim-68-onay-kutusu`
- Eksik (Murat): 2 personel istenen görevde biri atanıp diğeri revizeye düşünce, revize kaydından ikinci personel atanamıyordu; görev "Atanan görevler"de aranıp oradan atama yapılıyordu.
- Çözüm (yalnız arayüz; sunucu kuralı değişmedi, atama KISMEN_ATANDI/ONAY_BEKLIYOR'da zaten serbest): Görevi Yönet'in her sekmesinde, istenen > atanan ise "👥 Henüz atanmamış N kişi-gün kontenjan var" bandı + **Personel ata…**; Süre & Gün Planı tablosunda boş satırda **Personel ata…**. Atama paneli aynı ekranda açılır, bitince Görevi Yönet'e dönülür.
- Test: UI senaryosu `yonet_personel_ata`. Kabul: docs/KABUL-LISTESI.md.
- Oturum devir notu: yapıldı — UI/test/belge. Yapılacak — CI, Murat sınaması.

### Dilim 72 – E-posta ayarlarında Alıcı (Kime) ve CC doğrudan değiştirilebilir (2026-12-10) — dal `dilim-68-onay-kutusu`
- İstek (Murat): Ayarlar › E-posta tablosundaki Alıcı ve CC sütunlarını gerektiğinde ben değiştirebilmeliyim.
- SQL 050: `eposta_taslak.standart_alici`, `eposta_alici_kural` (CC tablosu gibi: YONETICILER/TALEP_SORUMLUSU/TALEP_ACAN/KISI), `sp_eposta_alici_listele/kaydet` (Yönetici; zorunlu olayda standart alıcı kapatılamaz; kapatınca en az bir ek alıcı), `sp_eposta_olay_listele` + `sp_eposta_uret` güncellendi. Köprü `epostaAliciKaydet`.
- Arayüz: tabloda her olay için "Alıcıyı değiştir" / "CC’yi değiştir" düğmeleri; detayda "Alıcılar (Kime)" ve "CC" bölümleri (tür kutuları + kişi arama), "Standart alıcıya da gönder" kutusu.
- Test: `Dilim72_ek_alici_…` (SQL, CI'da), UI senaryosu `eposta`. SQL sunucuda sınanmadı.
- Oturum devir notu: yapıldı — SQL/C#/UI/test/belge. Yapılacak — CI sonucu, Murat sınaması.

### Dilim 71 devam – Uygulama kısayolu postada tıklanmıyor (2026-12-10)
- Hata (Murat, ekran görüntüsü): postadaki "🔗 Görevlendirmeyi Görüntüle" düz yazı (tıklanmıyor, altı çizili/mavi değil). Bağlantı yalnız adres tanınırsa oluşur; tanınmayan/boş adreste sessizce yalnız işlem adı yazılıyordu.
- Düzeltme: `PostaBicim.Temizle/Href` yapıştırma biçimlerini tolere eder: Explorer "Yol olarak kopyala" tırnakları (" ' < >), `file:\\sunucu\…`, `//sunucu/…`; kayıtta da arındırılır (`EpostaService.KisayolKaydetAsync`). Ayarlar › E-posta › Uygulama kısayolu altında **önizleme**: geçerliyse "✔ Postada tıklanır bağlantı olarak gider: file:///…", tanınmıyor/boşsa "⚠ postada TIKLANIR BAĞLANTI ÇIKMAZ". `epostaKisayol(Kaydet)` artık `baglanti` döndürür. Senaryo `eposta_kisayol_onizleme`, PostaBicimTests.
- Not: postayı o bilgisayarın exe'si üretir; bağlantı için gönderen bilgisayarda güncel sürüm çalışmalıdır. Outlook, `.exe`'ye giden `file:///` bağlantılarında güvenlik uyarısı gösterebilir ya da engelleyebilir (kurum ilkesi); bu durumda `.lnk` kısayolu ya da klasör/`https://` adresi kullanın.

### Dilim 71 – Atama ufkuna kesintisiz görev istisnası (2026-12-10) — dal `dilim-68-onay-kutusu`
- İstek (Murat): 14 günlük ileri tarihli atama sınırı korunur; ancak başlangıcı pencerede olan ve ara vermeden devam eden görev bölünmesin (örn. 15–27 Aralık görevi 9 Aralık'ta atanırken 24–27 de atanabilsin). Boşluklu (parçalı) görevde pencere sonrası parçalar engellenmeye devam eder.
- `049_ufuk_istisna.sql`: `gorev.sp_atama_onayla` (017 gövdesi + istisna). Pencere sonu = bugün + `ATAMA_UFKU_GUN` (14). Sınırı aşan gün varsa talebin günleri denetlenir: günler takvimde bitişik değilse reddedilir ("görev kesintisiz değil"); kesintisiz ama ilk günü sınırın ötesindeyse reddedilir ("görevin başlangıcı sınırın dışında"); kesintisiz ve ilk günü pencere içindeyse sınırsız izin verilir. Ayar değeri (14) değişmedi.
- Not: kesintisizlik takvim günüyle ölçülür; hafta sonu boşluğu olan görev (Pzt–Cum, bir hafta atlayıp devam) "parçalı" sayılır. Test: `Dilim16Tests` (kesintisiz / parçalı / başlangıcı dışarıda), mevcut ufuk testi değişmedi. SQL sunucuda SINANMADI (CI sql-test sınar).

### Dilim 70 düzeltme – Onay kutusu hata yutuyordu; Yenile tam yenileme (2026-12-09)
- Hata (Murat, ekran görüntüsü): görev bitiminde 15'inden itibaren 13 günlük atama onaylanırken "Cannot read properties of null (reading 'atanan')". Neden (Dilim 68 hatası): Özet Onay Kutusunda komut sunucudan hata dönerse (ör. çakışma, doğrulama) kutu `null` ile kapanıyor, gerçek hata çağırana iletilmiyordu; atama ekranı `null.atanan` okuyup bozuk bir hata gösteriyor, **çakışma çözüm akışı da hiç açılmıyordu**. Düzeltme: hata artık kodu ve iletisiyle çağırana iletilir (`002c_onay.js`). Senaryo `onay_hata_iletilir` (düzeltme kaldırılınca kırılır). Sunucunun asıl reddi (ör. çakışma) şimdi gerçek mesajla/çakışma kutusuyla görünür.
- İstek (Murat): ⟳ Yenile tüm programı yenilesin, kısmi yenileme işlem kontrolünü engelliyor. Bekleyen Talepler'de Yenile sayfayı baştan kurar (önbellek, kimlik/yetki, sayaçlar, bildirimler, liste, revize/izin sekmeleri); açık alt görünüm/atama paneli de yenilenir; seçili sekme (Kapalı, Revize…) korunur. Diğer sayfalar (matris, analiz…) kendi tam yenilemesini çalıştırır, hafta/filtre konumu korunur. Açık onay kutusu varken Yenile çalışmaz. Senaryo `yenile_tam`.

### Dilim 69 düzeltme – Bağlantı formu taşması (2026-12-09)
- Hata (Murat, ekran görüntüsü): Bağlantıyı değiştir ekranında kutular kartın sağına taşıyor, kart parça parça görünüyor. Gerçek neden: "Bu bilgisayarın varsayılan bağlantısı" satırındaki uzun UNC yolu (`\\sstds\gruplar\…\Gorevlendirme.baglanti.json`) bölünemediği için grid sütunu kart genişliğinden (480 px) büyüyordu; tüm kutular birlikte taştı. Önceki "onay kutusu hizası" düzeltmesi asıl neden değildi.
- Düzeltme (`head.txt`): `.tam .kutu` tek sütun `minmax(0,1fr)`, çocuklar `min-width:0;max-width:100%`, `overflow-wrap:anywhere`. Senaryo `baglanti_tasma` (UNC yolla taşma denetimi; düzeltme kaldırılınca kırılır).

### Dilim 70 – Kapalı görevi kalıcı sil (2026-12-09) — dal `dilim-68-onay-kutusu`
- İstek (Murat): deneme aşamasında sahte verilerle açılan görevler analizi etkiliyor; Yönetici kapalı görevleri silebilsin.
- `048_talep_sil.sql`: `gorev.sp_talep_sil(@id = NULL)` Yönetici-only, `WITH EXECUTE AS OWNER`. Yalnız REDDEDILDI / GERI_CEKILDI / IPTAL silinir (açık görev silinmez); NULL → tüm kapalılar. Talebe bağlı gün, öneri, atama, bildirim, e-posta kuyruğu, revize, devir ve atanamadı kayıtları da gider; `islem_log`'a her görev için `TALEP_SIL` yazılır (denetim izi kalır). Yalnız `gorev.*`; `dbo`'ya dokunulmaz.
- Köprü: `talepSil` (`id` ya da `hepsi: true`), `RevizeService.SilAsync`. Arayüz: Bekleyen Talepler › Kapalı sekmesinde kartta "🗑 Kalıcı sil" ve üstte "🗑 Kapalıların tümünü sil"; her ikisi Özet Onay Kutusundan geçer ("geri alınamaz" uyarısı). Senaryo `talep_sil`, SQL testi `Dilim70Tests`.
- Not: tamamlanmış (tarihi geçmiş) atanmış görevler "kapalı" sayılmaz, silinmez; yalnız Kapalı sekmesindekiler.
- SQL sunucuda SINANMADI (CI sql-test sınar). Silme geri alınamaz: gerçek verili sunucuda kullanmadan önce yedek alın.

### Dilim 69 – Revize karar bandı (2026-12-09) — dal `dilim-68-onay-kutusu`
- Hata (Murat): "Revize talebini incele var ama reddedemiyorum". Neden: Onayla/Reddet yalnız "Geçmiş & Onaylar" sekmesindeydi; "İncele / Karar ver…" Görev Bilgileri sekmesini açıyordu.
- Varsayılan menü düzeni artık **Solda (dikey menü)** (`GORUNUM_VARSAYILAN.menu='sol'`); Ayarlar › Görünüm'den "Üstte" seçilebilir, kayıtlı tercih korunur.
- İstek (Murat): gelen (onay bekleyen) görev talebinde Reddet'in yanına **Atanamadı**: Bekleyen Talepler kartında "⚠ Atanamadı" ve atama panelinde "Atanamadı…" → eksik gün/dilimler işaretlenir, neden yazılır, onay kutusundan sonra `atamaGunAtanamadi` (SQL değişmedi; 043/044 ONAY_BEKLIYOR'u zaten kabul ediyordu). İşaretli günler talepten düşer, talep reddedilmez, kalan günlere atama yapılır; tüm günler işaretlenemez (talebi reddedin). Senaryo `atanamadi_yeni`, SQL testi Dilim65Tests.
- Hata (Murat): Bağlantıyı değiştir ekranında kutular kayık. Çok satırlı onay satırında ("Yönetici: … varsayılan olarak kaydet") onay kutusu metnin ortasına düşüyordu; büyük yazı/ölçekte daha belirgindi. Düzeltme: `.tam .kutu label.onay` üstten hizalı, sabit 16 px kutu (`head.txt`).
- Düzeltme: onay bekleyen revizesi olan görevde her sekmenin üstünde "Karar ver (Onayla / Reddet)" bandı; "İncele / Karar ver…" doğrudan Geçmiş & Onaylar sekmesini açar. Senaryo `revize_karar`.

### Dilim 68 – Özet Onay Kutusu (2026-12-08) — dal `dilim-68-onay-kutusu` (main üzerine)
- İstek (Murat): e-posta gönderen ya da durum değiştiren tüm aksiyonlar doğrudan çalışmasın; önce özet + onay sorusu çıksın; "Gönderiliyor…" ve Outlook sınıflandırma uyarısı kutunun içinde gösterilsin; gönderim bitince kutu otomatik kapansın.
- `ui-src/app/002c_onay.js` (`Onay`): `Kopru.cagir` bu komutlar için araya girer (çağıran kod değişmedi): talepKaydet (gönder), atamaOnayla, talepReddet, atamaCikar, atamaIkame, atamaGunAtanamadi, sorumluDevret, talepIptal, talepErkenBitir, talepProjeDegistir, talepGeriCek, revizeIste/Onayla/Reddet/GeriCek (erteleme ayrı başlık/soru), izin ve rapor komutları. Kutu: talep özeti (Talep No, proje, yerleşke, tarih, saat, sorumlu, atanan personel) + işleme özel satırlar + soru ("Talep yapılsın mı?" vb.) + Vazgeç/Onayla.
- Onayla'dan sonra düğmeler kilitlenir; kutuda "⏳ İşlem yapılıyor…", sonra "✉ E-posta gönderiliyor…" ve Outlook sınıflandırma (gizlilik derecesi) uyarısı + "Outlook'u öne getir" düğmesi görünür; gönderim bitince (kuyrukta bekleyen kalmayınca) kutu kendiliğinden kapanır. Gönderim hatasında kutu açık kalır, "Kapat" ile kapanır (işlem yapılmıştır). Kutu açıkken sağ alttaki gönderim rozeti ve üst bant gizlenir.
- Vazgeç/Esc: hata gösterilmez (`hata()` `iptal` işaretli hatayı yok sayar). Eski `confirm()` kutuları (iptal, geri çek, erken bitiş kısaltma) kaldırıldı; zincirli ikinci çağrı `__onaysiz`, özet satırı eklemek için `__ozet`.
- Kapsam denetimi (Murat: "onay kutusu olmadan maile bağlı işlem kaldı mı?"): taramada raporReddet, raporIptal ve epostaTekrar (hatalı postaları yeniden gönder) açıkta çıktı, eklendi; kullanılmayan talepTasi de tabloya alındı. `tools/arayuz_denetim.py` artık bildirim (e-posta) yazan yordama giden her komutun `002c_onay.js` TANIM tablosunda olmasını denetler; yeni mail tetikleyen komut onay kutusuz eklenirse CI kırılır.
- Taslak kaydı ve "devam talebi (taslak)" onay istemez (e-posta/durum tetiklemez).
- Test: UI senaryoları (`revize_korunur`, `atanamadi_coklu`, `gorev_tasi` onay kutusunu doğrular: onaydan önce çalışmaz, sonra çalışır, kutu kapanır). SQL/C# değişmedi.
- Oturum devir notu: yapıldı = arayüz+test+belge; yapılacak = CI, PR, kullanıcı sınaması (özellikle gerçek Outlook sınıflandırma penceresi).

### Dilim 67 (devam) – E-posta kısayolu, Sorumlu devri sonrası Görevi Yönet, Görev Ertelendi şablonu (2026-12-08)
- E-posta uygulama kısayolu: bağlantı yalnız `http(s)://` ise tıklanır yapılıyordu; Ayarlar'daki kısayol ağ yolu (`\\sunucu\paylaşım\Gorevlendirme.exe`) olduğundan hem eski hem yeni postalarda bağlantı hiç görünmüyordu (yalnız işlem adı düz metin). `PostaBicim.Href`: ağ yolu ve sürücü yolu `file:///…` bağlantısına çevrilir (boşluklu yol dahil), `file://` ve `http(s)` olduğu gibi; boş/`-`/başka şema (javascript:) yalnız işlem adı. Gönderim anında çevrildiği için kuyruktaki postalar da düzelir. Not: Outlook `.exe` bağlantısını açarken güvenlik uyarısı gösterebilir.
- Haftalık Özet: Görevi Yönet düğmesi yalnız Yönetici'ye çiziliyordu; `sp_matris_hafta` hücresine `yonetilebilir` (Yönetici ya da güncel sorumlu/talebi açan) eklendi, düğme buna bağlandı; sorumlu devredilince yeni sorumlu görür (talebi açan kişi mevcut kuralla görmeye devam eder).
- E-posta bildirimleri: `GOREV_ERTELENDI` bildirimi merkezi şablona bağlandı: olay 20 "Görev ertelendi (başka tarihe taşındı)" taslağı Ayarlar › E-posta'da düzenlenebilir (Talep No Konum'un üstünde, kısayol bağlantılı). `047_ertelendi_matris.sql`.
- Test: `PostaBicimTests` (ağ/sürücü yolu), `Dilim67Tests` (yonetilebilir, olay 20 postası), olay sayısı 19→20 güncellemeleri. SQL 047 SINANMADI (CI sql-test sınar).
### Dilim 67 – Görevi başka tarihe taşı / ertele (2026-12-08) — aynı dal `dilim-66-gelistirmeler` (PR #78, main'e tek PR)
- Hata (Murat): 08.12.2026'daki görev 10.12.2026'ya ertelenmek istenince "Yeni son tarih" gün **uzatıyordu**; görev günü değiştirilemiyordu.
- Ek (Murat, aynı gün): erteleme **Revize Talepleri**'nde de olmalı ve Proje Sorumlusu da isteyebilmeli; revize onaylanınca listede kalıyordu. Neden: gün listesi kaydırılınca eski kural "günler kaldırılıyor" sayıyor, onay "kişi sayısı azalıyor" ya da hata veriyordu. `046_revize_erteleme.sql`: `fn_revize_tasima_farki` (gün listesi mevcut günlerin saf kaydırması mı?), `sp_revize_fazlalik` kaydırmada kişi çıkarma sormaz, `sp_revize_uygula` kaydırmada `sp_talep_tasi` ile günleri ve atamaları birlikte kaydırır. Revize formundaki (Süre sekmesi) **Görevi başka tarihe taşı — yeni ilk gün** alanı herkese açıktır (Sorumlu onaya gönderir, Yönetici anında uygular); bekleyen revize listesinde "görev taşıma → tarih" yazar. Ayrı taşı kutusu kaldırıldı (`talepTasi` komutu arayüzde kullanılmıyor, serviste kalır).
- Çözüm: Görevi Yönet › Süre & Gün Planı'nda **Görevi başka tarihe taşı (ertele / öne al)**: yeni ilk gün yazılır, tüm günler aynı gün sayısı kadar kayar, atanan kişiler yeni tarihe taşınır. Yeni tarihte izin/rapor/başka görevi olan kişinin ataması çıkarılır (gün açıkta kalır, bildirimde sayısı yazar). Yalnız Yönetici; neden zorunlu; geçmişe taşınamaz.
- `045_talep_tasi.sql` (`sp_talep_tasi`), köprü komutu `talepTasi`, `RevizeService.TasiAsync`; bildirim `GOREV_ERTELENDI` (e-posta üretmez). İşlem günlüğü `TALEP_TASI`.
- Test: SqlTests `Dilim67Tests`, UI senaryosu `gorev_tasi`. SQL 045 SINANMADI (CI sql-test sınar). docs/test-dilim-67.md.
- Oturum devir notu: yapıldı = SQL+C#+arayüz+test+belge; yapılacak = CI, PR #78, kullanıcı sınaması.
### Dilim 66 – Atanamadı e-postası, açıkta günler, çoklu bildirim, rapor (2026-12-08) — dal `dilim-66-gelistirmeler` (main üzerine)
- `044_dilim66.sql`: olay 19 e-posta şablonu (GUN_ATANAMADI → proje sorumlusuna posta; Talep No Konum'un üstünde), `sp_gun_atanamadi_coklu` (birden çok gün/dilim tek işlemde, hata olursa hiçbiri yazılmaz, tek bildirim), `sp_acikta_gunler` (Yönetici; önümüzdeki N gün personeli eksik talepler), `sp_analiz_atanamayan` (rapor).
- Arayüz: Atanamadı formu artık eksik günleri onay kutularıyla listeler (çoklu seçim, tek çağrı `atamaGunAtanamadi gunler`); Revize & İkame sayfasında **Personeli eksik günler (14 gün)** kartı; Analiz › **🚫 Atanamayan günler** sekmesi (neden özeti + tablo); çakışma kararı kutusunda "görev açıkta kalır, Atanamadı ile bildirebilirsiniz" uyarısı.
- Yapılmadı: ikame/uzatma/erken bitiş postalarında yapılandırılmış "önceki→yeni" alanları (sp_eposta_uret'in tamamını yeniden yazmayı gerektirir; riskli, ayrı dilim).
- Test: SqlTests `Dilim66Tests` (+ olay sayısı 18→19 güncellemeleri), UI senaryosu `atanamadi_coklu`. SQL 044 SINANMADI (CI sql-test sınar); ilk çalıştırmadan önce SST_Ozluk tam yedeği alın. docs/test-dilim-66.md.
- Oturum devir notu: yapıldı = SQL+C#+arayüz+test+belge; yapılacak = CI, PR (main), kullanıcı sınaması.
### Dilim 65 – Atama yapılamayan günü bildirme (2026-12-07) — dal `dilim-65-atanamayan-gun` (main üzerine)
- Hata (Murat): TLP-2026-0100'de (07–11 Ara, 5 gün) atanan Seda Aksu 8 Aralık için TLP-2026-0101'e geçince 0100'ün o günü boş kaldı; başka personel bulunamadığından tek seçenek talebi reddetmekti ve ret **tüm görevi** iptal ediyordu.
- Çözüm: Yönetici › talep › Revize & İkame › **Personel** sekmesinde gün tablosuna **Atanamadı** düğmesi (eksik personeli olan gün/dilimde). Neden zorunlu; talep reddedilmez: o gün/dilimin istenen kişi sayısı aktif atama sayısına iner (aktif yoksa gün talepten çıkar), talep durumu yeniden hesaplanır (kalan günler doluysa TAMAMEN_ATANDI), "Revize & İkame uyarıları"ndan düşer, proje sorumlusuna bildirim (`GUN_ATANAMADI`) ve işlem günlüğü kaydı gider. Kayıt `gorev.talep_gun_atanamadi` tablosunda tutulur. Talebin tek günüyse bildirilemez (talep reddedilmeli/iptal edilmeli).
- `043_atanamayan_gun.sql` (`sp_gun_atanamadi`), köprü komutu `atamaGunAtanamadi`, `RevizeService.GunAtanamadiAsync`. E-posta üretilmez (yalnız uygulama içi bildirim); istenirse ayrı dilimde.
- Düzeltme (aynı gün): Atanamadı'ya basınca tepki yoktu (form yalnız Personel sekmesinde çiziliyordu, düğme Süre sekmesindeki tabloda da görünüyordu; form ayrıca sayfanın üstünde kalıyordu). Artık düğme Personel sekmesine geçer, formu görünür yere kaydırır ve neden kutusuna odaklanır; ui_senaryo `atanamadi_dugme`.
- Test: SqlTests `Dilim65Tests` (Murat'ın senaryosu + hata durumları). SQL 043 SINANMADI (CI sql-test sınar). docs/test-dilim-65.md.
- Oturum devir notu: yapıldı = SQL+C#+arayüz+test+belge; yapılacak = CI, PR (main), kullanıcı sınaması.
### Dilim 64 – Talep No satırı Konum'un üstünde (2026-12-06) — dal `dilim-64-talep-no-konum` (main üzerine)
- Murat: "📍 Konum" satırının üstüne "📇 Talep No: TLP-2026-0100" gelsin; talep no izin/rapor dışındaki her postada görünsün. 14 saha olayında yapıldı; izin/rapor postalarında talep no yoktur.
- `042_eposta_talep_no.sql`: 18 şablonun son hâli yeniden yazılır (041 sunucuda eski metinle uygulanmış olabileceğinden yeni göç; 041'deki simge de 📇 yapıldı). İşlem adı bağlantısı da (Dilim 59 düzeltmesi) bu göçle sunucuya ulaşır. Ayarlar'da elle yapılmış şablon değişiklikleri sıfırlanır.
- Test: SqlTests `Dilim59Tests.Talep_no_satiri_konumun_ustunde_izin_rapor_haric`. SQL 042 SINANMADI (CI sql-test sınar). docs/test-dilim-64.md.
- Oturum devir notu: yapıldı = SQL+test+belge; yapılacak = CI, PR (main), kullanıcı sınaması.
### Dilim 63 – Kapsamlı yapı kontrolü ve güvenli temizlik (2026-12-05) — dal `dilim-63-kontrol` (Dilim 62 üzerine)
- Kontrol raporu: `docs/KONTROL-RAPORU.md` (Dilim 63 bölümü). Tam duman testi 297 tıklama 0 bulgu; yinelenen ad, `dbo` ihlali, `async void`, ölü C#/SQL: 0.
- Silindi (Murat onayıyla, düşük risk): kullanılmayan CSS sınıfları (`.modal-ust`, `.modal-govde`, `.role-switcher`, `.role-tab-btn`, `.session-pill`); arayüzün çağırmadığı köprü komutları `epostaTurListe`, `epostaTurKaydet`, `logIslemTurleri`, `baglantiBilgi`, `baglantiUnut` (+ kullanılmaz kalan `ConnectionStore.Clear`).
- Bilerek bırakıldı: eski veri taşıma komutları (`eskiAktar*`, `eskiVeriDenetle`) ve `ping`/`runtime`; ayrıca `EpostaService.TurListe/TurKaydet` ve `SenaryoService.LogIslemTurleri` servis metotları (SQL kapısı/yordam testleri onları kullanıyor). SQL değişmedi.
- Oturum devir notu: yapıldı = temizlik+belge; yapılacak = CI, PR (#74 sonrası).
### Dilim 62 – Yazı ölçeği denetimi + SQL yedek kontrol listesi (2026-12-05) — dal `dilim-62-yazi-denetim` (Dilim 61 üzerine)
- `tools/arayuz_denetim.py` kural 5: `ui-src` altında sabit px/rem/pt `font-size` yazılırsa CI kırılır; `calc(Npx * var(--yk,1))` ya da `var(--fs-…)` kullanılmalı (aksi hâlde Ayarlar › Yazı kapsamı o metni dışarıda bırakır). Şu anki kod temiz.
- `docs/SQL.md` §8 "Migrasyon öncesi kontrol listesi": yedek, ortam bayrağı, dbo denetimi, sıra, geri dönüş notu (canlı kullanım başladığı için).
- SQL değişikliği yok; kod davranışı değişmedi.
- Oturum devir notu: yapıldı = denetim+belge; yapılacak = CI, PR (#73 sonrası).
### Dilim 61 – Atamada "Hepsi" kutusu + logo boyutu kaydırıcısı (2026-12-05) — dal `dilim-61-hepsini-sec` (Dilim 60 üzerine)
- Atama paneli gün tablosunun başlığına **Hepsi** kutusu: tüm (dolu olmayan) gün/dilimleri tek tıkla seçer/bırakır; sonra personelin yanındaki "Seçili günlere ata" ile tek seferde atanır.
- Ayarlar › Görünüm › Logo ve filigran: Filigran koyuluğu ve **boyutu** kaydırıcıları ayrı satıra alındı, geniş (260 px), renkli ve yüzde değeri yanında yazılı (küçük/silik kalıyordu).
- Test: `ui_senaryo` `atama_hepsi`; docs/test-dilim-61.md. SQL değişikliği yok.
- Oturum devir notu: yapıldı = arayüz+test+belge; yapılacak = CI, PR (#72 sonrası), kullanıcı sınaması.
### Dilim 60 – Yazı ayarları tüm alanlara (2026-12-05) — dal `dilim-60-yazi-kapsam` (Dilim 59 üzerine)
- Ayarlar › Görünüm › Yazı tipi ve boyutu artık **kapsam dışı alan bırakmaz**: Genel, Başlıklar, Tablolar, Formlar, Talep kartları/Atama, Ayarlar ekranı. Her alanın açıklaması hangi ekranları kapsadığını ayrıntılı yazar; Tablo/Form/Talep/Ayar "Genel'i izle" ya da özel boyut/yazı tipi alabilir.
- Mekanizma: sabit px/rem yazı boyutlarının tümü (381 yer) `calc(N * var(--yk,1))` oldu; alan kökleri `--yk` ölçeğini ayarlar (boyut/14, başlık boyut/22). Grafik (SVG) etiketleri, taşınan izin/takvim modülleri (`.izv/.tkv`) dahil. Öntanımlı görünüm değişmedi (7 sayfada karşılaştırıldı).
- Bilinçli istisna: TLP kodları ve tarih hücreleri eş aralıklı (monospace) kalır (yazı türünden etkilenmez; boyut değişir). Ayarlar'daki kartta belirtildi.
- Test: `ui_senaryo` `yazi_kapsam` (tüm alanlarda boyut değişmeyen metin kalmaz); docs/test-dilim-60.md. SQL değişikliği yok.
- Oturum devir notu: yapıldı = arayüz+test+belge; yapılacak = CI, PR (#71 sonrası), kullanıcı sınaması.
### Dilim 59 – HASC e-posta şablonları + Uygulama kısayolu (2026-12-05) — dal `dilim-59-eposta-sablon` (Dilim 58 üzerine)
- Murat'ın verdiği "HASC Görevlendirme – E-posta Bildirim Şablonları" metinlerine göre 18 olayın konu/gövdesi yeniden yazıldı (`041_eposta_sablon.sql`): konu ön eki `HASC Görevlendirme - `, `DURUM:` başlığı, simgeli alan satırları (📍🕣📅📑📡🙋‍♀️👷 …), tarih "30 Kasım - 4 Aralık (5 gün)" biçiminde.
- Yeni yer tutucular: `{proje_adi}` (Ana › Alt), `{faaliyet}`, `{konum}`, `{tarih_araligi}`, `{saha_personeli}` (atanan, yoksa "(Önerilen)"), `{vekalet_acan}`, `{ret_nedeni}`, `{karar}`, izin (`{izin_sahibi} {izin_turu} {izin_tarih} {izin_kapsami} {izin_aciklama} {isbasi}`), rapor (`{rapor_sahibi} {rapor_tarih} {rapor_dosya} {rapor_aciklama}`), `{uygulama_linki}`. Eski yer tutucular çalışmaya devam eder. İzin/rapor alanları bildirim iletisinin başındaki koddan (IZN-/RPR-) çözülür.
- **Ayarlar › E-posta › Uygulama kısayolu**: tek merkez bağlantı (`sistem_ayarlari.UYGULAMA_KISAYOL`); tüm postaların "🔗 Uygulama Bağlantısı" satırı buradan gelir (boşsa "-"). Köprü: `epostaKisayol`, `epostaKisayolKaydet` (Yönetici).
- Not: Şablonlar yeniden yazıldığı için daha önce Ayarlar'dan yapılmış metin değişiklikleri sıfırlanır. Olaya özgü ayrıntılar (ikame/uzatma/erken bitiş/revize/çıkarma) sistem iletisiyle (`{mesaj}`) gelir; "önceki tarih → yeni tarih" gibi yapısal alanlar ayrı bir dilimde eklenebilir. Derin bağlantı (talep numaralı) yok: tek kısayol.
- Düzeltme (Murat, 6.12.2026; 041 henüz hiçbir sunucuda uygulanmadığından aynı dosyada): (1) postada açık adres yok; her olayda işlem adı bağlantısı `🔗 [Talebi İncele ve Onayla]({uygulama_linki})` (olaya özgü ad); gönderimde `PostaBicim` bunu HTML bağlantıya çevirir (`m.HTMLBody`), adres boş/geçersizse yalnız işlem adı yazılır. (2) Saha talebi olaylarının (14 olay) gövdesine `📋 Talep No: {talep_no}` satırı eklendi (izin/rapor olaylarında talep no yoktur).
- Test: SqlTests `Dilim59Tests`, `EpostaTaslakTests/EpostaTests` güncellendi; `PostaBicimTests` (SQL'siz); docs/test-dilim-59.md. SQL 041 SINANMADI.
- Oturum devir notu: yapıldı = SQL+C#+arayüz+test+belge; yapılacak = CI, PR (#70 sonrası), kullanıcı sınaması.

### Dilim 58 – Postada talep numarası düzeltmesi (2026-12-05) — dal `dilim-58-talep-kodu-posta` (Dilim 57 üzerine)
- Hata (Murat): Proje Sorumlusu yeni görev talebi yapınca postada/bildirimde talep no "TLP-0-0000" çıkıyordu.
- Neden: talep kodu (yıl+sıra) `trg_talepler_kod` AFTER INSERT tetikleyicisinde atanır; `tr_talep_eposta` aynı INSERT'te ondan önce çalışıp henüz 0 olan kodu (`inserted.kod` ve `{talep_no}`) okuyordu. Etkilenen: olay 1 (onay bekliyor) ve olay 16 (vekâlet) postaları ile "… onayınızı bekliyor" bildirimi.
- Çözüm (`040_talep_kodu_posta.sql`, tetikleyici sırasından bağımsız): `tr_talep_eposta` INSERT'te posta üretmez; kod atandığı anda (`trg_talepler_kod`'un yil_sira 0→n UPDATE'i) ya da durum ONAY_BEKLIYOR'a geçince (yil_sira>0) üretir. Daha önce gönderilmiş/kuyruktaki postalar düzelmez.
- Test: SqlTests `Dilim58Tests` (kuyruk ve bildirimde gerçek kod, TLP-0-0000 yok). docs/test-dilim-58.md. SQL 040 SINANMADI (CI sql-test sınar).
- Oturum devir notu: yapıldı = SQL+test+belge; yapılacak = CI, PR (#68, #69 sonrası), kullanıcı sınaması.

### Dilim 57 – Sol menü düzeni (isteğe bağlı tema ayarı) (2026-12-04) — dal `dilim-57-sol-menu` (Dilim 56 üzerine)
- Murat: ana menüdeki sekmeler sol menü olarak da seçilebilsin; mevcut tasarım (üst sekmeler) varsayılan kalsın.
- Ayarlar › Görünüm › **Menü düzeni**: Üstte (varsayılan) / Solda. Tercih bu bilgisayarda saklanır (`ayar.gorunum.menu`).
- Solda: **Yeni talep** düğmesi menünün en üstünde (Yönetici ve Sorumlu); sekme düğmeleri simgeli, dikey; rozetler ve seçili durum aynı; sayfadaki eski "Yeni talep" düğmesi gizlenir.
- **Bağlantı kutusu** sol menünün altına yerleşir (sabit; sürükleme/iğne kapalı); menü **daraltılabilir** (yalnız simge; kutu da yalnız durum noktasına küçülür). Daraltma tercihi saklanır (`menuDar`).
- Veritabanı/köprü değişikliği yok. Test: UI senaryosu `sol_menu`. docs/test-dilim-57.md.
- Oturum devir notu: yapıldı = kod+test+belge; yapılacak = CI, PR (Dilim 56 birleşince), kullanıcı sınaması.

### Dilim 56 – Rapor postası/göstergesi, her değişiklikte ikame, ayarlar veritabanında (2026-12-04) — dal `dilim-56-eposta-ikame-ayar`
- Migrasyon `039_dilim56.sql`: e-posta olay 17 (rapor onay bekliyor → Yöneticiler) ve 18 (rapor onaylandı/reddedildi → rapor sahibi); metinler Ayarlar › E-posta'dan düzenlenir.
- `sp_sayaclar.rapor_onay`: Yönetici'ye bekleyen rapor sayısı; İzin menü rozeti ve ana ekran kutusu "İzin / Rapor Onayları" (izin + rapor).
- Görevden her çıkarma (Yönetici çıkardı, izin onayı nedeniyle çıkarma, başka göreve atama) kişiyi **İkame Personeller**'e düşürür (nedenler: Görevden çıkarıldı / İzin nedeniyle çıkarıldı / Başka göreve atandı); tek kişilik görevde talep bekleyen havuza dönse de ikame yapılabilir (`fn_ikame_bekleyenler`, `sp_atama_ikame` yeniden tanımlandı).
- Bağlantı kutusu konumu ve logo/filigran artık veritabanında (`gorev.arayuz_ayar`, `sp_arayuz_ayar_oku/yaz`); Dilim 54'teki JSON dosyası yöntemi kaldırıldı. Giriş sonrası `arayuzAyar` komutu okur. Logo ayarına **filigran boyutu** (10–200) eklendi. Güncelleme sonrası Yönetici logoyu bir kez kaydeder, kutuyu bir kez iğneler.
- Ertelendi: revize talebinin "yöneticiye iletilmedi" sorunu (kullanımda ayrıntı gelince).
- Test: SqlTests `Dilim56Tests`, `EpostaTaslakTests` (18 olay); `docs/test-dilim-56.md`. SQL 039 SINANMADI.
- Oturum devir notu: yapıldı = kod+test+belge; yapılacak = CI, PR, kullanıcı sınaması.

### Dilim 55 – Rapor yönetici onayı (2026-12-04) — dal `dilim-55-rapor-onay`
- Murat: saha personelinin rapor yüklemesinde Yönetici onayı istensin; hatalı tarih girilince sorun oluyordu (rapor anında izin iptal edip atamaları durduruyordu).
- Migrasyon `038_rapor_onay.sql`: rapor durumları `ONAY_BEKLIYOR`/`RED` eklendi; Yönetici dışı yükleme `ONAY_BEKLIYOR` olur ve onaylanana kadar hiçbir etki yapmaz (izin iptali, atama durması yok). Yönetici girişi (vekâleten dahil) eskisi gibi doğrudan `AKTIF`.
- Yeni `sp_rapor_onayla` (onayda tarihler düzeltilebilir; izin iptali ve çakışma bildirimi bu anda), `sp_rapor_reddet` (neden zorunlu, kişiye bildirim), `sp_rapor_iptal` bekleyen raporu sahibine geri çektirir, `sp_rapor_listele` bekleyenleri ve kişinin kendi retlerini gösterir. Bildirim türleri `RAPOR_ONAY_BEKLIYOR`, `RAPOR_ONAY`, `RAPOR_RED` (uygulama içi; e-posta olayı eşlenmedi).
- Arayüz: Saha formunda onay bilgisi; rapor listesinde "Yönetici onayı bekliyor"; Yönetici "Evrakı incele / onayla" penceresinde tarihleri düzeltip onaylar ya da gerekçeyle reddeder; sekme rozeti bekleyenleri sayar. Komutlar `raporOnayla`, `raporReddet`.
- Test: SqlTests `Dilim55Tests`; mevcut testlerde saha raporu sonrası onay adımı eklendi. UI senaryosu `rapor_onay`. SQL 038 SINANMADI.
- Oturum devir notu: yapıldı = kod+test+belge; yapılacak = CI, PR.

### Dilim 54 – Revizede sorumlu devri, ikame düşmesi, sabit logo/bağlantı kutusu, revize düzeltmesi (2026-12-04) — dal `dilim-54-duzeltmeler`
- Revize talebinde (Görev Bilgileri) isteğe bağlı **Proje sorumlusu devri**: Sorumlu yeni sorumluyu seçer, Yönetici onaylayınca devir uygulanır (sorumlu_devir kaydı, bildirimler, log); Yönetici kendi isteğinde anında. Migrasyon `037_revize_devir_ikame.sql` (`revize_talepleri.yeni_sorumlu_sicil`).
- Çakışmada "çıkar ve yeni göreve ata" ile başka göreve geçen kişinin eski görevi, o gün/dilim eksik kaldıysa **İkame Personeller**'e "Başka göreve atandı" nedeniyle düşer; ikame ataması bu satırı da çözer (`fn_ikame_bekleyenler`, `sp_atama_ikame`).
- Bağlantı kutusu konumu herkeste aynı (yalnız kurum varsayılanı; kişisel sürükleme/iğne yalnız Yönetici).
- Sol üst logo ve filigran: Yönetici kaydedince ortak `Gorevlendirme.baglanti.json` içine (`logo`) yazılır, tüm personelde görünür (önceden bilgisayara özel localStorage'tı). Yeni komut `logoYaz`.
- Revize formu: yazılan değişiklikler ekran yenilenince (tatil listesi, 30 sn'lik yenileme) kayboluyordu → "değişiklik yok" hatası; artık durumda tutulur.
- Test: SqlTests `Dilim54Tests`, `BaglantiYapilandirmaTests` (logo), UI senaryosu `revize_korunur`. SQL 037 SINANMADI.
- Oturum devir notu: yapıldı = kod+test+belge; yapılacak = CI, PR, kullanıcıdan "revize yöneticiye iletilmedi" ayrıntısı.

### Dilim 53 – Vekâleten talepte posta (2026-12-04) — dal `dilim-53-vekalet-posta`
- Murat: vekâleten görev talebi yapılınca proje sorumlusuna ve vekâleten talebi açan personele de posta gitsin.
- Migrasyon `036_vekalet_posta.sql`: olay 16 "Vekâleten talep gönderildi" (taslak düzenlenebilir, varsayılan açık) + tür `TALEP_VEKALET`; `sp_eposta_uret` ve `tr_talep_eposta` yeniden tanımlandı. Talep onaya gönderilince `acan_hesap` ≠ sorumlu ise sorumluya ve vekâleten açana posta; açan işlemi yapan olsa da kendi kopyasını alır. `ESKI_ARAC` kayıtları vekâlet sayılmaz. Taslak kaydında posta gitmez; yalnız onaya gönderilince.
- Not: sorumlu ayrıca olay 1 CC kuralından (TALEP_SORUMLUSU) da posta alabilir.
- Not: Dilim 51 ve 52 PR'ları (#63, #64) yığılı dallara birleşmişti; bu PR onları da `main`'e taşır.
- Test: SqlTests `EpostaTaslakTests` (16 olay, vekâlet var/yok/eski araç). SQL 036 SINANMADI (CI sql-test dışında gerçek sunucuda).
- Oturum devir notu: yapıldı = kod + test + belge; yapılacak = CI, PR, `docs/test-dilim-53.md`.

### Dilim 52 – Açılışta posta durumu denetimi (bağlantı penceresi) (2026-12-03) — dal `dilim-52-posta-durum` (Dilim 51'in üzerine)
- Murat: uygulama açılınca önce uygulamanın, sonra Outlook'un yetkisine baksın; posta gönderimi aktif mi bağlantı penceresinde yazsın; hata varsa kutu kırmızı olsun.
- `OutlookTani.Denetle/Karar` + köprü `epostaDurum` (posta göndermez, kuyruğa dokunmaz): ikisi de normal → **aktif**; Outlook kapalı → aktif ("gönderimde otomatik açılır", kapalı Outlook engel değildir); uygulama yönetici (Outlook normal ya da kapalı) / Outlook yönetici / klasik Outlook yok → **hata**; ikisi de yönetici ya da Outlook yetkisi okunamadı → **uyarı**.
- Arayüz: bağlantı penceresinde "Posta" satırı (✔/⚠/✖ + metin); hata → kutu kırmızı (`posta-hata`), uyarı → turuncu; açılışta ve 30 sn'de bir yenilenir; hata metni değişince toast.
- Test: xUnit `PostaDurumuKararTests` (karar tablosu), arayüz senaryosu `posta_durum`. Gerçek Outlook'ta SINANMADI.
- Oturum devir notu: yapıldı = kod + test + belge; yapılacak = CI, `docs/test-dilim-52.md`.

### Dilim 51 – Gönderim takibi ve Outlook onay hatırlatması (2026-12-03) — dal `dilim-51-posta-takip` (Dilim 50'nin üzerine)
- Neden (Murat, saha): Outlook gönderimden önce sınıflandırma / güvenlik sınıfı onayı istiyor; pencere arkada kalıyor, posta bekliyor. Kişi gönderimi takip edebilmeli, onay hatırlatılmalı, atıldı/atılamadı görünmeli.
- SQL 035: `sp_eposta_benim` (kişinin kendi gönderdiği postalar, son 48 saat, kuyruk durumu + `bekle_sn`), `sp_eposta_tekrar` (kendi hatalı postalarını sıraya alır, `EPOSTA_TEKRAR` günlüğü). Başkasının satırı görünmez/değişmez.
- C#: `OutlookPencere.OneGetir` (Outlook'un en son açık penceresini, yani onay penceresini öne getirir), köprü `epostaBenim`, `epostaTekrar`, `epostaOutlookOneGetir`.
- Arayüz (`004_posta_izle.js`, her rol): köşede rozet ("Gönderiliyor: n · Gönderilemedi: n"), tıklayınca **Posta gönderim durumu** penceresi (zaman, alıcı, konu, durum, not, "Tekrar dene", "Hatalıları tekrar dene", "Outlook'u öne getir", "Hata uyarısını gizle"); 5 sn'de bir yenilenir; posta ≥10 sn "Gönderiliyor"da kalırsa üstte **uyarı bandı** çıkar ve Outlook bir kez otomatik öne getirilir; gönderildi / gönderilemedi geçişlerinde toast.
- Test: SqlTests `EpostaTakipTests`, arayüz senaryosu `posta_izle`. SQL 035 ve pencere öne getirme gerçek makinede SINANMADI. Not: Windows, başka uygulamanın penceresini öne getirmeye kısıtlama koyabilir; bu durumda band uyarısı yine görünür.
- Oturum devir notu: yapıldı = kod + test + belge; yapılacak = CI, `docs/test-dilim-51.md`.

### Dilim 50 – Yönetici olarak açılan uygulamayı normal yetkiyle yeniden başlatma (2026-12-03) — dal `dilim-50-yetki-dusur` (Dilim 49'un üzerine)
- Neden: uygulama "Yönetici olarak çalıştır" ile açılınca Outlook ile yetki düzeyi uyuşmuyor (0x80080005) ve e-posta gitmiyordu; Murat'ın sahada gördüğü uyarı.
- `Shell/YetkiDusurucu.cs`: açılışta (`Program.Main`, her şeyden önce) süreç yöneticiyse kendini normal yetkiyle yeniden başlatır ve kapanır. **Sahada ilk sürüm (explorer.exe + yalnız argümansız) çalışmadı** (Murat 3.12: uygulama yönetici kaldı); yöntem değişti: masaüstü kabuğunun normal belirteciyle `CreateProcessWithTokenW` (argümanları korur, yerel kopya `--kaynak/--yerel` açılışlarında da çalışır), olmazsa argümansızsa `explorer.exe`. Saha (v0.1.266): yeniden başlatılan süreç yine yönetici çıktı (günlük: "30 sn içinde zaten denendi"), yani kabuk belirteci bu makinede yetkiyi düşürmedi. Saha (v0.1.270): günlükte yalnız **explorer.exe** yöntemi yetkiyi düşürdü (kabuk belirteci ve Görev Zamanlayıcı yönetici döndü); ayrıca iki exe 30 sn içinde art arda açılınca ortak işaret ikincisini engelledi. Bu yüzden sıra **explorer → kabuk belirteci → Görev Zamanlayıcı** oldu, işaret exe yoluna bağlandı, pencere 12 sn. Yöntemler **sırayla** denenir (her yeniden başlatma yönetici dönerse bir sonrakine geçilir, 30 sn işaret dosyasında yöntem no tutulur): 0 `explorer.exe` (argümansız), 1 kabuk belirteci, 2 Görev Zamanlayıcı `/RL LIMITED`; hepsi biterse durur (döngü yok). Günlük artık tanı satırı da yazar: belirteç tipi, kabuk yükseltilmiş mi, `EnableLUA`, `ConsentPromptBehaviorAdmin`, uyumluluk `RUNASADMIN`. Her deneme `%LocalAppData%\Gorevlendirme\yetki_dusur.log` dosyasına yazılır, son satır Outlook sınaması sonucunda görünür (neden bulunabilsin). 30 sn'lik işaret dosyası (`%TEMP%\gorevlendirme_yetki_dusur.tmp`) sonsuz döngüyü önler (UAC kapalı/yerleşik yönetici hesabında yeniden başlatılan süreç yine yönetici kalabilir; bu durumda uyarı sürer).
- **Outlook sınaması** (E-posta ekranı, düğme): `Services/OutlookTani.cs` + köprü `epostaTani` — uygulama ve Outlook süreci yönetici mi (OUTLOOK.EXE belirteci okunur; okunamazsa yüksek yetkili sayılır), Outlook çalışıyor mu, varsayılan hesap adresi; kendine sınama postası gönderir ve süreyi ölçer. Outlook gönderimden önce **sınıflandırma / güvenlik sınıfı** penceresi açıyorsa `Send()` onay gelene kadar bekler: 45 sn içinde yanıt yoksa ekran "Outlook penceresindeki sınıflandırmayı onaylayın" der (gönderim arkada sürer, onaylanınca posta gider). Sorun tanısı metni yetki uyuşmazlığına göre değişir.
- Test: xUnit `OutlookTaniTests` (yorum metinleri), arayüz senaryosu `eposta`; `YetkiDusurucuTests` (karar işlevi). Gerçek davranış yalnız Windows'ta sınanabilir.
- Oturum devir notu: yapıldı = kod + test + belge; yapılacak = CI, Murat'ın yönetici olarak açıp sınaması (`docs/test-dilim-50.md`).

### Dilim 49 – E-posta taslakları (15 olay), olay bazında CC, zorunlu olay kilidi (2026-12-03) — dal `dilim-49-eposta-taslak`
- Neden: Murat'ın prototipi (15 olay × taslak, yönetim ekranı) ve "CC için ayrı atama (müdürler, ekip liderleri)" isteği.
- SQL 034: `eposta_taslak` (15 olay: başlık, alıcı kuralı, konu/gövde şablonu + varsayılanı, açık, zorunlu), `eposta_cc_kural` (olay bazında YONETICILER / TALEP_SORUMLUSU / TALEP_ACAN / KISI), `eposta_tur_ayar.olay_no` (bildirim türü → olay eşleşmesi), kuyrukta `olay_no, tur, cc`; `sp_eposta_uret` (taslak + yer tutucular `{alici_adi} {talep_no} {proje} {yerleske} {tarih} {saat} {sorumlu} {sorumlu_tel} {mesaj} {islem_yapan}` + CC çözümü; zorunlu olay genel anahtardan bağımsız gider); `tr_bildirim_eposta` yeniden yazıldı; yeni tetikler `tr_talep_eposta` (talep ONAY_BEKLIYOR'a geçince Yöneticilere, olay 1) ve `tr_atama_eposta` (kişiye atama, olay 2; talep/kişi başına tek posta); yordamlar `sp_eposta_olay_listele/kaydet/sifirla/ac`, `sp_eposta_cc_listele/kaydet`; `sp_eposta_al/liste/tur_listele/tur_kaydet` güncellendi. Zorunlu olay (#5 çakışmada görevden çıkarma) kapatılamaz.
- C#: `IPostaGonderici.GonderAsync(..., cc)`, Outlook `CC`; `EpostaService.Olay*/CcKaydet`; köprü `epostaOlayListe/OlayKaydet/OlaySifirla/OlayAc/CcKaydet` (`docs/ARAYUZ.md`).
- Arayüz: Ayarlar › E-posta: olay tablosu (açık/kapalı, zorunlu, CC özeti), "Taslak / CC" düzenleyici (konu, gövde, yer tutucu düğmeleri, örnek değerli önizleme, varsayılana döndür), CC alıcıları (rol kutuları + kişi arama), "Tümünü aç/kapat"; son postalarda CC sütunu.
- Kapsam dışı (bilinçli): yoğun günde tek özet postası. Bilinen sınır: GOREV_UZATILDI / ATAMA_IKAME gibi bazı türler henüz hiçbir işlemde üretilmiyor olabilir (olay tablosunda görünür, posta çıkmaz); ret nedeni/ikame kişisi gibi ayrıntılar yalnız `{mesaj}` ile gelir.
- Test: SqlTests `EpostaTaslakTests`, `EpostaTests` güncellendi; arayüz senaryosu `eposta`; sahte köprü. SQL 034 gerçek sunucuda SINANMADI.
- Oturum devir notu: yapıldı = kod + testler + belgeler; yapılacak = CI, gerçek sunucuda `docs/test-dilim-49.md`.

### Dilim 48 – Otomatik e-posta bildirimleri (Outlook), Özlük'ten e-posta adresi (2026-12-02) — dal `dilim-48-eposta`
- Neden: bildirimlerin (atama, onay, izin, revize, çakışma…) ilgili kişiye e-posta olarak da gitmesi. Sahada Outlook COM sınandı (Outlook açıkken, normal yetkiyle, ortak klasörden başlatılsa da çalışıyor; yönetici yetkisiyle çalışınca 0x80080005).
- SQL 032: `gorev.personel.eposta`; `sp_ozluk_esitle` Özlük `dbo.personeller.e_mail_int` (yoksa `e_mail`) alanını okur (yalnız `INSERT #geçici … SELECT`, dbo'ya yazılmaz). SQL 033: `eposta_tur_ayar` (tür bazında açık/kapalı, hepsi başta açık), `sistem_ayarlari.EPOSTA_BILDIRIM` (genel anahtar), `eposta_kuyrugu`, tetik `tr_bildirim_eposta` (bildirim → kuyruk; adressiz/pasif ATLANDI; kişinin kendi işlemi için kendine posta yok), yordamlar `sp_eposta_al/sonuc/ozet/liste/tur_listele/tur_kaydet/genel_kaydet/ustlen`; `sp_kadro_listele` + `eposta`. Hiçbir mevcut bildirim yordamı değişmedi. Sınanmadı (gerçek sunucu).
- Gönderim: `Services/OutlookGonderici.cs` (geç bağlamalı COM, STA iş parçacığı; açık Outlook'a GetActiveObject, kapalıysa arka planda açar; gönderen = Outlook varsayılan hesabı = işlemi yapan kişi), `Services/EpostaService.cs`, `PostaArayuz.cs`; `MainForm` 15 sn'lik zamanlayıcı yalnız kendi işlemlerinin kuyruğunu alır (`gonderen = ORIGINAL_LOGIN()`), 5 deneme sonra HATA; Outlook yok / yetki uyuşmazlığı kalıcı hata sayılır (kalan postalar denenmez).
- Arayüz: Ayarlar › **E-posta** (Yönetici): genel anahtar, tür bazında açma/kapama, sayılar, "Bekleyenleri şimdi gönder", "Takılanları bu bilgisayara al", son postalar listesi; Yetki ekranı Bölüm Personelleri kartında ve Kadro tablosunda e-posta adresi; yönetici yetkisiyle çalışma uyarısı.
- Test: SqlTests `EpostaTests` (adres önceliği, tetik, tür/genel anahtar, kuyruk sahipliği, deneme sınırı, kalıcı hata, üstlen, yetki); xUnit `OutlookGondericiTests`; arayüz senaryosu `eposta`; sahte köprü `epostaXxx`. SqlTests taklit `dbo.personeller` e_mail_int/e_mail aldı.
- Oturum devir notu: yapıldı = kod + testler + belgeler; yapılacak = CI, Murat'ın saha sınaması (`docs/test-dilim-48.md`: Outlook COM gerçek gönderim, Özlük adres okuma).

### Dilim 47 – Vekâleten talepte Proje Sorumlusu yetkisi, kişi bazlı hariç tutma, bağlantı kutusu (2026-12-02) — dal `dilim-47-yetki-haric`
- 1) SQL 030: `gorev.fn_talep_yetkili(@talep_id)` (Yönetici VEYA talepte tanımlı Proje Sorumlusu VEYA talebi açan hesap). Geri çek, iptal, erken bitiş, revize iste/listele/geri çek, devir listesi, iletişim ve analiz bu işleve bağlandı; yetkisiz üçüncü kişi hâlâ reddedilir. Sınanmadı (gerçek sunucu).
- 2) SQL 031: `gorev.rol_personel_haric` (sicil bazında hariç tutma); `fn_kayitli_mi`, `fn_sorumlu_mu`, `fn_rol_kisileri`, `sp_ben`, `sp_kadro_listele` hariç tutmayı dikkate alır; kişi bazlı istisna hariç tutmanın önündedir; yeni `sp_haric_kaydet` (yalnız Yönetici, `islem_log` 'HARIC'). Köprü `eslestirmeHaricKaydet`; Ayarlar › Yetki ikinci sütunda bölüm personeli işaret kutuları + "Hepsini dahil/hariç". Sınanmadı (gerçek sunucu).
- 3) Bağlantı kutusuna "Çalışma yeri" satırı ve (Yönetici) "Kadroyu Özlükten Eşitle" düğmesi.
- Test: SqlTests `TalepYetkiTests`, `PersonelHaricTests`; arayüz senaryoları `bolum_haric`, `baglanti_kutusu`; BridgeTests listesi.
- Oturum devir notu: yapıldı = kod + testler + belgeler; yapılacak = CI, gerçek sunucuda `docs/test-dilim-47.md`.

### Dilim 46 – Yerel kopyadan çalışma, bağlantı zaman aşımı ayarı, bağlantı tanısı (2026-12-01) — dal `dilim-46-yerel-calisma`
- Neden: bazı saha bilgisayarlarında exe ağ klasöründen (UNC / eşlenmiş sürücü) çalışınca `pre-login handshake / SSL Provider … The wait operation timed out` ile bağlanamıyordu. Aynı makinede SSMS ve PowerShell bağlanıyor, MTU eşit, TCP port açık; exe yerel diskten açılınca bağlandı → sorun yetki ya da ağ yolu değil, ağ klasöründen çalıştırma. (Geçici çözüm: `Gorevlendirme_Baslat.cmd`, kullanıcı doğruladı.)
- `Shell/YerelCalistirici.cs`: açılışta (`Program.Main`) exe ağ yolundaysa `%LocalAppData%\Gorevlendirme\app\Gorevlendirme.exe` kopyalanır (boyut + son yazma zamanı farklıysa; `.tmp` + taşıma, kullanıcıya özel mutex) ve `--yerel --kaynak "<ortak klasör>"` ile yeniden başlatılır. Kopyalama başarısızsa ağdan çalışmaya devam; hedef kilitliyse (açık pencere) mevcut yerel kopya kullanılır. Kapatma: ortak `Gorevlendirme.baglanti.json` içinde `"yerelCalistir": false` (varsayılan açık).
- `CalismaYeri`: bağlantı dosyaları ve sabit WebView2 klasörü `--kaynak` klasöründen okunur (güncelleme ve kurum bağlantısı hâlâ tek yerden). Kurum pencere konumu (`pencere`) yine ortak dosyada, değişmedi.
- Bağlantı zaman aşımı ayara bağlandı: ortak dosyada `"zamanAsimi": 60` (sn; varsayılan 30, aralık 5–300; önceki sabit 20). `ConnInfo.ZamanAsimi`; yönetici bağlantıyı yeniden yazınca anahtar korunur.
- Hata tanısı: `Data/BaglantiTani.cs` (sürüm, çalışma yeri, Windows/.NET/SqlClient sürümü, sunucu/şifreleme/zaman aşımı, hata zinciri, SQL no/durum/bağlantı kimliği, ön yorum; parola yok). Köprü `baglantiTani`; bağlantı hata ekranında "Tanı bilgisini göster / kopyala"; Sistem sayfasında "Çalışma yeri" satırı (`runtime` da `calismaYeri`).
- Test: xUnit `YerelCalismaTests` (ağ yolu ayrımı, parametreler, kopyalama kararı/atomik kopya, ayar, zaman aşımı sınırları ve dosyadan okuma, tanı metni parola içermez); arayüz senaryoları `baglanti_tani`, `calisma_yeri`. Gerçek ağ klasörü / güvenlik yazılımı davranışı sınanmadı (bkz. docs/test-dilim-46.md).
- Oturum devir notu: yapıldı: kod + testler + belgeler; yapılacak: CI, Murat'ın saha makinesinde sınama.

### Dilim 45 – Atanan görev düzeltmeleri, havuz arama, Talep Eden, .xlsx takvim şablonu (2026-11-30) — dal `dilim-45-duzeltmeler`
- 1) Bekleyen/Atanan talep listesi TLP-YYYY-XXXX numarasına göre yeniden eskiye sıralanır (sayısal karşılaştırma).
- 2) Görevi Yönet: Devir/Erken bitiş/İptal formları hep görünür olduğundan Vazgeç yalnız "kapalı" durumunu yeniden çiziyordu (görünür etkisi yoktu). Vazgeç artık formdaki değişiklikleri atar ve Görevi Yönet ekranını kapatır (tüm Vazgeç düğmeleri).
- 3) Proje Havuzu Taşı ve Birleştir pencerelerinde hedef listesi yazarak aranır (sözcük bazlı, Türkçe harf duyarsız, "N / M hedef" sayacı); eşleşme yokken işlem engellenir.
- 4) SQL 029: vekâleten açılan talepte (açan hesap ≠ talep sahibi; eski araç aktarımı hariç) sorumlu telefonunun yanında `(Talep Eden: Ad Soyad)` gösterilir — talep kartı, atama paneli, Haftalık Özet hücresi/detayı, izin-rapor senaryo penceresi. Yeni: `fn_hesap_sicil`, `fn_talep_vekil_adi`; `sp_talep_iletisim` ve `sp_matris_hafta` `vekil_adi/vekilAdi` döndürür. SINANMADI (gerçek sunucu).
- 5) Akademik Takvim şablonu artık gerçek `.xlsx` (köprü `takvimSablonXlsx`): Tarih sütunu GG.AA.YYYY biçimli gerçek Excel tarihi, tür/dilim listeli, ikinci sayfa yönerge. Ayrıştırıcı sağlamlaştırıldı: Excel sayısal tarihi ("Genel" biçimli hücre dahil), 2 haneli yıl, `-` `/` ayraçları, ISO (saatli/T'li), "29 Ekim 2026", NBSP/baştaki kesme; 1904 tarih sistemi; başlıklı dosya yanlışlıkla STANDART satır sayılmaz. CSV şablon düğmesi kaldırıldı.
- 5b) KÖK NEDEN (şablon yüklemede "Tarih aralık dışı"): `takvimXlsxOku`/`takvimMetinOku` yanıtındaki `TakvimSatir` alanları köprüde PascalCase (`Baslangic`, `Tur`…) gidiyordu; arayüz `x.baslangic` okuyup `undefined` gönderdi, SQL `TRY_CONVERT(DATE,'')` = 1900-01-01 verdi. Dosyanın kendisinde sorun yoktu. Düzeltme: `TakvimSatir` alanlarına `JsonPropertyName` (küçük harf); arayüz boş başlangıçta "Başlangıç tarihi okunamadı" der. Yakalayan test: `Kopru_yaniti_alan_adlari_…` (Excel dosyaları depoya konmadığı için dosya tabanlı test yok; kullanıcının iki dosyasının XML'i elle incelendi, sağlamdı).
- Test: xUnit `TakvimSablonTests` (gidiş-dönüş, 18 tarih yazımı), SqlTests vekil adı, arayüz senaryoları `atanan_sirala_vazgec`, `havuz_hedef_arama`, `talep_eden`, `takvim_xlsx_sablon`. `tools/kontrol_tarama.py` içindeki `re.search` argüman hatası düzeltildi.
- Oturum devir notu: yapıldı = kod + testler + belgeler; yapılacak = CI sonucu, gerçek sunucuda `docs/test-dilim-45.md`.
### Dilim 44 – CANLI'da sade Sistem sayfası (2026-11-30) — dal `dilim-44-canli-sade`
- Neden: sistem CANLI'ya geçtikten sonra "Canlıya geçiş" kartı "Ortam şu an TEST: Eksik" ve pasif düğme gösteriyordu (yanıltıcı); Eski veri sekmesi artık işe yaramıyor.
- Arayüz: ortam CANLI ise kart tek satır ("Sistem CANLI ortamda…"); TEST'te eski kontrol listesi aynen. Ayarlar › **Eski veri** sekmesi ve `004_eski_veri.js` kaldırıldı. Köprü komutları (`eskiVeriDenetle` vb.) sunucu tarafında kaldı; arayüzde kullanılmayan komut olarak bilgi satırı verir.
- Test: `ui_senaryo.py` yeni senaryo `canli_sade`.
- Oturum devir notu: yapıldı = kod + senaryo + yerel kontroller; yapılacak = kılavuz 8.8, PR, CI.
### Dilim 43 – Denetim Merkezi / çift katmanlı işlem günlüğü (2026-11-30) — DEVAM EDİYOR (dal `dilim-43-olay-log`, main'den)
- Neden: günlük yalnız veri değişikliklerini kaydediyordu; giriş/çıkış, zaman aşımı, hassas okuma (rapor evrakı), dışa aktarım, yetkisiz deneme ve arayüz hareketleri izlenmiyordu. Prototip (`İşlem Günlüğü – Denetim Merkezi`) bire bir uygulandı.
- SQL göç **028** (sınanmadı: SQL Server gerekir; CI `DenetimTests`): `gorev.olay_log` (değiştirilemez; UPDATE reddedilir, DELETE yalnız saklama temizliği oturum bayrağıyla), `fn_denetim_alan`, `sp_olay_yaz` (kullanıcıyı sunucu yazar; kayıtsız hesap yalnız OTURUM), `sp_denetim_liste` (iki katmanın birleşimi; `@ac` açılışı `LOG_GORUNTULE` yazar), `sp_denetim_ozet`, `sp_denetim_kapsam` (veri yazan yordamların islem_log kapsamı), `sp_olay_temizle` (OLAY_SAKLAMA_AY, varsayılan 12 ay; yalnız Yönetici; islem_log'a dokunmaz). Eksik izler kapatıldı: `sp_bildirim_okundu` → `BILDIRIM_OKUNDU` (islem_log); `sp_rapor_evrak` → `RAPOR_EVRAK_AC` (olay_log, sunucuda: arayüzü atlayan çağrı da kayda geçer).
- C#: `DenetimService` + `DenetimCommands` (6 yeni köprü komutu: `denetimListe`, `denetimOzet`, `denetimKapsam`, `olayTemizle`, `olayToplu`, `oturumBildir`). Merkezi **olay kancası** `Bridge`'de: başarılı `izinListe/raporListe/analizPersonel/analizPersonelDetay` (OKUMA), `matrisExcel/analizExcel/dosyaKaydet` (DISA_AKTARIM; iptal edilen kayıt yazılmaz), her komutta 50023/50024/50030/50031 reddi (YETKI_HATASI/DOGRULAMA). Oturum: `OTURUM_AC`, `YETKISIZ_GIRIS`, `BAGLANTI_HATA` (sürüm reddi), `ZAMAN_ASIMI` (`uygulamaKapat neden=zamanAsimi`), `OTURUM_KAPAT` (pencere kapanışı). `GorevException.Numara` eklendi. Olay yazımı en iyi çabadır, komutu bozmaz; aynı olay 10 sn içinde tekrar yazılmaz.
- Arayüz: Ayarlar › İşlem Günlüğü = Denetim Merkezi (`004_denetim.js`, `css/dn.css`): 5 KPI kartı (tıklayınca süzer), 3 sekme (Alan & Kapsam Haritası / Veri Değişiklikleri / Kullanıcı Hareketleri), 8 alanlı kapsam haritası, tarih+alan+tip+arama süzgeci, gruplu/düz liste, ayrıntı penceresi (KVKK + sunucu zarfı), CSV. Tıklama yakalama (`004_denetim_olay.js`): düğme/sekme/liste ADLARI 10 sn'lik yığınla `olayToplu` ile gider; girilen değerler ve tablo içerikleri toplanmaz; Denetim Merkezi'nin kendi tıklamaları yazılmaz; boşta kapanışta bekleyen olaylar önce gönderilir. Eski `ayarGunluk` kaldırıldı.
- Testler: xUnit `DenetimTests` (alan eşleme, hata sınıfı, yığın doğrulama, oturum; SQL'siz), SqlTests `DenetimTests` (8 test: değiştirilemezlik, yetki, birleşik liste, özet, kapsam denetimi, bildirim izi, saklama temizliği, alan haritası) + `IzinRaporTests`'e evrak izi; arayüz senaryoları `denetim_merkezi`, `denetim_yetki`, `olay_yakalama`, `olay_zaman_asimi_sirasi` (+`zaman_asimi` neden kontrolü); mutasyonla duyarlılık doğrulandı.
- Bilinen: `logIslemTurleri` komutu arayüzde artık kullanılmıyor (denetim "bilgi"); sonraki temizlikte silinebilir. islem_log kayıtlarında `yordam` sütunu yok (gösterimde işlem kodu).
- Oturum devir notu: yapıldı = tüm kod/test/belge, yerel denetimler yeşil; yapılacak = CI sonucu, gerçek sunucuda `docs/test-dilim-43.md`.
### Dilim 42 – Tek yapılandırma dosyası (2026-11-29) — DEVAM EDİYOR (dal `dilim-42-tek-json`, main'den)
- Uygulama klasöründeki iki dosya (`Gorevlendirme.baglanti.json` + `Gorevlendirme.pencere.json`) tek dosyada birleşti: `Gorevlendirme.baglanti.json` = `{server, database, encrypt, trust, pencere:{X,Y,W,H}}`. Bağlantıyı yazmak/silmek konumu bozmaz, konumu yazmak/kaldırmak bağlantıyı bozmaz; ikisi de boşalınca dosya silinir.
- Geriye dönük uyum: eski `Gorevlendirme.pencere.json` varsa konum oradan okunur; bir sonraki yazmada (bağlantı kaydı ya da iğneleme) yeni dosyaya taşınır ve eski dosya silinir. Eski exe sürümleri yeni dosyayı okuyabilir (fazla `pencere` anahtarı yok sayılır). `Ozluk.baglanti.json` Özlük'ün dosyasıdır, dokunulmaz (yalnız okunur).
- Neden JSON'da: iğnelenen konum "tüm kullanıcılar için varsayılan"dır ve exe klasöründen dağıtılır; kişisel konum tarayıcı depolamasında kalır.
- Testler (`BaglantiYapilandirmaTests`): koruma, silme, eski dosya göçü (3 yeni). C# derlemesi/testi CI'da.
- Oturum devir notu: yapıldı = Dilim 42; CI sonucu bekleniyor.
### Dilim 41 – Tarih seçici ve bildirim katman düzeltmesi (2026-11-29) — DEVAM EDİYOR (dal `dilim-41-secici-katman`, main'den)
- Hata: açılır pencerelerdeki (talep/izin/rapor/uzatma vb.) tarih alanlarında 📅 seçici pencerenin altında kalıp görünmüyordu. Neden: seçici (`.tsp`) z-index 2000, pencere perdesi (`.perde`) 8000. Çözüm: seçici 9500. Aynı nedenle pencere açıkken bildirimler (`.toast`, z-index 9) de perdenin altında kalıyordu: 9600'e alındı (bağlantı kutusu 9000, boşta uyarısı 99999 aynen).
- Katman sırası (alttan üste): sayfa içeriği < Haftalık Özet çekmecesi 901 < Analiz çekmecesi 130… < pencere perdesi 8000 < bağlantı kutusu 9000 < tarih seçici 9500 < bildirim 9600 < boşta uyarısı 99999. Takvim ekranının kendi modalları (z 50) seçicinin altındadır.
- Yeni senaryo `tarih_secici_katman` (`tests/ui/ui_senaryo.py`): seçicinin ve bildirimin pencerenin ÜSTÜNDE olduğunu, ortadaki noktada `elementFromPoint` ile doğrular; eski z-index'lerle kırmızıya döndüğü görüldü.
- Oturum devir notu: yapıldı = Dilim 41. Yapılacak = yok (gerçek sunucuda kabul: Murat).
### Dilim 40 – Yetki haritası ve takvim etiket testleri (2026-11-29) — DEVAM EDİYOR (dal `dilim-40-yetki-matrisi`, Dilim 39 dalından)
- Yeni `tools/yetki_haritasi.py` (CI): 86 yordamın denetim sınıfı (42 yalnız Yönetici, 38 rol/kapsam, 6 kimlik; 0 denetimsiz yazan), C#'ın çağırdığı her `gorev.*` nesnesinin SQL'de tanımlı olduğu; otomatik üretilen `docs/YETKI-HARITASI.md`. (T-SQL çalıştırılmaz; derin doğrulama `YetkiMatrisiTests` — CI `sql`.)
- `TakvimTests`: zaman (TAM/ÖÖ/ÖS) ve tür (Resmi/İdari/Akademik) etiket çevirisi için 12 veri satırlı test (şablon ve elle yazım).
- Oturum devir notu: yapıldı = Dilim 40. Kontrol aşaması kapsamı tamam; kalan: gerçek sunucuda kabul listeleri (Murat, hafta içi) ve CSS/ölü kod ikinci tur (isteğe bağlı).
### Dilim 39 – Arayüz işlevsel senaryo testleri (2026-11-29) — DEVAM EDİYOR (dal `dilim-39-senaryo`, Dilim 38b dalından)
- Yeni `tests/ui/ui_senaryo.py` (CI `arayuz` akışında): sahte köprü + çağrı kaydı ile 9 senaryo davranışı doğrular: Bekleyen Talepler (Ayarlar sekmede değil/⚙ düğmesi var, Tümü yok, Atanmış ilk, İzin Onayları filtresi), 20 dk zaman aşımı (Sorumlu/Saha kapanır, Yönetici kapanmaz; sahte saatle), Akademik Takvim ÖÖ+ÖS çapraz hücre, Şablon Yükle (önizleme, hatalıyken Onayla kapalı, onaysız yazma yok, onayla takvimUygula), Analiz kokpiti (5 KPI, 4 alt sekme, ağaç, kırılım yerleşkeleri, çekmece, Esc, ▾ süzgeç), Sorumlu gizlilik rozeti, Görevi Yönet (5 sekme), vekâlet alanı.
- Doğrulama: zaman aşımı sınırı 25 dk yapılınca senaryo kırmızıya döndü (test duyarlı).
- Oturum devir notu: yapıldı = Dilim 39 senaryoları. Yapılacak = Dilim 40: C# birim test boşlukları, rol × komut matrisi karşılaştırması.
### Dilim 38b – Ölü kod ve kullanılmayan CSS temizliği (2026-11-29) — DEVAM EDİYOR (dal `dilim-38b-olu-kod`, Dilim 38 dalından)
- Arayüzden 15 kullanılmayan üst düzey ad silindi (takvim prototip kalıntıları, İzin sekmesi taşıması sonrası `izinDurum*`, `bosSayfa`, `havuzSeviyeAd`, `talepKisiGun`, `HZ_AG`) ve `head.txt`'ten 21 kullanılmayan CSS sınıfı (`.tk3`, `.takbar`, `.hv-izgara`, `.araccubuk`, Görevi Yönet taslak kalıntıları vb.).
- Tarayıcı düzeltmesi: `...ad` yayılım kullanımı artık "kullanılıyor" sayılır (`HZ_VARSAYILAN` yanlış alarmı).
- Oturum devir notu: yapıldı = 38b silmeleri + tarayıcı düzeltmesi. Yapılacak = Dilim 39 işlevsel senaryo testleri, Dilim 40 test boşlukları.
### Dilim 38 – Kontrol aşaması 1: yapı taraması (2026-11-28) — DEVAM EDİYOR (dal `dilim-38-kontrol`, main'den)
- Yeni `tools/kontrol_tarama.py` (CI `arayuz`/denetim işinde): üst düzey JS ad çakışması, tanımsız satır içi işleyici, göç zinciri (numara, sürüm kaydı, dbo dokunuşu) kesin hata sayılır; kullanılmayan ad/CSS/SQL nesnesi bilgi verir.
- `docs/KONTROL-RAPORU.md` açıldı (bulgular K-1…K-5). Düzeltme: `tools/kilavuz/mock_kopru.py` geçersiz kaçış (`\o`).
- Oturum devir notu: yapıldı = A1–A3, A5, B2, C1, D1–D3, E1, E3 taramaları, tam duman koşusu başlatıldı. Yapılacak = tam duman sonucunu rapora işle; Dilim 38b: kesin ölü JS adlarını sil (K-2); Dilim 39: işlevsel senaryo testleri (test-dilim-32…37 listelerinin Playwright karşılığı); Dilim 40: test boşlukları (F1/F3). Silme/üstüne yazma yok: şüpheli CSS (K-3) Murat onayıyla.
### Dilim 37 – Takvim şablonu okuma düzeltmesi (2026-11-28) — DEVAM EDİYOR (dal `dilim-37-sablon-okuma`, Dilim 36 dalından)
- Hata: Akademik Takvim > Şablon Yükle, uygulamanın kendi "Excel Şablonu İndir (CSV)" dosyasını okuyamıyordu. Neden: şablon başlığı `Tatil_Turu` sütun olarak bulunmuyordu (tür hep Resmi sanılırdı) ve şablonun yazdığı `İdari & Kurumsal Tatil`, `Öğleden Sonra (ÖS)`, `Öğleden Önce (ÖÖ)` etiketleri tanınmadığı için sunucu önizlemede hata veriyordu.
- Çözüm (`TakvimCozumleyici`): tür ve zaman çevirisi etiketleri içeriğe göre tanır (idari/kurumsal → İdari, akademik → Akademik, "(ÖS)/(ÖÖ)" ve "Öğleden …" → ÖS/ÖÖ); `Tatil_Turu` başlığı tür sütunu sayılır; yıllık izin sütunu yoksa açıklamada "kesilecek" geçiyorsa yıllık işaretlenir. Yeni test: `Uygulamanin_kendi_sablonu_okunur_…`. (Dosya "2024_Takvim.xlsx" standart satır biçimiyle zaten okunuyordu; Python benzetimiyle doğrulandı, .NET ortamda yok.)
- Oturum devir notu: Dilim 37 yapıldı (CI testi bekleniyor).
### Dilim 36 – Analiz kokpiti (Ana Proje & Personel Analizi prototipi) (2026-11-28) — DEVAM EDİYOR (dal `dilim-36-analiz`, Dilim 35 dalından)
- Analiz ekranı prototipe göre yeniden kuruldu (yalnız arayüz; SQL/köprü değişmedi): üst kontrol (4 alt sekme, formül bilgisi, Excel'e aktar, tarih + Uygula, hızlı dönem Bu ay/Son 3 ay/Bu yıl/Geçen yıl, Ana Proje, Proje Sorumlusu için gizlilik rozeti); **5 KPI kartı** (Toplam adam-gün, Görev alan personel, Aktif ana proje, Kapasite doluluğu / dış saha payı, Tatilde çalışma; sürükle-bırak sıralama, sıra tarayıcıda saklanır); açılır **Görsel efor ve kapasite paneli** (ana proje bazlı Merkez–Dış saha yatay çubukları, SVG sütun grafiği: Alt proje/Faaliyet ↔ Personel, ipuçları).
- **Proje adam-gün** ağacı (ana → alt → faaliyet; % pay, ilk → son tarih, kişi, gün, talep, adam-gün; Tümünü aç/daralt), **Proje kırılımı** (ana → alt ["Genel" gizli] → yerleşke [🏢 Merkez / 🛰️ Saha] → personel, arama, dönem payı), **Personel kapasite ve efor** (kapasite çubuğu görev/izin/rapor/müsait, doluluk rozeti, bölüm ve arama süzgeci), **Arşiv** (düz / projeye göre / personele göre gruplama). Excel tarzı **▾ sırala ve süz** menüleri (Proje ve Personel tabloları). Personel satırına tıklayınca **sağdan çekmece**: dönem günlük zaman çizelgesi (TAM/ÖÖ/ÖS/İZİN/RAPOR/TATİL/TATİL+1/MÜSAİT) + görev tablosu. Koyu temaya uyumlu.
- Sapmalar (bilinçli, veritabanında karşılığı yok): Merkez/Saha ayrımı yerleşke adından (adında "Merkez" ya da "Gölbaşı" geçen = Merkez); KPI'da önceki dönem farkı yok; kapasite doluluğu = görev günü ÷ (görev + izin + rapor + müsait) (yalnız Yönetici; Sorumlu'da "—"); ağaç satırlarındaki kişi sayısı ayrık sicil sayısıdır.
- Oturum devir notu: Dilim 36 yapıldı (sınanmadı: gerçek veriyle görünüm); on madde tamam.
### Dilim 35 – Görev / Durum Detayı + Görevi Yönet ekranı (2026-11-28) — DEVAM EDİYOR (dal `dilim-35-gorev-yonet`, Dilim 34 dalından)
- **Görev / Durum Detayı** (Haftalık Özet'te görev kartına tıklama) "Görevi Yönet" prototipindeki düzene alındı: rozetler (talep kodu + durum), `detay-tablo` (Talep, Ana Proje › Alt Proje, Faaliyet, Yerleşke, Tarih & Efor (aralık · gün · adam-gün), Saat, Proje sorumlusu, Görev Metni), "Atanan Personel Kadrosu (N Kişi)" kutusu (✓ Uygun / izin-rapor çakışması rozeti), **⚙️ Görevi Yönet** düğmesi.
- **Görevi Yönet ekranı** prototipe göre yeniden kuruldu: üst satır (Geri dön, Özeti Kopyala / .eml Taslağı, Aynı Ekiple Devam Talebi), özet şeridi (kod, durum, proje yolu, yerleşke, tarih/efor, saat, sorumlu, mod rozeti) ve 5 sekme: **Görev Bilgileri & Konum** · **Süre & Gün Planı** · **Personel Kadrosu & İkame** · **Devir, Erken Bitirme & İptal** (iptal tehlike kutusunda) · **Geçmiş & Onaylar**. Haftalık Özet'te tam sayfa olarak matrisin yerine açılır; **Bekleyen Talepler > Yönet…** aynı ekranı açar (tek bileşen).
- Yeni: **Özeti Kopyala / .eml** (panoya kopyala, .eml kaydet) ve **Aynı Ekiple Devam Talebi** (kaynak görevin proje/yerleşke/saat/ekip önerisiyle sonraki Pazartesi'den 5 iş günü için TASLAK talep).
- Sapma (bilinçli): prototipteki "taslak + canlı etki bandı + tek seferde uygula" modeli yok; mevcut sunucu kurallarına uygun olarak her sekmedeki form kendi işlemini uygular (revize, ikame, devir, erken bitir, iptal). Eski "⏱ Süre uzat / Revize" kartı düğmesi kalktı (Süre & Gün Planı sekmesi).
- Oturum devir notu: Dilim 35 yapıldı; kalan Dilim 36 (Ana Proje & Personel Analizi prototipi).
### Dilim 34 – Vekâleten talep, takvim ÖÖ/ÖS, şablon yükleme (2026-11-28) — DEVAM EDİYOR (dal `dilim-34-vekalet-takvim`, Dilim 33 dalından)
- **Vekâleten talep (SQL 027):** Proje Sorumlusu, talep formunda kendi adı otomatik gelirken istersen başka bir Proje Sorumlusu adına talep açabilir (talep sahibi o kişi olur; vekil yalnız Sorumlu rolündeki biri olabilir, aksi `dogrulama`). Gerçek açan hesap `acan_hesap`'ta kalır; açan kişi talebi listede görür ve taslağını düzenler (`sp_talep_kaydet/listele/getir/atanan_adlar`). `sp_rol_personel` Sorumlu'ya SORUMLU listesini de verir. Sınanmadı: `Sorumlu_baska_sorumlu_adina_vekaleten_talep_acar`.
- **Akademik Takvim ÖÖ + ÖS:** Aynı güne ayrı ayrı eklenen öğleden önce ve öğleden sonra kayıtlarının ikisi de görünür (aynı türse tam gün görünümü, farklı türse iki renkli çapraz; ipucunda ikisi). Güne tıklayınca açılan pencerede "diğer yarım günü ekle / düzenle" düğmesi: ikinci yarım artık birincinin üzerine yazılmaz.
- **Şablon Yükle (önizlemeli):** Akademik Takvim üst çubuğunda yeni düğme; CSV/TXT/Excel yüklenir → önizleme tablosu (yeni/güncellenecek/aynı/hatalı, `takvimOnizle`) → "Onayla ve takvime ekle" (`takvimUygula`). Hatalı satır varsa ekleme yapılmaz.
- Oturum devir notu: Dilim 34 yapıldı; kalan Dilim 35 (Görevi Yönet prototipi: Görev/Durum Detayı + Görev Yönetim ekranı, Bekleyen Talepler Yönet düğmesi), Dilim 36 (Ana Proje & Personel Analizi prototipi).
### Dilim 33 – Sekme düzeni, zaman aşımı, simge (2026-11-28) — DEVAM EDİYOR (dal `dilim-33-sekme-duzeni`, Dilim 32 dalından)
- **Ayarlar** sekme şeridinden kalktı; üst çubukta **⟳ Yenile** yanında **⚙ Ayarlar** düğmesi (her rolde).
- **Bekleyen Görev Talepleri → Bekleyen Talepler.** Alt sekmeler: **Atanmış** (ilk, varsayılan) · Bekleyen · Revize & İkame (Yönetici) · **İzin Onayları** (Yönetici; eski üst sekme buraya taşındı, vekâleten izin/rapor girişi yönlendirmesi de buraya gelir). **Tümü** kaldırıldı. Sekme rozeti izin onaylarını da sayar.
- **20 dk boşta zaman aşımı:** Sorumlu ve Saha rollerinde (Yönetici yetkisi olan muaf) 20 dk fare/klavye/dokunma yoksa uygulama kapanır; 19. dakikada uyarı. Yeni köprü komutu `uygulamaKapat`.
- **Uygulama simgesi:** gönderilen simge (lacivert kare; takvim, takım elbiseli kişi, onay işareti) `src/Gorevlendirme.App/uygulama.ico` olarak exe ve pencere simgesi.
- Oturum devir notu: Dilim 33 yapıldı; kalan Dilim 34 (vekâleten talep, takvim ÖÖ/ÖS izin görünürlüğü, takvim şablon yükleme+önizleme), 35 (Görevi Yönet prototipi), 36 (Analiz prototipi).
### Dilim 32 – Süre uzatmada otomatik atama + tarih seçici (2026-11-28) — DEVAM EDİYOR (dal `dilim-32-uzatma-atama`, Dilim 31 dalından)
- **SQL 026:** `sp_revize_uygula` artık uzatmayla eklenen günlere, görevde zaten aktif atamalı kişileri otomatik atar (aynı dilim). Atlananlar: onaylı izin/aktif rapor günü, başka görevde aktif atama (kimse çıkarılmaz), gün kapasitesi. Atananlara `GOREV_UZATILDI` bildirimi; log `REVIZE_OTO_ATAMA`. `sp_revize_iste` sonucu `uyari` ile "X atama yapıldı; Y yapılamadı" özetini döner, arayüz bunu bildirimde gösterir. Haftalık Özet atamalardan okuduğu için yeni günler hemen yansır. Sınanmadı (SQL Server): `RevizeTests.Sure_uzatma_...`.
- **Tarih seçici:** "Yeni son tarih" kutusunda yer tutucu yoktu, bu yüzden 📅 seçici eklenmiyordu; düzeltildi. `tools/arayuz_denetim.py`: tarih kutusunda `GG.AA.YYYY` yer tutucusu yoksa CI kırılır (yeni tarih alanı seçicisiz kalamaz).
- Oturum devir notu: yapıldı (026, servis, arayüz, test, denetim, belgeler); kalan: CI + PR #40.
### Dilim 31 – Test altyapısı (2026-11-28) — DEVAM EDİYOR (dal `dilim-31-test-altyapi`, Dilim 30 dalından)
Amaç: "düğme var, işlev yok / ekran hiç açılmıyor" türü hataları dilim teslim edilmeden CI'da yakalamak.
- `tools/arayuz_denetim.py` (+ kendi testi `tools/test_arayuz_denetim.py`): arayüzün çağırdığı her köprü komutu C#'ta kayıtlı mı, C# komutları `docs/ARAYUZ.md`'de belgeli mi, arayüzün gönderdiği alan adları işleyicinin okuduklarıyla uyuşuyor mu. İlk koşuda 131 çağrı / 105 komut: 0 hata.
- `tools/arayuz_lint.py` + `tools/lint/` (ESLint 9, yalnız geliştirme/CI): tanımsız değişken, tanımlanmadan kullanım (TDZ), yinelenen anahtar, ulaşılamaz kod… Eski bilinen bulgular `tools/arayuz_lint_taban.json`'da; taban dışı bulgu hata.
- `tests/ui/ui_duman.py` (Playwright, sahte köprü `tools/kilavuz/mock_kopru.py`): 3 rol × her sekme × görünür düğmelere tek tek basılır; `pageerror`, konsol hatası ve JS hatası gibi görünen hata-toast'ı yakalanır (Dilim 29'daki Revize&İkame TDZ hatası eski kodla denendi ve yakalandı). Gürültü tabanı `tests/ui/duman_taban.json` (şu an boş).
- `YetkiMatrisiTests`: "yalnız Yönetici" işaretli her yordam, Sorumlu ve Saha'ya (tüm parametreler NULL olsa da) önce yetki hatası vermeli. Yeni yönetici yordamında yetki denetimi unutulursa kırılır.
- `.github/workflows/arayuz.yml` (`denetim`, `duman` işleri); `docs/KABUL-LISTESI.md` (rol × sekme elle kabul listesi).
- Kılavuz ekran görüntüsü betiği sahte köprüyü `mock_kopru.py` modülünden alır (davranış değişmedi).
### Dilim 30 – Yedi düzeltme (2026-11-28) — DEVAM EDİYOR (dal `dilim-30-yedi-duzeltme`, Dilim 29 dalından)
- **Havuz silme uyarısı:** efor 0 görünse de alt dalda (pasif/birleştirilmiş gizli kayıtlar dahil) talep varsa silinemiyordu ve neden belirsizdi. Migration 025 `sp_havuz_sil`: eski araçtan taşınan geçmiş görev kayıtları artık silmeyi engellemez (bağ kopar, proje adı `proje_adi_eski`'de kalır); talep bağlıysa mesaj kaç talep olduğunu, kodlarını ve gizli alt kayıt sayısını yazar. Talep geçmişi korunur (pasife alın).
- **Geniş çalışma alanı:** içerik alanı üst çubukla aynı kenar boşluğuna (logonun solu … Görünüm Geçişi'nin sağı) yayılır; 1500 px sınırı kalktı (Takvim/İzin prototipleri dahil).
- **Revize: süre uzat/kısalt:** Revize formuna "Yeni son tarih": uzatmada hafta sonu ve tatil günleri de dahil takvimdeki tüm günler eklenir (hafta sonu/tatilde de görev olabilir; bilgi satırı kaç hafta sonu/tatil günü olduğunu söyler), kısaltmada sonraki günler çıkar; atanmış kişi varsa Yönetici için "erken bitir" uygulanır (onay sorulur). (Sunucu gün listesini zaten destekliyordu; yalnız arayüz eklendi.)
- **Haftalık Özet görev penceresi:** "⏱ Süre uzat / Revize" düğmesi Revize formunu doğrudan açar (Yönetici).
- **Takvim ipucu:** salt okunur kullanıcıda (Sorumlu/Saha) "Tatil eklemek için tıklayın" yalnız Yönetici'ye gösterilir; boş günde ipucu çıkmaz, tatil günü ayrıntısı çıkar.
- **Yenile = yetki/rol de:** Yenile (ve 30 sn otomatik yenileme, açık pencere/giriş yokken) kimlik, rol ve görünümleri yeniden okur; değişiklik varsa kabuk yeniden kurulur — uygulamayı kapatıp açmaya gerek kalmaz. Kayıttan düşen kişi yetkisiz ekrana geçer.
- **Haftalık Özet:** görev kartında Alt Proje doğrudan görünür ("↳ Alt Proje"; "Genel" gizli; kompakt/yarım gün kartlarında "Ana › Alt").
- **İletişim varsayılan açık:** Bekleyen Görev Talepleri kartlarında iletişim bilgileri otomatik yüklenip açık gelir; düğme gizle/göster yapar, kapatılan kart yeniden açılmaz.
- SQL 025 SINANMADI (CI SqlTests: `Havuz_birlestirme_…` genişletildi).
### Dilim 29 – Dört düzeltme (2026-11-28) — DEVAM EDİYOR (dal `dilim-29-dort-duzeltme`, Dilim 28 dalından)
- **Revize & İkame Uyarıları açılmıyordu:** `liste()` içinde `sekmeSatiri` const'u tanımından önce çağrılıyordu (TDZ hatası, ekran hiç çizilmiyordu). Çağrı tanımdan sonraya alındı.
- **Haftalık Özet hızlı (hazır) görünümler:** odak etkinken odağa uymayan personel satırı gizlenir (uyan hücreler vurgulu, kalanlar soluk); "Gölbaşı Saha Odak" yerleşke adını Türkçe/büyük-küçük harf duyarsız "içerir" ile eşler (ör. "Ankara Gölbaşı"); hazır görünüm seçilince araç çubuğu süzgeçleri (bölüm, proje, yerleşke, arama, personel süzgeci) varsayılana döner; odak sonucu boşsa açıklayıcı mesaj.
- **Akademik Takvim Excel/CSV şablonu inmiyordu:** WebView2'de `<a download>` çalışmıyordu. Yeni `dosyaKaydet` komutu (C# kayıt penceresi, yalnız .csv/.txt, 5 MB sınır); aynı yöntem izin/rapor arşivi CSV'si ve eski veri raporunda da kullanıldı.
- **Kullanıcı Yetki › Saha Personeli istisnası:** "Saha personeli listesine ekle" onay kutusu (varsayılan işaretli). Migration 024: `kullanici_yetki_istisna.saha_listede`; işaret kalkınca kişi saha ekranlarını kullanır (erişim sürer) ama saha personeli listelerinde (haftalık özet, atama adayları, öneri, sayaç) görünmez; istisna satırında "⊘ Listede değil" rozeti.
- SQL 024 SINANMADI (CI SqlTests: `Istisnada_saha_listesine_ekle_…`). Önceki dilimin 023'ü ile birlikte şema 24.
### Dilim 28 – Haftalık Özet'ten görev yönetimi, atanmış talepte proje bağlamı (2026-11-27) — DEVAM EDİYOR (dal `dilim-28-ozet-yonetim`, Dilim 27 dalından)
- Madde 2: Haftalık Özet'te görev kartı → "⚙ Görevi yönet" (yalnız Yönetici): mevcut talep yönet paneli pencerede açılır (kişi çıkar, ikame, sorumlu devri, revize [metin/saha notu/saat/gün başına kişi], erken bitir, iptal). Kapanınca matris yenilenir.
- Madde 6: panele "Proje bağlamı…" (yalnız Yönetici): Ana › Alt › Faaliyet › Yerleşke havuzdan seçilir ya da yazılır. Migration 023 `sp_talep_proje_degistir` + `talepProjeDegistir`: yalnız KISMEN/TAMAMEN_ATANDI talep; atama/gün korunur, efor yeni yolda sayılır, kişilere ve sorumluya bildirim (`PROJE_DEGISTI`), audit log `TALEP_PROJE_DEGISTI`. Görev metni/saha notu/süre uzatma-kısaltma zaten Revize ve Erken bitir ile Yönetici'ce doğrudan uygulanır.
- SQL 023 SINANMADI (CI SqlTests: `Proje_baglami_atanmis_talepte_…`).
### Dilim 27 – Havuz birleştirme/taşıma düzeltmeleri, efora göre silme (2026-11-27) — DEVAM EDİYOR (dal `dilim-27-havuz-duzeltme`, Dilim 26 dalından)
- Migration 022: `sp_havuz_birlestir` artık kaynağa bağlı talepleri ve geçmiş görevleri (efor) hedefe aktarır, önceki birleştirmeleri hedefe yönlendirir (eskiden talepler pasif kaynakta kalıp efor eski faaliyet/yerleşke altında görünüyordu — madde 4a/4b'nin kök nedeni olarak değerlendirildi). Onarım betiği: mevcut birleştirilmiş kayıtlara bağlı talep/geçmiş görevler hedefe çekilir.
- Yeni `sp_havuz_sil` + `havuzSil` komutu: efor/talep/geçmiş görev bağı olmayan kayıt (alt dalı ve ona birleştirilmiş boş kaynaklarla) kalıcı silinir; bağlı kayıt varsa reddeder → pasife alın. Arayüzde 🗑 Sil yalnız efor = 0 satırda görünür.
- Arayüz: ⇄ Birleştir her seviyede görünür (eskiden yalnız yaprak/mükerrer); ↗ Taşı penceresi hedefte aynı adlı kayıt bulursa uyarır ve Birleştir'e döner (madde 4c).
- Not: yerleşke taşımanın kendisi (`sp_havuz_tasi`) doğruydu; "eski faaliyette kalıyor" şikâyetinin birleştirmedeki talep bağlantısından geldiği varsayıldı — Murat'ın sınamasında hâlâ görülürse kayıt numaralarıyla bildirilmeli. SINANMADI (CI).
### Dilim 26 – Görünürlük, Yenile, talep arama (2026-11-27) — DEVAM EDİYOR (dal `dilim-26-gorunurluk-yenile`, Dilim 25 dalından)
- Madde 1: Akademik Takvim sekmesi Proje Sorumlusu ve Saha'da da görünür, salt okunur (ekle/düzenle/sil/toplu/CSV düğmeleri ve gün tıklaması yok; "Salt okunur" rozeti). Sunucu yazma yordamları zaten Yönetici ister (50023).
- Madde 3: Yenile düğmesi rol önbelleğini temizler, sayaçları ve etkin sayfanın tüm verisini yeniler; otomatik yenileme açık pencere (`.perde`, takvim modalı) ya da yazılan alan varken atlanır.
- Madde 7: Bekleyen Görev Talepleri'nde kalıcı arama kutusu (talep no, proje, alt proje, faaliyet, konum, sorumlu, atanan personel; Türkçe büyük/küçük duyarsız; yazarken odak kalır); İletişim düğmesi artık koşulsuz görünür/aktif. SQL/komut değişmedi. SINANMADI (CI).
- Sıradakiler: Dilim 27 (madde 4–5 havuz), Dilim 28 (madde 2 ve 6 Haftalık Özet'ten yönetim + atanmış görev düzenleme).
### Dilim 25 – İzin ve Sağlık Raporu ekranı prototipi (2026-11) — DEVAM EDİYOR (dal `dilim-25-izin-prototip`, Dilim 24 dalından)
- Murat'ın "Personel İzin ve Sağlık Raporu Yönetimi" prototipi %100'e yakın uygulandı (yalnız arayüz; SQL/komut değişmedi). `004_izin_rapor.js` baştan yazıldı; prototip CSS'i `tools/proto_css.py` ile `.izv` altına kapsanarak `ui-src/css/izv.css`, uyarlamalar `izv_uyum.css`.
- **Yönetici:** KPI kartları (istemcide hesaplanır), 3 sekme: İzin onayları (arama + durum/tür süzgeci, gün rozetleri, Onayla/Reddet/Erken dönüş-kısalt/İzni iptal pencereleri, çakışma kararı penceresi), Sağlık raporları ve ikame uyarıları (ikame bandı + evrak inceleme/düzeltme/iptal penceresi), Arşiv (birleşik liste + CSV). Vekaleten pencere: izin / rapor sekmeli, kişi aramalı.
- **Sorumlu / Saha:** yan yana izin talebi ve rapor beyanı kartları (zaman dilimi kartları, canlı net izin süresi, Saha'da görev çakışma uyarısı, dosya adı önizlemesi) + kişisel kayıt tablosu; Saha'da Görevlerim tablosu.
- Erken dönüş penceresi gün işaretiyle çalışır ama sunucu yalnız "yeni son gün" bildiğinden yalnız sondaki günler kısaltılabilir (`izinKisalt`); hepsi kalkarsa `izinGeriCek`.
- Bilerek yok: rol/tema düğmesi, kalan yıllık izin, hastane alanı, ağ arşiv yolu, örnek/hatalı dosya düğmeleri (bkz. docs/test-dilim-25.md). Kılavuz Bölüm 10 ve ekran görüntüleri (12–12e) güncellendi. SINANMADI (CI).
### Dilim 24 – Akademik ve Kurumsal Takvim prototipi (2026-11) — DEVAM EDİYOR (dal `dilim-24-takvim-prototip`, Dilim 23 dalından)
- Murat'ın "Akademik ve Kurumsal Takvim Yönetimi" prototipi %100'e yakın uygulandı: üst başlık + yıl seçici, KPI kartları, renk lejantı, 3×4 yıllık matris (HFT, hafta sonu gül tonu, çapraz yarım gün), hover ipucu, liste (arama + tür süzgeci), kesinti bandı, tekil/toplu/silme pencereleri, CSV şablonu. Tema anahtarı yok (uygulama teması geçerli; koyu temada prototipin koyu paleti).
- Prototip CSS'i `tools/proto_css.py` ile `.tkv` altına kapsanarak `ui-src/css/tkv.css`'e üretildi; uyarlamalar `tkv_uyum.css`. `build.py` `css/*.css` dosyalarını ekler.
- `021_takvim_akademik.sql`: üçüncü tür **AKADEMIK** (kontrol kısıtı, kaydet/önizle, özet `akademik_gun`); C# `TurCevir` "akademik" kabul eder.
- Sunucu kaydı aralıktır; ekran gün gün çizer, listede aralık satırı gösterir. Toplu aralık eklemede "hafta sonlarını hariç tut" ardışık iş günlerini tek kayda toplar.
- Eski "yönetim penceresi" ve tür seçtirmeli tarama akışı kaldırıldı; dosya (.xlsx/.csv) artık yapıştırma kutusuna satır olarak dökülür. SINANMADI (CI).
### Dilim 23 – Havuzda kayıt taşıma (2026-11) — DEVAM EDİYOR (dal `dilim-23-havuz-tasi`, Dilim 22 dalından)
- `020_havuz_tasi.sql` / `sp_havuz_tasi` + komut `havuzTasi` + satırda **↗ Taşı** penceresi. Yapraklar (Yerleşke) seviye değiştirmez, talepler bozulmaz.
- Yapılabilen taşımalar: Yerleşke → başka Faaliyet; Faaliyet → başka Alt Proje ya da doğrudan Ana Proje ("Genel" aracı otomatik); Alt Proje → başka Ana Proje ya da Ana Proje olarak; Ana Proje → başka Ana Projenin Alt Projesi (gerçek alt projesi yoksa; "Genel" araçları çözülür).
- Sınırlar: Ana Projenin gerçek alt projeleri varsa önce onlar taşınmalı (aksi halde 5 seviye olurdu). Aynı adlı kayıt hedefte varsa önce birleştirilir. SINANMADI (CI).
### Dilim 22 – Proje düzeltmeleri (2026-11) — DEVAM EDİYOR (dal `dilim-22-proje-duzeltme`, Dilim 21 dalından)
- `gorev_sifirla.sql`: proje havuzu satırları zaten siliniyordu (yapılandırma tabloları dışındaki her tablo); bunu kanıtlayan test eklendi: `Sifirla_proje_havuzu_kayitlarini_temizler`. Numara sayacı sıfırlanmaz (dbo_koruma DBCC'yi yasaklar; izin listesi yazılı onay ister). SINANMADI (CI).
- Proje Havuzu: alt projesiz ana proje desteği. "Genel" aracı Alt Proje kaydı ağaçta gizlenir, faaliyetler doğrudan ana projenin altında görünür; ana proje satırında **+ Faaliyet**; yeni ana projede Alt Proje alanı boş bırakılabilir (arka planda "Genel" açılır, şema değişmedi). Talep formunda "boşsa Genel" yazısı kaldırıldı.
- Eski veri aktarımı: `projeId`'siz/yetim atamalardaki serbest proje metni ("AİC/MCT Karapınar" = ad + lokasyon) artık eski projeye çözülür (ad birebir → ad+lokasyon → en uzun ad öneki + bilinen lokasyon); ayrı boş kök proje açılmaz, lokasyon Konum olur. Kuru çalıştırma raporu çözülen/çözülemeyen adları ayrı sayar. Birim testleri: `EskiAktarimTests`.
### Dilim 21 – Hafta Pazartesi başlar (2026-11) — DEVAM EDİYOR (dal `dilim-21-pazartesi`, Dilim 20 dalından)
- Denetim: matris, takvim ızgarası, SQL (DATEFIRST'ten bağımsız) ve C# hafta hesapları zaten Pazartesi başlangıçlıydı.
- Asıl açık: yerel `<input type="date">` seçicisi işletim sistemi dil ayarına göre haftayı Pazar/Cumartesi başlatabiliyordu. `tarihSeciciEkle` artık özel Pazartesi başlangıçlı takvim penceresi açar (Pzt…Paz, ay/yıl seçimi, Bugün/Temizle, Esc).
- Takvim (resmî tatil/özel gün) formu: başlangıç/bitiş alanları GG.AA.YYYY metin + 📅 seçici.
### Dilim 20 – Kullanıcı Yetki Yönetimi (2026-11) — DEVAM EDİYOR (dal `dilim-20-yetki`, Dilim 19 dalından)
**Oturum devir notu (her adımda güncelle):**
- Kaynak: Murat'ın "Kullanıcı Yetki Yönetimi" prototipi (26.11.2026).
- [x] 1. `019_yetki_kapsam_disi.sql` + `KadroService` + SqlTests testi
- [x] 2. `004_yetki.js` yeniden yazıldı + CSS (yt-*), eski sayfalar 004_kadro.js'ten kaldırıldı
- [x] 3. Ekran görüntüleri (02, 03, 28, 29), kılavuz bölüm 4, belgeler, test listesi
- [ ] 4. Push, CI, PR (taban dilim-19-hafta-ozet)

### Dilim 19 – Haftalık Özet matrisi (2026-11) — DEVAM EDİYOR (dal `dilim-19-hafta-ozet`, Dilim 18 dalından)
**Oturum devir notu (her adımda güncelle):**
- Kaynak: Murat'ın "Haftalık Özet – 7 Günlük Personel Durum Matrisi" prototipi (26.11.2026). Yalnız arayüz.
- [x] 1. `004_matris.js` yeniden yazıldı + CSS (hz-*)
- [x] 2. Ekran görüntüleri (11, 26, 27), kılavuz 8.4, belgeler, test listesi
- [ ] 3. Push, CI, PR (taban dilim-18-havuz-tablo)

### Dilim 18 – Proje Havuzu ağaç-tablo (2026-11) — DEVAM EDİYOR (dal `dilim-18-havuz-tablo`, Dilim 17 dalından)
**Oturum devir notu (her adımda güncelle):**
- Kaynak: Murat'ın "Proje / Görev Havuzu Yönetimi – Ağaç-Tablo Prototipi" HTML'i (25.11.2026).
- [x] 1. `018_havuz_efor.sql` + `havuzEfor` komutu + SqlTests testi
- [x] 2. `004_havuz.js` prototipe birebir ağaç-tablo (zincirli ekleme, mükerrer, Kısmi, birleştirme penceresi, düz liste, audit paneli) + `kurumsalcam` teması + ekran görüntüleri
- [x] 3. Belgeler, kılavuz, test listesi
- [ ] 4. Push, CI, PR (taban dilim-17-gorunum)

### Dilim 17 – Görünüm (2026-11) — DEVAM EDİYOR (dal `dilim-17-gorunum`, Dilim 16 dalından; PR sırası … → #22 → bu)
**Oturum devir notu (her adımda güncelle):**
- İstek maddeleri: 3, 4, 5, 6, 8, 9, 10 (24.11.2026 listesi). Yalnız arayüz.
- [x] 1. Ortak: pencere + tarih seçici, logo/filigran, CSS hizalama
- [x] 2. Sayfalar: 3 sütunlu özet, Yetki tek sütun, Günlük Ayarlar'a, Havuz/Takvim ayrı, Revize & İkame düğmesi
- [x] 3. Ekran görüntüleri, kılavuz, belgeler, `docs/test-dilim-17.md`
- [x] 4. Push, CI yeşil, PR #23
- [x] 5. Özet sütunu form özetiyle aynı satır düzenine getirildi (Murat 25.11.2026)
- [x] 6. Günlük kişi yazımı, Haftalık Özet ayrıntısı özet düzeninde, takvim düzenleme formu görünür (Murat 25.11.2026)

### Dilim 16 – Mantık ve matris (2026-11) — DEVAM EDİYOR (dal `dilim-16-mantik-matris`, Dilim 15 dalından; PR sırası … → #21 → bu)
**Oturum devir notu (her adımda güncelle):**
- İstek (Murat 24.11.2026, 16 madde): Dilim 16 = 1, 2, 7, 11–16; Dilim 17 = 3, 4, 5, 6, 8, 9, 10 (görünüm).
- [x] 1. `017_dilim16.sql` (sınanmadı; CI SqlTests), servis/komutlar, Dilim16Tests, TestDb.MigrateAsync (ufuk 3650 gün)
- [x] 2. Arayüz: Ata, atandı rozeti, Haftalık Özet, İzin/Rapor Bilgisi
- [x] 3. Belgeler, `docs/test-dilim-16.md`, kılavuz, ekran görüntüleri
- [x] 4. Push, CI yeşil (4/4), PR açıldı (taban dilim-15-takvim-havuz)
- [ ] Sonra: Dilim 17

### Dilim 15 – Akademik takvim + Proje/Görev Havuzu yönetimi (2026-11) — DEVAM EDİYOR (dal `dilim-15-takvim-havuz`, Dilim 14 dalından; PR sırası … → #19 → #20 → bu)
**Oturum devir notu (her adımda güncelle):**
- Karar (Murat 24.11.2026 istek dosyası, madde 5–6): takvim tür combobox + Excel'de tarih başına tür seçimi + yıllık çizelge; havuz merkezî kademeli panel, ad düzeltme, birleştirme, pasife alma, arşiv, denetim. Takvim şeması değişmedi; havuzda yalnız arşiv eklendi.
- [x] 1. `016_havuz_arsiv.sql` (sınanmadı; CI SqlTests), `havuzArsiv` komutu, SqlTests + BridgeTests
- [x] 2. Arayüz: `004_havuz.js`, `004_takvim.js`, `004_havuz_takvim.js`
- [x] 3. Belgeler, `docs/test-dilim-15.md`, kılavuz (bölüm 6–7) + ekran görüntüleri
- [x] 4. Push, CI yeşil (4/4), PR açıldı (taban dilim-14-yeni-tasarim)

### Dilim 14 – Yeni arayüz tasarımı (2026-11) — DEVAM EDİYOR (dal `dilim-14-yeni-tasarim`, Dilim 13 dalından; PR sırası … → #19 → bu)
**Oturum devir notu (her adımda güncelle):**
- Karar (Murat 24.11.2026): referans tasarım aktarılır; istek 1–4 + yazı/tema/cam Dilim 14, istek 5–6 (akademik takvim, havuz yönetimi) Dilim 15.
- [x] 1. Üst çubuk/rol düğmeleri/KPI/sekme şeridi, talep kartı + tavsiye kutusu, Kullanıcı Yetki (+ Yeni yetkili ekle), Ayarlar ayrı sekme
- [x] 2. Gömülü yazı tipi, Yazı Ayarları, tema + buzlu cam (`004_gorunum.js`)
- [x] 3. `015_sayac_sahada.sql` (sınanmadı; CI SqlTests), SenaryoTests
- [x] 4. Belgeler, `docs/test-dilim-14.md`, kılavuz + ekran görüntüleri
- [x] 5. Push, CI yeşil (4/4), PR açıldı (taban dilim-13-baglanti-yapilandirma)
- [ ] Sonra: Dilim 15 (madde 5–6), `016+` göçü

### Dilim 13 – Gizli bağlantı yapılandırması + yüzen pencere (2026-11) — DEVAM EDİYOR (dal `dilim-13-baglanti-yapilandirma`, Dilim 12 dalından; PR sırası … → #17 → bu)
**Oturum devir notu (her adımda güncelle):**
- Karar (Murat 23.11.2026): Özlük'teki gizli/ortak bağlantı yapılandırması ve yüzen bağlantı penceresi aynı özelliklerle buraya. SQL değişikliği YOK (şema sürümü aynı).
- [x] 1. C#: SharedConnection (doğrulama, atomik yazma, silme, kaynak), PencereKonumu, 5 yeni komut (Yönetici denetimli); birim testleri `BaglantiYapilandirmaTests`, BridgeTests
- [x] 2. Arayüz: sessiz bağlanma, bilgi ekranları, yönetici formu (+varsayılan kaydet/sil), yüzen pencere (sürükle, boyutlandır, iğne, kurum varsayılanı)
- [x] 3. Belgeler (README, PLAN, DILIMLER, ARAYUZ, MIMARI, YETKI), `docs/test-dilim-13.md`, kılavuz (2.1)
- [x] 4. Push, CI yeşil (4/4), PR açıldı (taban dilim-12-senaryo-eksikleri)

### Dilim 12 – Senaryo eksikleri ve Ayarlar (2026-11) — DEVAM EDİYOR (dal `dilim-12-senaryo-eksikleri`, Dilim 11 dalından; PR sırası #12 → … → #16 → bu)
**Oturum devir notu (her adımda güncelle):**
- Kararlar (Murat 23.11.2026): eksikler bitmeden görsel/yapılandırma yok; ayarlar Özlük'teki gibi tek yerde (yazı ayarları, kullanıcılar, rol eşleştirme); talep ekranı listeleri rol eşleşmesinden gelir.
- [x] 1. `014_senaryo_eksikleri.sql` — sunucuda sınanmadı
- [x] 2. C# komutları, testler (Dilim12Tests)
- [x] 3. Arayüz: Ayarlar, günlük, rapor düzelt, revize seçimi/müsaitlik, kırılım, müsait süzgeci, sayaç şeridi, rol listeleri
- [x] 4. Belgeler, test-dilim-12.md, kılavuz (8.10)
- [x] 4b. Atama panelinde sorumlu telefonu + saha notu (senaryo yeniden kontrol)
- [x] 5. Push, CI yeşil (4/4), PR açıldı (taban dilim-11-senaryo-tamamlama)

### Dilim 11 – Senaryo tamamlama (2026-11) — DEVAM EDİYOR (dal `dilim-11-senaryo-tamamlama`, Dilim 10 dalından; PR sırası #12 → #13 → #14 → #15 → bu)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Kararlar (Murat 22.11.2026): senaryodaki tüm özellikler eksiksiz; nitelik yerine Saha / Operasyon Notu; belgeler veritabanında; bağlantı ekranı kalır; eksikler tekrar belirlenecek. Sonraki: yapılandırma + görsel düzenleme.
- [x] 1. `013_senaryo_tamamlama.sql` — sunucuda sınanmadı
- [x] 2. C#: SenaryoService/Commands (3 komut), aday/analiz/matris/evrak alanları, testler
- [x] 3. Arayüz: saha notu, iletişim, ikame kutusu, rozetler, yenileme, yerleşke süzgeci, analiz sütunları
- [x] 4. Belgeler, test-dilim-11.md, kılavuz
- [x] 5. Push, CI yeşil (4/4), PR açıldı (taban dilim-10-canli-gecis); Murat'ın el sınaması (`docs/test-dilim-11.md`)

### Dilim 10 – Canlıya geçiş (2026-11) — DEVAM EDİYOR (dal `dilim-10-canli-gecis`, Dilim 9 dalından; PR sırası #12 → #13 → #14 → bu; Murat testleri Pazartesi 23.11.2026 toplu yapacak)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Varsayılanlar (Murat'a sorulmadı; Pazartesi teyit): bkz. `docs/DILIMLER.md` Dilim 10.
- [x] 1. `012_canli_aktarim.sql` (kontrol, ortam_canli, eski_aktar/durum/geri_al) — sunucuda sınanmadı
- [x] 2. C#: EskiAktarim (planlayıcı), CanliService, CanliCommands (5 komut), BridgeTests
- [x] 3. Testler: CanliTests (4 SQL), EskiAktarimTests (birim)
- [x] 4. Arayüz: Sistem "Canlıya geçiş" kartı, Eski veri "Aktarım" kartı
- [x] 5. `tools/sql/gorev_geri_donus.sql`
- [x] 6. Belgeler (CANLIYA-GECIS.md, test-dilim-10.md), kılavuz 8.8 + ekran görüntüsü 15
- [x] 7. Push, CI yeşil (4/4), PR açıldı (taban dilim-9-analiz). Murat'ın el sınaması (`docs/test-dilim-10.md`)

### Dilim 9 – Analiz ve arşiv (2026-11) — DEVAM EDİYOR (dal `dilim-9-analiz`, Dilim 8 dalından; PR #12 → #13 → bu sırayla birleşecek; Murat testleri Pazartesi 23.11.2026 toplu yapacak)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Varsayılanlar (Murat'a sorulmadı; Pazartesi teyit): yalnız AKTIF atamalar; Yönetici tümü / Sorumlu kendi talepleri / Saha yok; izin-rapor sütunları yalnız Yönetici; rapor günü = takvim günü; arşiv = tarihsiz eski görevler + tarih aralığı sorgusu.
- [x] 1. `011_analiz.sql` (5 salt okuma yordamı) — sunucuda sınanmadı
- [x] 2. C#: AnalizService (+ Excel tabloları), AnalizCommands (6 komut), MatrisExcel.Xlsx sayısal hücre/dondurma, BridgeTests
- [x] 3. Testler: AnalizTests (2 SQL), AnalizTabloTests (3 birim)
- [x] 4. Arayüz `004_analiz.js` (Analiz sayfası, menü Yönetici+Sorumlu); ekran görüntüsü 14
- [x] 5. Belgeler, test-dilim-9.md, kılavuz 8.7
- [x] 6. Push, CI yeşil (4/4), PR #14 açıldı (taban dilim-8-revize-ikame). Murat'ın el sınaması (`docs/test-dilim-9.md`)

### Dilim 8 – Revize, iptal, ikame, devir (2026-11) — DEVAM EDİYOR (dal `dilim-8-revize-ikame`; Dilim 7 PR #12 CI yeşil, birleştirme Murat'ta; Murat testleri Pazartesi 23.11.2026 toplu yapacak)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Kararlar (Murat'a sorulmadı, varsayılan; Pazartesi teyit): iptal yalnız hiç günü geçmemiş atanmış talepte, başlamışsa erken bitiş; ikame çakışmada Dilim 5/7 karar kutusu; revize Sorumlu ister / Yönetici onaylar (Yönetici doğrudan uygular); atanmış kişiden az kişi sayısı onaylanamaz.
- [x] 1. `010_revize_ikame.sql` (sorumlu_devir, revize_talepleri, 11 yordam) — sunucuda sınanmadı
- [x] 2. C#: RevizeService, RevizeCommands (11 komut), MainForm kaydı, BridgeTests, SqlTests csproj
- [x] 3. Testler: RevizeTests (4 SQL)
- [x] 4. Arayüz `004_revize.js` (Yönet… paneli) + talep listesi düğmesi; ekran görüntüsü 13
- [x] 5. Belgeler, test-dilim-8.md, kılavuz 8.6
- [ ] 6. Push, CI, PR (Dilim 7 birleşince base main), Murat'ın el sınaması (`docs/test-dilim-8.md`)

### Dilim 7 – İzin ve rapor (2026-11) — DEVAM EDİYOR (dal `dilim-7-izin-rapor`; Dilim 6 PR #11 birleştirme Murat'ta)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Kararlar (Murat, 21.11.2026): rapor kaydedilir, çakışan atama durur + Yönetici uyarılır; izin onayında çakışmayı Yönetici seçer (vazgeç / çakışandan çıkar). Rapor izinden önceliklidir. Murat testleri Pazartesi (23.11.2026) toplu yapacak.
- [x] 1. `009_izin_rapor.sql` (tablolar, tetikleyici 50031, 12 yordam, matris ALTER) — sunucuda sınanmadı
- [x] 2. C#: IzinRaporService, IzinRaporCommands (12 komut), SqlHata 50031, MatrisService/Excel izin eklemesi
- [x] 3. Testler: IzinRaporTests (4 SQL), EvrakTests, MatrisExcelIzinTests, BridgeTests
- [x] 4. Arayüz `004_izin_rapor.js`, matris izin/rapor hücreleri, menü; ekran görüntüsü 12
- [x] 5. Belgeler, test-dilim-7.md, kılavuz 8.5
- [x] 6. Push, CI yeşil (4/4), PR açıldı. Murat el sınaması (`docs/test-dilim-7.md`) Pazartesi 23.11.2026

### Dilim 6 – Haftalık matris (2026-11) — DEVAM EDİYOR (dal `dilim-6-matris`; Dilim 5 PR #9 CI yeşil, birleştirme Murat'ta)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Tasarım önizlemesi Murat'a gönderildi (21.11.2026, matris_onizleme.png); itiraz gelmedi. Kararlar: tüm roller görür (YETKI matrisi), yalnız okuma; hücre ÖÖ üst / ÖS alt / TAM tek blok; renk Ana Proje; 30 sn'de yalnız sürüm sorgusu; Excel sunucu tarafında paketsiz xlsx; izin/rapor Dilim 7'de.
- [x] 1. `008_matris.sql`: atamalar.surum, fn_hafta_basi, sp_matris_hafta/surum/bolumler
- [x] 2. C#: MatrisService, MatrisExcel, MatrisCommands (matrisHafta/Surum/Bolumler/Excel), MainForm kaydı, BridgeTests, SqlTests cs
- [x] 3. Arayüz `004_matris.js` + menü (3 rol); ekran görüntüsü 11
- [x] 4. Testler: `MatrisTests` (3 SQL), `MatrisExcelTests` (2, SQL'siz)
- [x] 5. Belgeler (README, PLAN, DILIMLER, ARAYUZ, MIMARI, SQL, test-dilim-6.md) ve kılavuz Bölüm 8.4
- [ ] 6. Push, CI, PR, Murat'ın el sınaması (`docs/test-dilim-6.md`)

### Dilim 5 – Atama (Yönetici) (2026-11) — DEVAM EDİYOR (dal `dilim-5-atama`; Dilim 4 PR #7/#8 birleşti)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Kararlar: atama gün+dilim (TAM/OO/OS) bazlıdır; kısmi atama serbest; talep durumu atanana göre (ONAY_BEKLIYOR/KISMEN_ATANDI/TAMAMEN_ATANDI). Çakışmada varsayılan REDDET (hata 50030 → arayüzde karar kutusu); karar CIKAR ise çakışan atama CIKARILDI olur, o talebin sorumlusuna bildirim + günlük ATAMA_CIKAR. TAM, OO ve OS ile çakışır; OO/OS birbiriyle çakışmaz. İzin/rapor çakışması Dilim 7'de (her zaman red). Ret nedeni zorunlu (≥3 karakter), yalnız ONAY_BEKLIYOR talep reddedilir.
- [x] 1. `007_atama.sql`: atamalar, bildirimler, fn_atama_cakisma, sp_atama_adaylar/cakisma_kontrol/onayla, sp_talep_reddet, sp_bildirim_listele/okundu; sp_talep_listele/getir yeniden tanımlandı
- [x] 2. C#: AtamaService, AtamaCommands (atamaAdaylar, atamaCakismaKontrol, atamaOnayla, talepReddet, bildirimListe, bildirimOkundu), SqlHata 50030, BridgeTests, SqlTests cs
- [x] 3. Arayüz: `004_atama.js` (atama paneli), `004_talep.js` (Ata/Atananlar/bildirim bandı/ret nedeni), menüden "yakında" düğmesi kaldırıldı
- [x] 4. SQL testleri `AtamaTests.cs` (7 test; yerelde çalıştırılamadı, CI doğrular)
- [x] 5. Belgeler (README, PLAN, DILIMLER, ARAYUZ, MIMARI, SQL, test-dilim-5.md) ve kılavuz Bölüm 8.3 (resim 10)
- [x] 5b. Talep formu ilk tasarıma döndürüldü (Murat, 21.11.2026): sıra 1 Talep sahibi (Windows oturumundan; Yönetici vekâleten listeden), 2 Proje ve görev tanımı (havuz ComboBox, yoksa elle yaz ve otomatik havuza), 3 Gün ve zaman dilimi (GG.AA.YYYY, günler kendiliğinden, Tam/ÖÖ/ÖS düğmeleri, −/+ kişi), 4 Önerilen personel; Özet etiket:değer yan yana, geniş. Yalnız `004_talep.js`; sunucu değişmedi.
- [ ] 6. Push, CI (4 iş), PR, Murat'ın el sınaması (`docs/test-dilim-5.md`)

### Dilim 4 – Talep (Proje Sorumlusu) (2026-11) — DEVAM EDİYOR (dal `dilim-4-talep`; Dilim 3 ve 3b PR #4/#5/#6 birleşti)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Tasarım önizlemesi (Claude Design, 20.11.2026) Murat'a gösterildi: "ilk izlenim gayet güzel". Murat'ın örnek talebi: Konum Ankara İvedik, saat 07:30-16:35, 23-27 Kasım 2026 (5 gün), Proje Toroman, Faaliyet AY Kabul, Önerilen Personel Ahmet Sümbül, Proje sorumlusu Erdem Efe → modele eklendi: talep düzeyinde saat aralığı, önerilen personel (bağlayıcı değil), talep sahibi (Sorumlu; Yönetici vekâleten seçer). Alt Proje boşsa "Genel".
- Kararlar (Claude, Murat itiraz etmezse): Sorumlu personel ADI yazmaz ama ÖNERİ girebilir; onay bekleyen talep serbestçe revize edilir, onaydan sonra revize Dilim 8; havuzda olmayan ad talep kaydedilirken havuza kaynak='TALEP' ile eklenir (tasarım önizlemesindeki "onayda eklenir" yerine; Yönetici havuz ekranından birleştirir/pasife alır). Hafta sonu/tatil günü engellenmez, uyarı döner. Tarihsiz eski geçmiş için `gecmis_gorev` tablosu açıldı (doldurma: eski veri aktarımı).
- [x] 1. `006_talep.sql`: fn_ben_sicil, fn_sorumlu_mu, talepler, talep_gunleri, talep_oneri, gecmis_gorev; sp_personel_ara, sp_talep_kaydet/geri_cek/listele/getir. SINANMADI (CI).
- [x] 2. C#: `TalepService`, `TalepCommands` (personelAra, talepListe, talepGetir, talepKaydet, talepGeriCek), MainForm kaydı, BridgeTests listesi, SqlTests csproj.
- [x] 3. Arayüz: `ui-src/app/004_talep.js` (liste + form), menü: Sorumlu "Görev Talep Arayüzü", Yönetici "Talepler". JS sözdizimi OK.
- [x] 4. SQL testleri `TalepTests.cs` (8 test), BridgeTests komut listesi.
- [x] 5. Belgeler (ARAYUZ, MIMARI, YETKI, SQL, PLAN, README, DILIMLER, TASIMA, `docs/test-dilim-4.md`); kılavuz Bölüm 8 + ekran görüntüleri 08/09 (menü sırası değiştiği için ekran betiği adla seçer).
- [x] 5b. (21.11.2026, Murat isteği) Formda tasarım önizlemesindeki sağ Özet kartı ve Kurallar notu: başlıklar 📍 Konum, 🕣 Saat, 📅 Tarih, 📑 Proje, 📡 Faaliyet, 🙋‍♀️ Önerilen Personel, 🧍‍♂️ Proje sorumlusu; canlı güncellenir, gönder/taslak düğmeleri kartın içinde. Kılavuz ve görüntü yenilendi.
- [x] 6. Push, CI 4/4 yeşil (ilk koşuda 006'da islem_log SEMA kaydı eksikti, düzeltildi), PR açıldı; sınama listesi sohbette. Sıradaki: Murat sınar → birleştirme → Dilim 5 (Atama).
### Dilim 3b – Eski veri: kuru çalıştırma raporu (2026-11) — DEVAM EDİYOR (dal `dilim-3b-eski-veri-rapor`; Dilim 3 PR #4 birleşti)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- Kapsam kararı (19.11.2026, Claude): hedef tabloları (talep, atama, izin, rapor) Dilim 4–7'de geliyor; bu yüzden 3b = YALNIZ salt okunur "Eski veriyi denetle" raporu (hiçbir şey yazmaz). Gerçek aktarım (kaynak='ESKI_ARAC') hedef tablolar varken, Murat raporu inceledikten sonra (Dilim 4+ içinde) yapılır. `docs/TASIMA.md` buna göre güncellenir.
- Eski şema (04_sqlite_dosya_katmani.js): personel(adSoyad,sicil,aktif…), projeler(ad,lokasyon,aktif,parentId), sorumlular, haftalar(haftaBaslangic), atamalar(haftaId,personelId,personelAdi,gunler JSON {pzt..paz:true},durum gorevli/izinli/raporlu/musait,projeId,projeAdi,gorevMetni,sorumlu).
- Tasarım: `Microsoft.Data.Sqlite` (salt okunur, `Mode=ReadOnly`); `EskiVeriOkuyucu` (SQLite→bellek modeli, eksik tablo/sütuna dayanıklı), `EskiVeriDenetimi` (saf rapor mantığı, birim testli), komut `eskiVeriDenetle` (STA OpenFileDialog; ad/sicil maskeleme seçeneği, varsayılan açık), ekran "Eski veri".
- [x] 1. Kod yazıldı (EskiVeri.cs, EskiVeriDenetimi.cs, EskiVeriCommands.cs, ui-src/app/004_eski_veri.js, menü "Eski veri"; derlenmedi, CI)
- [x] 2. Testler yazıldı (tests/Gorevlendirme.Tests/EskiVeriTests.cs, geçici SQLite dosyasıyla; BridgeTests komut listesi)
- [x] 3. Belgeler (TASIMA, ARAYUZ, MIMARI, PLAN, README, test-dilim-3b). Kılavuz bölümü: aktarım gerçekleşince eklenecek (ekran geçici denetim aracı).
- [x] CI: faturalama düzeldi; ilk koşuda iki derleme hatam çıktı (KadroKisi/HavuzKaydi SqlTests csproj dışında, EskiVeriTests using Xunit eksik) düzeltildi; 4/4 yeşil (20.11.2026).
- [x] İLK GERÇEK RAPOR (20.11.2026, Murat, maskeli): 9 eski personel hepsi sicille eşleşti (kadro 265); 765 atama (görevli 284, izinli 45, raporlu 5, müsait 132 işlenen 466) · **299 atama haftasız** (haftaId haftalar tablosunda yok; eski araç hafta silmez → tanı gerek) · 3 görevli atamada projeId kayıp · 41 hafta, 2025-12-22–2026-11-20 · sorumlu 32 farklı metin (2 eşleşmez: boş 13, bir eski sorumlu) · proje 138 (58 kök, 80 alt; derinlik ≤2, 102 lokasyonlu; 15 kardeş-tekrar grubu — büyük olasılıkla lokasyonla ayrışıyor, Konum olarak birleştirilecek).
- [x] 5. (CI yeşil, 20.11.2026) Tanı sürümü: rapora "2a. Haftasız atamaların tanısı" (eksik haftaId aralığı, durum dağılımı, güncelleme tarihi) ve kardeş-tekrar gruplarında lokasyon listesi eklendi; CI sonrası Murat raporu yeniden çalıştırır. Haftasız 299 atama çözülmeden aktarım dilimi başlamaz.
- [x] İKİNCİ RAPOR (Murat): haftasız 299 atamanın haftaId'leri 2–25 (24 farklı, ardışık), mevcut hafta kayıtları id 1 ve 26–65 (41 adet); durum: görevli 179, müsait 88, izinli 32; hepsi 2026-08-28–30'da güncellenmiş (toplu işlem). Proje kardeş-tekrar 15 grubun 15'i lokasyonla ayrışıyor (gerçek tekrar yok) → birleştir + lokasyon=Konum doğrulandı.
- [x] ÜÇÜNCÜ RAPOR (2b sonucu): hafta id'leri tarih sırasında DEĞİL (id1→2026-08-31, 26–55 karışık sıra = toplu içe aktarma, 56–66 gezinme sırası); 42 hafta, 2025-12-15–2026-11-23 arası 49 pazartesiden yalnız 7'si eksik, oysa haftasız haftaId 24 adet → çıkarım YAPILMADI (güvenilmez); 299 haftasız atama 28–30 Ağustos'ta toplu güncellenmiş. Hipotez: eski kayıtların kopyası ya da haftaları sonradan yeniden aktarılmış.
- [x] DÖRDÜNCÜ RAPOR (2c sonucu): haftasız 24 haftaId'nin hiçbiri mevcut haftaların kopyası değil (en yüksek benzerlik %43; %80+ yok); fazla mesai kanıtı yok; "28–30 Ağustos güncelleme" haftalı atamalarda da var (286/478) → toplu işlem tüm DB'yi etkilemiş, orphan'ları ayırt etmez. Sonuç: 299 atama gerçek ve tarihi bilinmiyor; 2–25 haftaları büyük olasılıkla 2025-12-15'ten ÖNCE (aralıkta yalnız 7 boş pazartesi var). Çözüm adayı: Ağustos öncesi yedek .db'den hafta id→tarih almak (rapor 2b'ye hafta başına atama sayısı eklendi, id eşleşmesi sayılarla doğrulanır); olmazsa: aktarma ya da tarihsiz geçmiş (proje takibi için) — Murat karar verir.
- [x] KARAR (Murat, 20.11.2026): haftasız 299 atama için 2. seçenek — görevli olanlar (179) TARİHSİZ geçmiş olarak aktarılır ("kim gitti" bilinsin); izinli/müsait haftasızlar aktarılmaz; Ağustos öncesi için proje ağacı + kim gittiği yeterli. docs/TASIMA.md ve rapor metni güncellendi. Hedef tablo biçimi Dilim 4 tasarımında.
- [x] 7. Rapor 2c eklendi (CI yeşil): haftasız haftaId başına en benzer mevcut hafta (imza benzerliği), haftalı atamaların güncelleme zamanı dağılımı, fazla_mesai.tarih'ten hafta kanıtı. Murat yeniden çalıştırır; karar: %80+ benzeyenler kopya sayılıp aktarılmaz, kanıtlı olanlar tarihlenir, kalanı Murat'a sorulur.
- [x] 6. (kısmen geçersiz; 3. rapora bak) Rapor 2b eklendi: hafta id→tarih listesi, id–tarih düzeni kontrolü (1→26 boşluğu 25 hafta mı?), uyumluysa haftasız atamalara tarih ÇIKARIMI + çakışma kontrolü. Murat yeniden çalıştırır; sonuç uyumluysa aktarım dilimi çıkarımı kullanır (işaretli "çıkarım"), değilse 299 atama aktarılmaz/elle karara bırakılır.
- [x] 4. PR açıldı (#5), sınama listesi sohbette. Sıradaki: Murat raporu çalıştırıp maskeli metni gönderir → gerçek aktarım dilimi.
### Dilim 3 – Proje havuzu ve akademik takvim (2026-11) (dal `dilim-3-havuz-takvim`; Dilim 2 PR #3 birleşti)
**Oturum devir notu (her adımda güncelle):**
- Kararlar (Murat, 17.11.2026): takvim yalnız tatil/kapalı gün (tarih + TAM/OO/OS + tür + ad); tatil gününe atama ENGELLENMEZ, yöneticiye UYARI çıkar (Dilim 5'te uygulanır); toplu yükleme: CSV dosyası + Excel'den yapıştır + .xlsx (C#'ta paketsiz ZipArchive okuyucu).
- Tasarım: `proje_havuzu` tek tablo, `ust_id` + `seviye` 1..4 (Ana Proje/Alt Proje/Faaliyet/Konum); ad kardeşler arasında tekil; pasife alma altını da pasife alır; birleştirme yumuşak: kaynak pasif + `birlestirildi_id`, çocuklar hedefe taşınır (aynı adlılar özyinelemeli birleşir). Listeleme yordamları her rolde, yazma yalnız yönetici.
- [x] 1. `004_havuz_takvim.sql` yazıldı (fn_kayitli_mi, proje_havuzu, takvim_tatil, sp_havuz_*, sp_takvim_*; sifirla takvim_tatil'i korur). SINANMADI.
- [x] 2. C#: `HavuzService`, `TakvimService`, `TakvimCozumleyici`, `XlsxOkuyucu` (paketsiz), `HavuzTakvimCommands`, `SqlHata` 2601/2627. Derlenmedi (CI).
- [x] 3. Arayüz: `ui-src/app/004_havuz.js`, `004_takvim.js`; menüye eklendi. JS sözdizimi OK.
- [x] 4. Testler yazıldı (`HavuzTakvimTests` SQL, `TakvimTests` C#). CI ilk koşu: SQL geçici tablo harmanlama çakışması (004 #s/#o → COLLATE DATABASE_DEFAULT) ve 1 C# test beklentisi düzeltildi; 2. koşu izleniyor.
- [x] 5. Belgeler (README, PLAN, ARAYUZ, MIMARI, YETKI, SQL, test-dilim-3) ve kılavuz (docx: havuz + takvim bölümleri, 7 ekran görüntüsü) güncellendi.
- **REVİZYON (18.11.2026, Murat `2024_Takvim.xlsx` paylaştı: "takvim çok basit kaldı, standart yapı bu"):** standart: yıllık takvim (12 ay, HFT=ISO hafta no, PT..PZ), renk/işaret: Resmi Tatil (mavi), İdari Tatil (turuncu), Yarım Gün (daire); altında tatil listesi `GG[-GG..] AY GünAdları / N Gün Ad (YILLIK İZİNDEN KESİLECEK)`; en altta "YILLIK İZİNDEN TOPLAM … GÜN KESİLECEK". Karar: tatil artık ARALIK kaydı (başlangıç–bitiş), tür RESMI/IDARI (AKADEMIK kalktı), yarım gün = OO/OS tek günlük kayıt, `yillik_izinden_kesilir` bayrağı + yıl özeti; yıllık izin modülü yok, toplam yalnız bilgi. Yeni `005_takvim_standart.sql` (004'ü değiştirmez; veriyi taşır). Yıl takvimi ekranı + standart .xlsx'i doğrudan okuyan içe aktarma (liste satırlarını ayrıştırır).
- [x] R1. 005 SQL (SINANMADI) · [x] R2. C# · [x] R3. Arayüz (yıl takvimi, özet, aralıklı form, standart .xlsx içe aktarma) · [x] R4. Testler (SQL + C#, 2024 örnekleriyle) · [x] R5. Belgeler + kılavuz · [x] R6. push + CI yeşil (4/4) + sınama listesi sohbette (açık soru: 28 Ekim 2024 oval mi, "1 Gün yıllık izinden" mi)
- [x] 6. PR açıldı, CI yeşil (SQL testleri geçti). Murat el sınaması (`docs/test-dilim-3.md`) ve birleştirme bekleniyor.
### Dilim 2 – Kimlik, roller, kadro eşitleme (2026-11) — DEVAM EDİYOR (dal `dilim-2-kimlik-kadro`)
**Oturum devir notu (her adımda güncelle; yeni oturum önce buradan devam eder):**
- [x] 1. SQL: `002_kimlik.sql` (personel kopyası, bölüm→rol eşleştirme, kişi istisnası, `sp_ben`, yönetim yordamları, son-yönetici tetikleyicisi 50020) yazıldı, dbo koruma denetimi geçti. SQL sunucuda SINANMADI.
- [x] 2. SQL: `003_kadro_esitleme.sql` (`sp_ozluk_esitle`: yalnız `INSERT #geçici ... SELECT/EXEC` ile dbo okur; %80 kapısı 50021; Özlük yöneticisi/tüm kapsam şartı 50022; silmez, pasife alır). SINANMADI.
- [x] 3. `tools/sql/gorev_ilk_yonetici.sql` (ilk yönetici betiği, 50025) ve `gorev_sifirla.sql` yama (yetki yapılandırma tabloları korunur).
- [x] 4. C#: `SqlHata`, `SqlService.ProcAsync`, `Gorunum`, `KimlikService`, `KadroService`, `KimlikCommands`. Derlenmedi (ortamda dotnet yok; CI'da bakılacak).
- [x] 5. Arayüz: `ui-src/app/002..006` (ortak, sistem, kadro/eşleştirme/istisna, kabuk, başlangıç + Yetkisiz sayfa). JS sözdizimi denetimi geçti.
- [x] 6. Testler yazıldı: `tests/Gorevlendirme.SqlTests/KimlikTests.cs`, `tests/Gorevlendirme.Tests/KimlikTests.cs`, `BridgeTests` ve mevcut SQL testleri `TestDb.Hedef`'e uyarlandı. Henüz çalıştırılmadı.
- [x] 7. Belgeler yazıldı: README durum tablosu, PLAN, ARAYUZ, MIMARI, YETKI, SQL.md, `docs/test-dilim-2.md` (DILIMLER değişmedi; içerik zaten Dilim 2'yi tanımlıyor).
- [x] 8. Kılavuz aracı: `tools/kilavuz/{README.md,ekran_goruntusu.py,kilavuz.js}` + `docs/Kullanma-Kilavuzu.docx` üretildi (5 ekran görüntüsü, sahte köprü).
- [x] 9. PR #3 açıldı. CI tamamen YEŞİL (derle, guvenlik, dbo-koruma, sql-test: SQL Server 2019 konteynerinde 34/34 test geçti; ilk koşudaki CS1656 test derleme hatası düzeltildi).
- [ ] 9b. Commit + push + PR (`gh api`, 403 nedeniyle `gh pr create` değil) + CI izleme (yalnız hata satırları).
- [ ] 10. Sohbette sınama listesi (SSMS adımlarıyla) ver.
- Güvenlik notu: dbo.* dokunulmaz; her SQL değişikliğinden sonra `python3 -I tools/dbo_koruma.py`. Özlük verisine zarar riski olan hiçbir adım atlanmaz; sınanmamış T-SQL "sınanmadı" diye işaretlenir.
### Dilim 1 – Şema çekirdeği ve kabuk (2026-11)
- `gorev_sahip` (girişsiz sahip), `gorev_kullanici` (rol), `gorev` şeması, `gorev.sema_surumleri` (Özlük'ünkinden bağımsız), `gorev.sistem_ayarlari` (`ORTAM`, `MIN_UYGULAMA_SURUMU`, `POLLING_SANIYE`), `gorev.islem_log` (değiştirilemez; kullanıcıyı sunucu yazar), `gorev.sp_surum_bilgi`.
- `Migrator` (kendi kilidi `gorev_sema`, şema sahibi doğrulaması), `Surum` sürüm kapısı, `SunucuDenetimi`, exe kabuğu (WebView2, bağlantı, durum ekranı, şema kurulumu).
- `tools/sql/gorev_sifirla.sql`, `gorev_kaldir.sql` (ORTAM=CANLI reddi, açık onay, yalnız `gorev`), `dbo_iz.sql` (dbo parmak izi).
- CI: `build` (derleme + SQL'siz testler + exe), `sql-test` (SQL Server konteyneri: kurulum, yetki, değiştirilemez günlük, sıfırla/kaldır, dbo dokunulmazlığı).
- Dilim 0: `main` üzerindeki ilk CI koşusundaki "Repository not found" hatası geçici çıktı; yeniden çalıştırmada geçti. `docs/PLAN.md` durumu düzeltildi.
### Dilim 0 – İskelet (2026-11)
- Depo iskeleti: `CLAUDE.md` (değişmez kararlar), `README.md`, `docs/` (PLAN, DILIMLER, MIMARI, SQL, YETKI, TASIMA).
- `tools/dbo_koruma.py` + `tools/test_dbo_koruma.py`: `gorev` betiklerinde `dbo.*` yazma/DDL/GRANT yasağının otomatik denetimi (SQL Server gerektirmez). İstisna listesi `tools/dbo_koruma_izinler.json`.
- GitHub Actions: `guvenlik` (gitleaks), `dbo-koruma`.
