# Köprü komutları (arayüz ↔ C#)

Arayüz ham SQL göndermez; `window.chrome.webview.postMessage({id, cmd, args})` ile adlandırılmış komut çağırır. Yanıt: `{id, ok:true, ms, data}` veya `{id, ok:false, code, error}`. Hata kodları: `komut`, `baglanti`, `yetki`, `cakisma`, `surum`, `dogrulama`, `hata`.
"Kapı" sütunu: sürüm kapısı engelliyse (eski exe / yeni şema) komutun çalışıp çalışmadığı. Dilim 1'deki sistem komutları kapı gerektirmez (kurulum ve durum ekranı engelde de açık kalmalıdır); kimlik/kadro/iş komutları `kapiGerekli: true` ile kaydedilir.

| Komut | Args | Dönüş | Kapı | Not |
|---|---|---|---|---|
| `uygulamaKapat` | `neden?` (`zamanAsimi`) | `{kapaniyor}` | – | Boşta zaman aşımı (Dilim 33): Sorumlu/Saha 20 dk işlemsizse arayüz uygulamayı kapatır. `neden: zamanAsimi` ise (Dilim 43) kapanmadan önce `ZAMAN_ASIMI` olayı olay_log'a yazılır. |
| `ping` | – | `{pong, time}` | – | |
| `runtime` | – | uygulama/WebView2 sürümü, Windows kullanıcısı, `calismaYeri`, `kaynakKlasor` | – | |
| `baglantiDene` | – | `{kayit:false}` ya da bağlantı sonucu (`kaynak`: ortak/ozluk/yerel) | – | `Gorevlendirme.baglanti.json` → `Ozluk.baglanti.json` → kullanıcıya özel (DPAPI) sırasıyla |
| `baglan` | `server, database, encrypt, trust, kaydet` | `{kayit, bagli, info, sunucu, veritabani}` | – | yalnız Windows kimliği |
| `baglantiKapat` | – | `{tamam}` | – | |
| `baglantiTani` | – | `{metin, calismaYeri}` | – | Dilim 46: son başarısız bağlantının tanı metni (parola yok); bağlantı gerekmez |
| `varsayilanBaglantiYaz` | `server, database, encrypt, trust` | `{tamam, yol}` | Yönetici | exe klasörüne `Gorevlendirme.baglanti.json`; yazılamazsa `dosya` hatası |
| `varsayilanBaglantiSil` / `varsayilanBaglantiDurum` | – | `{tamam, silindi}` / `{mevcut, yol, sunucu, veritabani, ozlukDosyasi}` | Yönetici | |
| `pencereKonumYaz` | `x, y, w, h` ya da `sil:true` | `{tamam}` | Yönetici | yüzen pencerenin kurum varsayılan konumu; `Gorevlendirme.baglanti.json` içindeki `pencere` anahtarı (Dilim 42: ayrı pencere dosyası yok; eskisi okunur ve ilk yazmada taşınır) | konum veritabanında (Dilim 56), tüm kullanıcılar için |
| `logoYaz` | `img (data URL), ust, filigran, opak (2-30), boyut (10-200)` ya da `sil:true` | `{tamam}` | Yönetici | kurum logosu/filigranı veritabanında (`gorev.arayuz_ayar`, Dilim 56) |
| `arayuzAyar` | – | `{pencere, logo}` | kayıtlı herkes | bağlantı kutusu konumu ve logo/filigran; giriş sonrası okunur, herkeste aynı |
| `surumDurum` | – | `{durum, mesaj, engelle, uygulama, hedefSema, sema, asgari, ortam, hesap, pollingSaniye}` | – | `AppState.Engel`'i ayarlar |
| `semaDurum` | – | harmanlama, şema sahibi, uygulanan/bekleyen betikler | – | |
| `semaUygula` | `zorla` | `{uygulananlar}` | – | db_owner gerekir |
| `sunucuDenetimi` | – | `{sonuc[], ozet}` | – | yan etkisiz |
| `ben` | `tercih?` | `{hesap, kayitli, adiSoyadi, sicilNo, bolum, yonetici, sorumlu, saha, kaynak, gorunumler[], varsayilan}` | ✔ | rol çözümü sunucuda (`gorev.sp_ben`); `kaynak`: ISTISNA / BOLUM; `varsayilan` = geçerli tercih, yoksa en üst rol |
| `kadroOzet` | – | kişi/aktif sayısı, son eşitleme (zaman, kişi, sayılar) | ✔ | yalnız yönetici |
| `kadroListe` | – | kadro kopyası + çözülen rol | ✔ | yalnız yönetici |
| `kadroEsitle` | – | `{okunan, eklenen, guncellenen, pasifeAlinan, degismeyen}` | ✔ | yalnız yönetici; Özlük'te yönetici/tüm kapsam şartı; %80 kapısı; silmez |
| `eslestirmeListe` | – | bölüm, rol (SORUMLU/SAHA/DISI/boş=bekliyor), kişi sayısı, sonZaman, sonKullanici | ✔ | yalnız yönetici |
| `eslestirmeHaricKaydet` | `sicilNolar[], haric, aciklama?` | `{tamam, adet}` | ✔ | yalnız yönetici; bölümden gelen rolden kişiyi hariç tutar/geri alır (031); `kadroListe` satırına `haric` eklendi |
| `epostaOzet` | – | `{benimBekleyen, toplamBekleyen, toplamHata, toplamAtlanan, toplamGonderilen, genelAcik, adresimVar, yonetici}` | ✔ | herkes (toplamlar yalnız yönetici için dolu); `yonetici` = uygulama yönetici yetkisiyle çalışıyor |
| `epostaListe` | `durum?` | son 200 posta (`id, durum, deneme, hata, alici, adres, cc, olay, konu, olusturma, gonderim, gonderen`) | ✔ | yalnız yönetici |
| `epostaOlayListe` | – | `[{olay, baslik, alici, konu, govde, konuVarsayilan, govdeVarsayilan, acik, zorunlu, degistirilmis, turler, cc:[{tip, sicilNo, ad, eposta}]}]` | ✔ | yalnız yönetici; 15 olay + taslak + CC (034) |
| `epostaOlayKaydet` | `olay, konu, govde` | `{tamam}` | ✔ | yalnız yönetici; yer tutucular `{alici_adi} {talep_no} {proje} {yerleske} {tarih} {saat} {sorumlu} {sorumlu_tel} {mesaj} {islem_yapan}`; günlük `EPOSTA_TASLAK` |
| `epostaOlaySifirla` | `olay` | `{tamam}` | ✔ | yalnız yönetici; taslağı varsayılana döndürür |
| `epostaOlayAc` | `olay?, acik` | `{tamam}` | ✔ | yalnız yönetici; `olay` yoksa tümü; zorunlu olay (5) kapatılamaz |
| `epostaCcKaydet` | `olay, liste:[{tip, sicilNo?}]` | `{tamam}` | ✔ | yalnız yönetici; tip YONETICILER/TALEP_SORUMLUSU/TALEP_ACAN/KISI; listeyi bütünüyle değiştirir; günlük `EPOSTA_CC` |
| `epostaAliciKaydet` | `olay, liste:[{tip, sicilNo?}], standart?:bool` | `{tamam}` | ✔ | yalnız yönetici; ek alıcı (Kime) listesini bütünüyle değiştirir; `standart:false` standart alıcıyı kapatır (zorunlu olayda kapatılamaz, ek alıcı şart); günlük `EPOSTA_ALICI` |
| `epostaKisayol` | – | `{deger, baglanti}` | ✔ | yalnız yönetici; `sistem_ayarlari.UYGULAMA_KISAYOL` (Dilim 59); `baglanti` = postada çıkacak tıklanır adres, null ise bağlantı çıkmaz (Dilim 71) |
| `epostaKisayolKaydet` | `deger` | `{tamam, deger, baglanti}` | ✔ | yalnız yönetici; tüm postalardaki işlem adı bağlantısının adresi; tırnak/boşluk temizlenir (Dilim 71) |
| `epostaGenelKaydet` | `acik` | `{tamam}` | ✔ | yalnız yönetici; `sistem_ayarlari.EPOSTA_BILDIRIM` |
| `epostaDurum` | – | `{seviye: aktif/uyari/hata, metin, uygulamaYonetici, outlookCalisiyor, outlookYonetici}` | ✔ | Dilim 52: posta göndermeden uygulama ve Outlook yetkisini denetler; bağlantı penceresindeki "Posta" satırı ve kutu rengi (30 sn'de bir) |
| `epostaBenim` | – | `[{id, durum, deneme, hata, alici, adres, cc, olay, konu, olusturma, gonderim, bekleSn}]` | ✔ | Dilim 51: kişinin KENDİ gönderdiği postalar (son 48 sa, atlananlar hariç); `bekleSn` yalnız "Gönderiliyor"da |
| `epostaTekrar` | `id?` | `{tamam}` | ✔ | Dilim 51: kişinin kendi hatalı postasını (id yoksa hepsini) yeniden sıraya alır; günlük `EPOSTA_TEKRAR` |
| `epostaOutlookOneGetir` | – | `{bulundu}` | ✔ | Dilim 51: Outlook'un açık penceresini (varsa güvenlik sınıfı onay penceresini) öne getirir |
| `epostaTani` | – | `{uygulamaYonetici, outlookCalisiyor, outlookYonetici, hesap, gonderildi, sureMs, hata, zamanasimi, yorum, yetkiDusurme}` | ✔ | Dilim 50: yetki düzeylerini denetler, Outlook varsayılan hesabına (kendine) sınama postası gönderir; Outlook'un sınıflandırma penceresi onay beklerse 45 sn sonra `zamanasimi` |
| `epostaUstlen` | – | `{adet}` | ✔ | yalnız yönetici; hatalı / adresi sonradan gelen / 1 saatten eski başka bilgisayar kuyruğunu bu bilgisayara alır |
| `epostaGonder` | – | `{gonderilen, hatali, durduruldu, sonHata}` | ✔ | herkes (yalnız kendi işlemlerinin postaları); 15 sn'lik zamanlayıcı da aynısını çağırır |
| `eslestirmeKaydet` | `bolum, rol` | `{tamam}` | ✔ | rol SORUMLU/SAHA/DISI (kapsam dışı); boş rol eşleşmeyi kaldırır (bölüm 'bekliyor'); YONETICI bölümden gelmez |
| `istisnaListe` | – | kişi istisnaları (+ kadrodan ad) | ✔ | yalnız yönetici |
| `istisnaKaydet` | `hesap, sicilNo, yonetici, sorumlu, saha, aktif, aciklama` | `{tamam}` | ✔ | son aktif yöneticiyi kaldıran işlem reddedilir (`dogrulama`) |
| `istisnaSil` | `hesap` | `{tamam}` | ✔ | son yönetici silinemez |

Yeni hata eşlemesi: sunucu 50022/50023 → `yetki`; 50020/50021/50024/50025 → `dogrulama`.

## Dilim 3 komutları (proje havuzu, takvim)
| Komut | Bağımsız değişken | Sonuç | Kapı | Not |
|---|---|---|---|---|
| `havuzListe` | – | `[{id, ustId, seviye, ad, aktif, birlestirildiId}]` | ✔ | her rolde (rolü olan) okur |
- `havuzEfor` (Yönetici): `[{id, adamGun}]` — her havuz düğümü için toplam aktif atama efor (adam-gün). Dilim 18.
| `havuzEkle` | `ustId?, ad` | `{id}` | ✔ | yalnız yönetici; seviye üstten türer (1 Ana Proje … 4 Konum); kardeşler arasında ad tekil |
| `havuzAdlandir` | `id, ad` | `{tamam}` | ✔ | birleştirilmiş kayıt değişmez |
| `havuzDurum` | `id, aktif` | `{etkilenen}` | ✔ | pasife alma altını da alır; etkinleştirme için üst aktif olmalı |
| `talepAtananAdlar` | – | `[{talepId, adlar}]` | ✔ (Yönetici/Sorumlu) | görev başlığında "atandı"; Sorumlu yalnız kendi talepleri |
| `izinRaporBilgi` | `gun?` (7/14/30) | `[{sicil,ad,gsm,tur,ilkTarih,sonTarih,durum}]` | ✔ (Yönetici/Sorumlu) | salt okunur izin/rapor bilgisi |
| `havuzArsiv` | `id, arsiv, neden?` | `{etkilenen}` | ✔ (Yönetici) | arşivle: neden zorunlu, altındakilerle pasif + arşiv; `arsiv:false` yalnız bayrağı kaldırır (pasif kalır). `havuzListe` artık `arsiv, arsivNeden, arsivTarih` döner |
| `havuzTasi` | `id, yeniUstId?` | `{tasinan}` | ✔ | kaydı başka üst kaydın altına taşır (yapraklar seviye değiştirmez); `yeniUstId` boş = Alt Proje'yi Ana Proje yap; Faaliyet → Ana Proje'ye doğrudan (Genel aracı otomatik); Ana Proje → başka Ana Projenin Alt Projesi (gerçek alt projesi yoksa) |
| `havuzSil` | `id` | `{silinen}` | ✔ | efor/talep/geçmiş görev bağı olmayan kaydı alt dalıyla kalıcı siler; bağlı kayıt varsa `dogrulama` (pasife alın). Yönetici |
| `havuzBirlestir` | `kaynakId, hedefId` | `{birlesen, tasinan}` | ✔ | aynı seviye; çocuklar taşınır, aynı adlılar birleşir; kaynak pasif + `birlestirildiId` |
| `takvimListe` | `yil?` | `[{id, baslangic(ISO), bitis(ISO), zaman, tur, ad, yillik, gun, kesilen}]` | ✔ | her rolde okur; `gun` takvim günü (yarım gün 0.5), `kesilen` yıllık izinden düşecek iş günü |
| `takvimOzet` | `yil` | `{kayit, resmiGun, idariGun, kesilenGun}` | ✔ | her rolde okur; "kesilen" yalnız bilgi (yıllık izin modülü yok) |
| `takvimKaydet` | `id?, baslangic(ISO), bitis?(ISO; boşsa tek gün), zaman(TAM/OO/OS), tur(RESMI/IDARI), ad, yillik(bool)` | `{id}` | ✔ | yalnız yönetici; kayıt tek yıl içinde ve <60 gün; yarım gün yalnız tek günde; TAM ile yarım gün çakışamaz, ÖÖ+ÖS aynı güne konabilir |
| `takvimSil` | `id` | `{tamam}` | ✔ | yalnız yönetici |
| `takvimMetinOku` | `metin, yil?` | `{satirlar:[{sira, baslangic, bitis, zaman, tur, ad, yillik}], yil, mod(STANDART/TABLO)}` | – | CSV/TSV/Excel yapıştırma ya da standart takvim liste satırları ("10-11-12 NİSAN … / 3 Gün Ramazan Bayramı (YILLIK İZİNDEN KESİLECEK)") → satırlar (sunucuya gitmez). STANDART modda yıl: sayfadaki 20xx hücresi, yoksa `yil`, yoksa `dogrulama` |
| `takvimXlsxOku` | `base64, yil?` | aynı | – | .xlsx (≤10 MB), ilk sayfa; paketsiz okuyucu |
| `takvimSablonXlsx` | `yil, satirlar[{tarih(ISO), tur, dilim, ad}]` | `{iptal, yol?, satir?}` | ✔ | Akademik Takvim şablonunu .xlsx üretir (gerçek Excel tarihi GG.AA.YYYY, listeli tür/dilim sütunları, ikinci sayfa yönerge); kayıt penceresi C# tarafında açılır; olay günlüğü DISA_AKTARIM |
| `takvimOnizle` | `satirlar[]` | `[{sira, baslangic, bitis, zaman, tur, ad, yillik, gun, durum(YENI/GUNCELLE/AYNI/HATA), hata}]` | ✔ | yazmaz; eşleşme anahtarı baslangic+bitis+zaman |
| `takvimUygula` | `satirlar[]` | `{eklenen, guncellenen, ayni}` | ✔ | ya hepsi ya hiçbiri; hatalı satır varsa `dogrulama` |
| `personelAra` | `q` (≥2 harf) | `[{sicil, ad, bolum}]` (en çok 20, yalnız aktif) | ✔ | Sorumlu/Yönetici; Saha `yetki` |
| `talepListe` | `durum?` | `[{id, kod, durum, sorumluSicil, sorumluAdi, ilkTarih, sonTarih, ana, alt, faaliyet, konum, gorevMetni, nitelik, saatBaslangic, saatBitis, gunSayisi, kisiGun, oneri, guncelleme}]` | ✔ | Yönetici hepsini, Sorumlu yalnız kendisininkini görür |
| `talepGetir` | `id` | başlık alanları + `retNedeni`, `gunler[{tarih, zaman, kisi, atananlar[{id, sicil, ad}]}]`, `oneri[{sicil, ad}]` | ✔ | form doldurma / kopyalama |
| `talepKaydet` | `id?, sorumluSicil?, ana, alt?, faaliyet, konum, saatBaslangic, saatBitis (ss:dd), gorevMetni, nitelik?, gunler[{tarih(yyyy-aa-gg), zaman(TAM/OO/OS), kisi}], oneri[sicil], gonder` | `{id, kod, durum, uyari}` | ✔ | yeni ya da (TASLAK/ONAY_BEKLIYOR iken) değiştir; `gonder` → ONAY_BEKLIYOR; havuzda olmayan ad `kaynak='TALEP'` ile eklenir; hafta sonu/tatil → `uyari` (engellemez); `sorumluSicil` yalnız Yönetici için |
| `talepGeriCek` | `id` | `{tamam}` | ✔ | yalnız TASLAK/ONAY_BEKLIYOR; sahibi ya da Yönetici |
| `atamaAdaylar` | `talepId, q?` | `[{sicil, ad, bolum, onerildi, gecmis, buTalepte, cakisanGun}]` (en çok 60; önerilen › proje geçmişi › az çakışma) | ✔ | yalnız Yönetici |
| `atamaCakismaKontrol` | `talepId, atamalar[{sicil, tarih, zaman}]` | `[{sicil, ad, tarih, zaman, cakisanTalepId, cakisanKod, cakisanZaman, cakisanSorumlu}]` | ✔ | kaydetmez; karar kutusunu doldurur |
| `atamaOnayla` | `talepId, atamalar[], karar` (`REDDET` varsayılan / `CIKAR`) | `{talepId, durum, atanan, cikarilan, uyari}` | ✔ | çakışmada `REDDET` → hata kodu `cakisma` (50030); `CIKAR` çakışan atamaları çıkarır, o talebin sorumlusuna bildirim yazar |
| `talepReddet` | `id, neden` (zorunlu) | `{tamam}` | ✔ | yalnız ONAY_BEKLIYOR; sorumluya bildirim |
| `bildirimListe` | `hepsi?` | `[{id, tur, mesaj, talepId, tarih, okundu}]` | ✔ | yalnız kendi bildirimleri (varsayılan okunmamışlar) |
| `bildirimOkundu` | `id?` (boşsa hepsi) | `{tamam}` | ✔ | |
| `matrisHafta` | `bas (yyyy-aa-gg; sunucu pazartesiye çeker), bolum?, ana?, q?, sadeceGorevli? (varsayılan true)` | `[{sicil, ad, bolum, hucreler[{tarih, zaman, talepId, kod, ana, alt, faaliyet, konum, saat, sorumlu}]}]` | ✔ | kayıtlı her rol; yalnız AKTIF atamalar; `ana` filtresi görevli şartı getirir |
| `matrisSurum` | `bas` | `{surum}` | ✔ | haftanın atama `rowversion` + satır sayısı; arayüz 30 sn'de bir sorar |
| `matrisBolumler` | – | `[bolum]` | ✔ | filtre listesi |
| `matrisExcel` | `bas, bolum?, ana?, q?, sadeceGorevli?` | `{iptal, yol?, satir?}` | ✔ | kayıt penceresi açar; `.xlsx` (Sicil, Personel, Bölüm, 7 gün) yazar; iptalde `iptal:true` |
| `matrisEposta` | `bas, bolum?, ana?, konum?, q?, sadeceGorevli?, sadeceMusait?, sadeceSaha?, adres, cc?, konu?, not?, icerik?` | `{gonderildi, alici, satir, gorev}` | ✔ | Dilim 81: `matrisExcel` ile aynı tablo, HTML e-posta olarak; kime ≥1 (en çok 30 adres, `;` ayraçlı), konu ≤200, not ≤1000; gönderen = kişinin Outlook hesabı; olay `MATRIS_EPOSTA` |
| `matrisEpostaOnizle` | `matrisEposta` ile aynı (adres isteğe bağlı) | `{konu, kime[], cc[], html, satir, gorev}` | – | Dilim 97: gönderilecek e-postanın önizlemesi; hiçbir şey gönderilmez. `icerik`: `tablo`, `gorev` ya da `tablo,gorev` (varsayılan `tablo`) |
| `personelEpostaAra` | `q` (≥2 harf) | `[{sicil, ad, bolum, eposta}]` | yalnız Yönetici | Dilim 97: alıcı kutusunda ad/adres yazınca Özlük kadrosundaki (aktif, e-postalı) kişilerin adresleri; en çok 15 |
| `matrisHtml` | `bas, bolum?, ana?, konum?, q?, sadeceGorevli?, sadeceMusait?, sadeceSaha?, not?` | `{html, satir}` | ✔ | Dilim 82: e-postadakiyle aynı HTML tablo (yazdır/PDF için); olay `MATRIS_YAZDIR` |
| `ikameGeriAl` | `talepId, sicil (eski kişi), zaman (denetim günlüğündeki zamanHam)` | `{tamam, geriAlinan}` | Yönetici | Dilim 82: yerine atanan kişi çıkarılır, eski kişi geri gelir (bugün ve sonrası); çakışma/izin/rapor kontrolü; bildirim yok; `IKAME_GERI_AL` |
| `adresListeleri` | – | `[{id, ad, adresler}]` | ✔ | Dilim 82: kişinin KENDİ kayıtlı e-posta adres listeleri |
| `adresListeKaydet` | `ad, adresler` | `{id, ad, adresler}` | ✔ | aynı adla varsa günceller; adresler doğrulanır (en çok 30), en çok 50 liste |
| `adresListeSil` | `id` | `{tamam}` | ✔ | yalnız kendi listesi |
| `haftalikOzetAyar` | – | `{acik, saat, sorumlu, saha, ek, telafi}` | Yönetici | Dilim 83: otomatik haftalık özet ayarları |
| `haftalikOzetAyarKaydet` | `acik, saat (SS:DD), sorumlu, saha, ek, telafi` | `{tamam}` | Yönetici | saat doğrulanır; `HAFTALIK_OZET_AYAR` |
| `talepYenidenAc` | `id`, `neden` | `{talepId, durum}` | Yönetici | ATANAMADI görevi ONAY_BEKLIYOR'a döndürür (neden ≥3 karakter); atanamadı günü kayıtları silinir, geçmiş işlem günlüğünde kalır |
| `epostaEksikListe` | – | `[{sicil, ad, bolum, neden}]` | Yönetici | e-postası olmayıp 14 gün içinde görevi olan / açık görev sorumlusu / Merkez Yönetici kişiler |
| `epostaMuafListe` | – | `[{sicil, ad, bolum}]` | Yönetici | e-posta bilgilendirmesi almayacak kişiler |
| `epostaMuafKaydet` | `liste: [sicil]` | `{tamam}` | Yönetici | listeyi bütünüyle değiştirir; en çok 300, kadroda olmalı |
| `haftalikOzetEkListe` | – | `[{sicil, ad, eposta, aktif}]` | Yönetici | Yönetici'nin belirlediği ek alıcılar |
| `haftalikOzetEkKaydet` | `liste: [sicil]` | `{tamam}` | Yönetici | listeyi bütünüyle değiştirir; en çok 50, kadroda olmalı |
| `haftalikOzetGecmis` | – | `[{hafta, sicil, ad, tur, durum, hata, zaman}]` | Yönetici | son 200 gönderim kaydı |
| `haftalikOzetOnizle` | `hafta?` (yyyy-MM-dd; yalnız bu/önümüzdeki hafta), `tekrar?` (Dilim 98: gönderilmişlere de) | `[{sicil, ad, eposta, tur}]` | Yönetici | bu hafta gidecekler (kayıt yazmaz) |
| `haftalikOzetGonder` | `hafta?` (yyyy-MM-dd; yalnız bu/önümüzdeki hafta), `tekrar?` (Dilim 98: gönderilmişlere de) | `{hafta, gonderilen, hatali, atlanan, durduruldu, sonHata}` | Yönetici | şimdi gönder (bu hafta; HATA olanlar yeniden denenir); Yönetici'nin Outlook'uyla |
| `canliKontrol` | – | `[{sira, kontrol, zorunlu, tamam, ayrinti}]` | Yönetici | canlıya geçiş kontrol listesi (8 madde) |
| `canliyaGec` | `onay` (`CANLI`), `minSurum?` | `{tamam}` | Yönetici | zorunlu maddeler tamamsa ORTAM=CANLI (tek yönlü); asgari sürümü ayarlar |
| `eskiAktarDurum` | – | `{talep, atama, izin, rapor, gecmis, havuz, ortam}` | Yönetici | `kaynak='ESKI_ARAC'` sayıları |
| `eskiAktar` | – | `{iptal}` ya da `{iptal:false, dosya, ozet, sonuc}` | Yönetici | dosya seçer, planlar, tek işlemde yazar; yalnız TEST; ikinci aktarım reddedilir |
| `eskiAktarGeriAl` | `onay` (`GERIAL`) | `{tamam}` | Yönetici | yalnız eski araç kayıtlarını siler; yalnız TEST |
| `eskiVeriDenetle` | `maskele?` (varsayılan true) | `{iptal:true}` ya da `{iptal:false, dosya, sayilar, metin}` | ✔ | Dilim 3b. Yalnız Merkez Yönetici (kadro listesi sunucuda reddeder). STA dosya seçim penceresi açar, `.db`yi SALT OKUNUR okur, hiçbir şey yazmaz. `metin` düz rapor, `sayilar` ekran özeti |

Girdi sütunları (başlık yoksa sıra): Tarih; Ad; Zaman dilimi; Tür (son ikisi isteğe bağlı: Tüm gün, Resmi tatil). Başlık varsa sütunlar adından bulunur. Tarih biçimleri: gg.aa.yyyy, yyyy-aa-gg, gg/aa/yyyy.

## Dilim 7 komutları (izin, rapor, kişisel görev)
| Komut | Girdi | Çıktı | Yetki | Not |
|---|---|---|---|---|
| `izinKaydet` | `sicil?` (vekaleten), `tur, aciklama?, gunler[{tarih, zaman}], karar?` (`REDDET`/`CIKAR`) | `{id, kod, durum}` | herkes (kayıtlı) | Yönetici: anında ONAYLANDI; çakışan atamada `REDDET` → hata kodu `cakisma` (50030); diğerleri ONAY_BEKLIYOR + Yöneticiye bildirim |
| `izinOnayla` | `id, karar?` | `{id, durum, cikarilan}` | Yönetici | çakışmada `cakisma`; `CIKAR` atamadan çıkarır + sorumluya bildirim |
| `izinReddet` | `id, neden` (≥3) | `{tamam}` | Yönetici | |
| `izinGeriCek` | `id` | `{tamam}` | sahibi (ONAY_BEKLIYOR); Yönetici ONAYLANDI da | |
| `izinKisalt` | `id, yeniSon` | `{tamam}` | Yönetici | kalan gün yoksa GERI_CEKILDI |
| `izinListe` | `durum?, sicil?` | `[{id, kod, sicil, ad, bolum, durum, tur, aciklama, vekaleten, retNedeni, ilkTarih, sonTarih, gunSayisi, cakisanAtama, gunler[]}]` | herkes | Yönetici hepsini, diğerleri kendi kayıtlarını görür |
| `raporEvrakSec` | – | `{iptal, yol?, ad?, boyut?}` | herkes | açma penceresi (STA); PDF/JPG/PNG ≤10 MB |
| `raporKaydet` | `sicil?, ilkTarih, sonTarih, aciklama?, evrakYol` | `{id, kod, izinIptal, cakisanAtama, durum}` | herkes | Yönetici dışı girişte durum `ONAY_BEKLIYOR` (etkisiz); dosya C# tarafında okunur, tür imzadan doğrulanır; izin günleri iptal, çakışan atama durur + bildirim |
| `raporOnayla` | `id, ilkTarih?, sonTarih?` | `{id, kod, izinIptal, cakisanAtama}` | Yönetici | onay bekleyen raporu AKTIF yapar (tarih düzeltilebilir), izin iptali/atama durması bu anda uygulanır (Dilim 55) |
| `raporReddet` | `id, neden` | `{tamam}` | Yönetici | onay bekleyen raporu reddeder, kişiye bildirim |
| `raporIptal` | `id, neden` (≥3) | `{tamam}` | sahibi / Yönetici | |
| `raporListe` | `sicil?, iptalDahil?` | `[{id, kod, ..., evrakAdi, evrakBoyut, cakisanAtama}]` | herkes | evrak baytı dönmez |
| `raporEvrakKaydet` | `id` | `{iptal, yol?}` | sahibi / Yönetici | kayıt penceresi |
| `gorevlerim` | `bas?, bit?` | `[{tarih, zaman, kod, ana, alt, faaliyet, konum, saat, sorumlu}]` | herkes | kendi AKTIF atamaları (varsayılan −14/+90 gün) |

Dilim 67: `matrisHafta` hücresine `yonetilebilir` (bool: Yönetici ya da görevin güncel Proje Sorumlusu/talebi açan; arayüz "Görevi Yönet" düğmesini buna göre gösterir).
`matrisHafta` satırına `izinler[{tarih, zaman, tur (IZIN/RAPOR), durum, kod}]` eklendi.

## Dilim 8 komutları (iptal, erken bitiş, ikame, revize, devir)
| Komut | Girdi | Çıktı | Yetki | Not |
|---|---|---|---|---|
| `dosyaKaydet` | `ad (.csv/.txt), metin, sayfa?` | `{iptal, yol?}` | herkes (kapı yok) | C# kayıt penceresi açar; UTF-8 BOM ile yazar. Kaydedilirse (Dilim 43) `sayfa` koduna göre `DISA_AKTARIM` olayı yazılır (`ayarlar:log` → `LOG_CSV_AKTAR`). |
| `talepProjeDegistir` | `talepId, ana, alt?, faaliyet, konum, neden?` | `{id, havuzId}` | Yönetici | yalnız KISMEN/TAMAMEN_ATANDI; adlarla yol çözülür (yoksa oluşturulur; pasif/birleştirilmiş ad reddedilir); atamalar korunur, bildirim + log |
| `talepIptal` | `id, neden` (≥3) | `{tamam}` | Yönetici; Sorumlu kendi talebi | yalnız KISMEN/TAMAMEN_ATANDI ve geçmiş günü AKTIF atama yoksa; atamalar kalkar, kişilere `GOREV_IPTAL` bildirimi |
| `talepTasi` | `id, yeniIlk, neden` | `{talepId, durum, fark, cakisan}` | Yönetici | görevi başka tarihe taşır (ertele/öne al; arayüz bunun yerine `revizeIste` + kaydırılmış gün listesi kullanır, sunucu kaydırmayı tanır): günler ve atamalar aynı gün sayısı kadar kayar, çakışan atamalar çıkarılır (`GOREV_ERTELENDI` bildirimi) |
| `talepSil` | `id` ya da `hepsi: true` | `{silinen}` | Yönetici | kapalı (reddedilen / geri çekilen / iptal) görevi kalıcı siler; `hepsi` tüm kapalıları siler. Bağlı gün, atama, bildirim, e-posta, revize kayıtları da gider; `islem_log`'a `TALEP_SIL` yazılır (Dilim 70, `sp_talep_sil`). Açık görev silinmez. |
| `talepErkenBitir` | `id, yeniSon, neden` | `{talepId, durum}` | Yönetici; Sorumlu kendi talebi | yeni son gün sonrası gün ve atamalar kalkar (`ERKEN_BITIS` bildirimi) |
| `atamaGunAtanamadi` | `talepId, neden, (tarih, zaman) ya da gunler:[{tarih,zaman}]` | `{talepId, durum, eksik, gun}` | Yönetici | Atama yapılamayan günü bildirir (talebi reddetmeden): o gün/dilimin eksik kişi sayısı talepten düşer, sorumluya bildirim gider |
| `atamaCikar` | `talepId, sicil, tarih?, zaman?, neden` | `{talepId, durum, cikarilan}` | Yönetici | tarih boşsa kişinin tüm aktif atamaları |
| `atamaIkame` | `talepId, eski, yeni, bastan?, gun?, karar?, neden?` | `{talepId, durum, degisen, cikarilan, uyari}` | Yönetici | çakışmada `REDDET` → `cakisma` (50030); `CIKAR`; izin/rapor `izin_rapor` |
| `sorumluDevret` | `talepId, yeniSicil, neden?` | `{tamam}` | Yönetici | kapanmış talepte yok; her iki sorumluya bildirim |
| `sorumluDevirListe` | `talepId` | `[{id, eski, yeni, neden, hesap, tarih}]` | Yönetici; Sorumlu kendi talebi | |
| `talepDenetim` | `talepId` | `[{zaman, kullanici, olay, ayrinti}]` | Yönetici | görev bazlı tam günlük: talep, revize, devir, atama, çıkarma, ikame (en yeni üstte, en çok 500) |
| `sistemAyarListe` | – | `[{anahtar, deger, aciklama, guncelleme}]` | Yönetici | izinli ayarlar: MIN_UYGULAMA_SURUMU, ATAMA_UFKU_GUN |
| `sistemAyarKaydet` | `anahtar, deger` | `{tamam}` | Yönetici | ufuk 1–365; asgari sürüm biçimi 1.2.3 ve çalışan exe sürümünden büyük olamaz; islem_log SISTEM_AYAR |
| `eksikKontenjan` | `gun?` (3) | `[{talepId, kod, gorev, sorumlu, ilkEksikTarih, eksikKisiGun}]` | Yönetici | başlamasına `gun` gün kalan ve kadrosu eksik görevler |
| `personelTakvim` | `sicil, yil, ay` | `[{tarih, zaman, tur(GOREV/IZIN/RAPOR), etiket, talepId}]` | Yönetici | kişinin aylık görev/izin/rapor günleri |
| `atamaCikarmaGeriAl` | `talepId, sicil, zaman` | `{tamam}` | Yönetici | denetim günlüğündeki çıkarmayı geri alır (bugün ve sonrası; çakışma/izin/rapor/kontenjan dolu ise reddeder) |
| `eskiKayitTemizle` | `ay?` (18), `sadeceSay?` (true) | `{ay, sinirTarih, epostaSilinecek, epostaSilinen, epostaToplam, gunlukToplam}` | Yönetici | `ay` aydan eski gönderilmiş/atlanmış e-posta kuyruğu satırları; işlem günlüğü değişmez, silinmez |
| `revizeIste` | `talepId, gorevMetni?, nitelik?, saatBaslangic?, saatBitis?, gunler?[{tarih, zaman, kisi}], neden?, yeniSorumlu?` | `{id, kod, durum}` | Yönetici (anında uygular); Sorumlu kendi talebi (BEKLIYOR) | bir talepte tek bekleyen revize; boş alan değişmez |
| `revizeOnayla` | `id` | `{id, durum}` | Yönetici | atanmış kişiden az kişi sayısı / atanmış gün kaldırma → `dogrulama`, revize bekler |
| `revizeReddet` | `id, neden` (≥3) | `{tamam}` | Yönetici | |
| `revizeGeriCek` | `id` | `{tamam}` | isteyen Sorumlu / Yönetici | |
| `revizeListe` | `talepId?, durum?` | `[{id, kod, talepId, talepKod, durum, isteyen, neden, gorevMetni, nitelik, saatBaslangic, saatBitis, gunler[], tarih, retNedeni, yeniSorumlu}]` | Yönetici hepsi; Sorumlu kendi talepleri | |

## Dilim 9 komutları (analiz ve arşiv)
| Komut | Girdi | Çıktı | Yetki | Not |
|---|---|---|---|---|
| `analizAnaProjeler` | – | `[ad]` | Yönetici, Sorumlu | filtre listesi |
| `analizProje` | `bas, bit, ana?` | `[{ana, alt, faaliyet, adamGun, kisi, gun, talep, ilk, son}]` | Yönetici (tümü), Sorumlu (kendi talepleri) | en çok 3 yıl; TAM=1,0 ÖÖ/ÖS=0,5 |
| `analizPersonel` | `bas, bit, bolum?, q?` | `[{sicil, ad, bolum, adamGun, gun, proje, izinGun?, raporGun?, projeler[{ana, adam_gun}]}]` | aynı | `izinGun/raporGun` yalnız Yönetici (Sorumlu'da null); görevi ya da izni/raporu olanlar |
| `analizPersonelDetay` | `sicil, bas, bit` | `[{tarih, zaman, tur (GOREV/IZIN/RAPOR), ana, alt, faaliyet, konum, kod, sorumlu}]` | aynı | izin türü `faaliyet` alanında gelir; izin/rapor satırları yalnız Yönetici |
| `arsivGecmis` | `q?, ana?` | `[{id, personel, bolum, proje, gorevMetni, sorumlu, kaynak, aktarim}]` | Yönetici, Sorumlu | tarihsiz eski görevler, en çok 2000 satır |
| `analizExcel` | `tur` (`proje`/`personel`/`detay`/`arsiv`), `bas, bit`, filtreler, `sicil` (detay) | `{iptal, yol?, satir?}` | aynı | kayıt penceresi; sayı sütunları sayısal hücre |

## Dilim 11 – Senaryo tamamlama
| Komut | Girdi | Çıktı | Yetki | Not |
|---|---|---|---|---|
| `talepIletisim` | `talepId` | `{talepId, kod, sahaNotu, sorumluAd, sorumluGsm, vekilAdi?, atananlar?[{sicil, ad, bolum, gsm}]}` | Yönetici; kendi talebinin Sorumlusu; atanmış Saha | `atananlar` yalnız aktif atama varken ve Yönetici/Sorumlu için |
| `sayaclar` | – | `{bekleyenTalep?, izinOnay?, raporOnay?, revizeBekleyen, ikameUyari, onaylanan?, reddedilen?, bildirim}` | kayıtlı herkes | sekme rozetleri ve KPI kartları; role göre boş alanlar; Yönetici için ayrıca `sahadaBugun`, `sahaToplam` (Dilim 14) |
| `nabiz` | – | `{islem, bildirim, okunmamis, posta}` (yalnız değişim işaretçileri) | kayıtlı her kişi | Dilim 92: ~10 sn yoklama; değer değişmedikçe arayüz hiçbir şey yenilemez |
| `ikameBekleyenler` | – | `[{talepId, kod, ad, sicil, ilk, son, gun, neden (RAPOR/AYRILDI/BIRIM)}]` | Yönetici (tümü), Sorumlu (kendi) | ileri tarihli aktif atama |

Değişen: `matrisHafta`/`matrisExcel` + `konum?` (yerleşke süzgeci, son isteğe bağlı bağımsız değişken); `atamaAdaylar` + `toplamGorev, adamGun, yerlesker, talepGun, izinRaporGun`; `analizPersonel` + `musaitGun?` (yalnız Yönetici), `tatilGun`, `tatilCalismaGun`; `rapor evrakı` dosya adı `Ad_Soyad_yyyymmdd_KOD.uzantı`; `talepKaydet/revizeIste` `nitelik` = Saha / Operasyon Notu (≤1000).

## Dilim 12 – Senaryo eksikleri
| Komut | Girdi | Çıktı | Yetki |
|---|---|---|---|
| `rolPersonel` | `rol` (SORUMLU/SAHA), `q?` | `[{sicil, ad, bolum}]` | SORUMLU: Yönetici; SAHA: Yönetici, Sorumlu |
| `logListe` | `bas?, bit?, islem?, q?, ust?` | `[{id, zaman, kullanici, adSoyad, islem, nesne, nesneId, ayrinti}]` | Yönetici |
| `raporDuzelt` | `id, ilkTarih, sonTarih, neden?` | `{id, kod, izinIptal, cakisanAtama}` | Yönetici |
| `revizeFazlalik` | `id` | `[{atamaId, tarih, zaman, sicil, ad, atanmis, yeni, fazla}]` | Yönetici |
| `revizeMusaitlik` | `id` | `[{tarih, zaman, sicil, ad, durum (MUSAIT/GOREV/IZIN/RAPOR)}]` | Yönetici, talebin Sorumlusu |
| `analizAtanamayan` | `bas, bit, ana?` | `[{id, talepId, kod, tarih, zaman, ana, faaliyet, yerleske, eksik, neden, kaydeden, zamani}]` | Yönetici, Sorumlu (kendi) |
| `aciktaGunler` | `gun?` (varsayılan 14) | `[{talepId, kod, tarih, zaman, istenen, atanan, eksik, sorumlu, ana, yerleske}]` | Yönetici |
| `analizKirilim` | `bas, bit, ana?` | `[{ana, alt, yerleske, sicil, ad, adamGun, gun}]`; Excel: `analizExcel tur=kirilim` | Yönetici, Sorumlu (kendi) |
| `kadroTahmin` | `gun?` (1–31, varsayılan 14) | `[{tarih, tatil, gerekli, atanan, eksik, musait, durum (TAMAM/ACIK/RISK), talepler:[{talepId, kod, gorev, sorumlu, eksik}]}]` | Yönetici | Dilim 99 (`sp_kadro_tahmin`, 074): bugünden başlayarak gün gün gerekli/atanmış/eksik kişi-gün ve müsait saha kişi-günü; eksik müsaitten fazlaysa `RISK` |
| `yukDengesi` | `bas, bit, bolum?` (en çok 1 yıl) | `[{sicil, ad, bolum, adamGun, gun, gorev, izinGun, raporGun, calisilabilir, doluluk, ortalama, durum (BOSTA/YUKSEK/DUSUK/DENGELI)}]` | Yönetici | Dilim 99 (`sp_yuk_dengesi`, 074): aktif saha personelinde doluluk = adam-gün ÷ çalışılabilir gün (iş günü − onaylı izin − rapor) |
| `planlamaExcel` | `tur` (`tahmin`/`yuk`), `gun?` (tahmin), `bas, bit, bolum?` (yük) | `{iptal, yol?, satir?}` | Yönetici | Dilim 99: kayıt penceresi; kadro tahmini ya da yük dengesi .xlsx; olay günlüğüne `DISA_AKTARIM` (`PLANLAMA_EXCEL`) yazılır |
| `talepListeExcel` | `durum?` | `{iptal, yol?, satir?}` | herkes (kendi kapsamı) | Dilim 99: `sp_talep_listele` çıktısı .xlsx; kapsamı sunucu belirler (Sorumlu yalnız kendi talepleri); olay günlüğüne `TALEP_EXCEL` yazılır |

Değişen: `revizeOnayla` + `cikar?: [atamaId]` (çıkarılacaklar önce çıkarılır); `matrisHafta/matrisExcel` + `sadeceMusait?`. Arayüz: menüde Kadro/Eşleştirme/İstisna/Eski veri/Sistem yerine **Ayarlar** (sekmeli).

Dilim 16: `matrisHafta`/`matrisExcel` yeni `sadeceSaha`; `matrisHafta` satırında `gsm`, hücrede `sorumluGsm` (yalnız Yönetici/Sorumlu için dolu). `atamaAdaylar` yalnız SAHA rolü. `atamaOnayla` ufuktan ilerisini reddeder.

Dilim 19: yeni komut yok; Haftalık Özet arayüzü yeniden düzenlendi (bkz. docs/DILIMLER.md).

Dilim 20: `eslestirmeListe` + `sonZaman, sonKullanici`; `eslestirmeKaydet` rol `DISI` kabul eder (019_yetki_kapsam_disi.sql).

Dilim 24: yeni komut yok; `takvimOzet` + `akademikGun`; `takvimKaydet`/`takvimUygula` tür `AKADEMIK` kabul eder (021).

## Dilim 43 – Denetim Merkezi (İşlem Günlüğü)
Çift katmanlı denetim: `gorev.islem_log` (veri değişiklikleri, süresiz) + `gorev.olay_log` (okuma, dışa aktarım, oturum, 50023/50024 engelleri, arayüz hareketleri; saklama `OLAY_SAKLAMA_AY`, varsayılan 12 ay). Kullanıcıyı sunucu yazar. Ayrıntı: `docs/MIMARI.md` "Denetim Merkezi".

| Komut | Bağımsız değişken | Dönüş | Yetki | Not |
|---|---|---|---|---|
| `denetimListe` | `bas?, bit?, katman? (ISLEM/OLAY), alan?, tip?, q?, ust? (≤5000), ac?` | `[{kayitNo, katman, zaman, alan, tip, islem, yordam, kullanici, adSoyad, surum, nesne, nesneNo, ayrinti, bugun}]` | Yönetici | İki katmanın birleşimi, en yeni önce. `ac: true` ise ekranın açılışı `LOG_GORUNTULE` olarak yazılır. |
| `denetimOzet` | – | `[{katman, alan, tip, adet, bugun, son}]` | Yönetici | KPI şeridi ve alan kartları için tüm süre sayaçları |
| `denetimKapsam` | – | `[{yordam, yazar, islemLog, olayLog}]` | Yönetici | Sunucudaki yordam tanımlarından veri yazan yordamların `islem_log`'a yazıp yazmadığı (sezgisel) |
| `olayTemizle` | `onay` (`TEMIZLE`) | `{silinen, saklamaAy}` | Yönetici | Saklama süresi dolan `olay_log` kayıtlarını siler; `islem_log`'a dokunmaz; işlem `islem_log`'a yazılır |
| `olayToplu` | `olaylar: [{a (alan), t (Sekme/Düğme/Kart/Satır/Filtre/Sayfa/Pencere/Seçim), ad}]` | `{yazilan}` | kayıtlı kullanıcı | Arayüzün 10 sn'lik yığını; alan/tür beyaz listeyle doğrulanır, etiket 60 karaktere kısaltılır, en çok 300 olay; girilen değerler gönderilmez |
| `oturumBildir` | `durum` (`ac`/`yetkisiz`/`surum_red`/`kapat`), `ayrinti?` | `{kaydedildi}` | herkes (kapı yok) | Giriş, yetkisiz giriş, sürüm reddi olayı. Kayıtsız hesap yalnız `OTURUM` tipinde yazabilir. Pencere kapanışı (`OTURUM_KAPAT`) uygulama tarafından yazılır. |

Merkezi olay kancası (`Bridge`): başarılı `izinListe`, `raporListe`, `analizPersonel`, `analizPersonelDetay` (OKUMA); `matrisExcel`, `analizExcel`, `planlamaExcel`, `talepListeExcel`, `dosyaKaydet` (DISA_AKTARIM; kayıt penceresi iptal edilmişse yazılmaz) için olay yazılır. Herhangi bir komut 50023/50024/50030/50031 ile reddedilirse hata olayı (`YETKI_HATASI`/`DOGRULAMA`) yazılır. Rapor evrakı açılışı sunucuda (`sp_rapor_evrak`) yazılır. Olay yazımı en iyi çabadır: başarısızlığı komutu bozmaz.

Dilim 47: `eslestirmeHaricKaydet` (031_personel_haric.sql); `kadroListe.haric`; `fn_talep_yetkili` (030).

Dilim 49: `epostaOlayListe/OlayKaydet/OlaySifirla/OlayAc/CcKaydet` (034_eposta_taslak.sql); `epostaListe.cc/olay`.
Dilim 48: `epostaOzet/Liste/TurListe/TurKaydet/GenelKaydet/Ustlen/Gonder` (033_eposta_bildirim.sql); `kadroListe.eposta` (032_eposta_kadro_esitleme.sql).
