# Mimari

## 1. Katmanlar
```mermaid
flowchart TB
  subgraph EXE[Gorevlendirme.App.exe]
    UI[WebView2: gömülü arayüz]
    BR[Bridge: adlandırılmış komutlar]
    SV[Services]
    DT[Data: SqlService, ConnInfo, Migrator]
    SEC[Security: Surum, Yetki]
  end
  subgraph SQL[SST_Ozluk @ TOKA03]
    G[gorev.* tablolar, yordamlar]
    D[(dbo.* Özlük: yalnız okuma)]
  end
  UI --> BR --> SV --> DT --> G
  SV --> SEC
  G -. sp_ozluk_esitle: yalnız SELECT / EXEC sp_ben .-> D
```
Arayüz ham SQL göndermez. Uygulama `gorev` yordamlarını çağırır; yazma yalnız yordamla (`gorev_sahip` bağlamı).

## 2. Kimlik ve rol çözümü
```mermaid
sequenceDiagram
  participant U as Kullanıcı (Windows)
  participant A as exe
  participant S as gorev.sp_ben
  U->>A: açar
  A->>S: bağlan (ORIGINAL_LOGIN)
  S->>S: gorev.personel (aktif) kullanıcı adı eşleşmesi
  S->>S: rol_bolum_eslestirme (bölüm → rol) + kullanici_yetki_istisna (üzerine yazar)
  alt kayıtsız / pasif / yetkisiz
    S-->>A: hiçbir veri yok, "Yetkisiz Erişim" ekranı
  else
    S-->>A: roller (çoklu rolde görünüm geçişi), ad, telefon
  end
```
Giriş denetimi yalnızca `gorev` tablolarına bakar (dbo okuması yok). En az 1 aktif yönetici zorunlu (tetikleyici).

## 3. Kadro eşitleme (`sp_ozluk_esitle`)
1. Çağıran: gorev yöneticisi **ve** Özlük'te aktif `yonetici` ya da tüm kurum kapsamlı (`kapsam_org_id` boş). Aksi halde hata.
2. `dbo.personeller` → `#ozluk` (beş alan + ayrılış durumu); `dbo.sp_ben` → `#ben` (rol doğrulaması). Özlük satır düzeyi güvenliği çağıranın kapsamıyla süzer.
3. Güvenlik kapısı: okunan satır < aktif `gorev.personel` sayısının %80'i ise iptal.
4. `MERGE gorev.personel` (sicil_no anahtar): ekle, güncelle, ayrılanı pasife al; asla silme. Başarıda `son_esitleme` ayarı güncellenir.
5. Tetik: Özlük yöneticisi girişinde otomatik + "Kadroyu Özlük'ten eşitle" düğmesi. Diğerlerinde düğme kapalı, "son eşitleme" görünür.

## 4. Ortam ve sıfırlama
`gorev.sistem_ayarlari.ORTAM` (`TEST`/`CANLI`) sıfırlama betiklerini korur; ayrıntı `docs/SQL.md` §5.

## 5. Eşzamanlılık
Onay/atama yordamları `SERIALIZABLE` + `UPDLOCK`: aynı personel, aynı gün ve dilimde çakışma sunucuda yakalanır (rapor 50002, izin 50003, atama 50004). Ekranlar 30 sn'de bir yenilenir (`rowversion` ile değişiklik yoklaması; yalnız değişen veri çekilir).

## Dilim 1 ekleri
- **Kurulum sırası:** `Migrator.UygulaAsync` → (1) sahip kontrolü: `gorev` şeması başka sahiple varsa dur; (2) `CREATE USER gorev_sahip WITHOUT LOGIN`, `CREATE SCHEMA gorev AUTHORIZATION gorev_sahip`, `gorev.sema_surumleri`; (3) bekleyen betikler, her biri ayrı işlemde ve `sp_getapplock 'gorev_sema'` altında.
- **Sürüm kapısı:** `gorev.sp_surum_bilgi` (herkes çağırır) → `Surum.Denetle(uygulama, MIN_UYGULAMA_SURUMU, şema, hedef)` → engel `AppState.Engel`'e yazılır, `kapiGerekli` komutlar reddedilir.
- **Okuma/yazma:** `gorev_kullanici` yalnızca `EXECUTE ON SCHEMA::gorev` alır; tablolara doğrudan yetkisi yoktur. Yordamlar `WITH EXECUTE AS OWNER` (= `gorev_sahip`) çalışır; `ORIGINAL_LOGIN()` gerçek bağlanan hesabı verir.

## Dilim 2: kimlik ve arayüz katmanı
- C#: `KimlikService` (`gorev.sp_ben`), `KadroService` (kadro/eşleştirme/istisna yordamları), `Gorunum` (rol→görünüm listesi ve varsayılan), `SqlHata` (sunucu hata no → arayüz kodu), `SqlService.ProcAsync` (yalnız adlandırılmış yordam), `KimlikCommands` (köprü; hepsi sürüm kapısına tabi).
- Arayüz (`ui-src/app/`): 001 köprü, 002 ortak (h(), durum, toast), 003 sistem, 004 kadro/eşleştirme/istisna, 005 kabuk (başlık, ORTAM rozeti, görünüm menüsü, menü), 006 başlangıç (sürüm durumu → `ben` → Yetkisiz ya da kabuk). Yetki kararı sunucudadır; arayüzdeki menü yalnızca görünümdür.

## Dilim 3: havuz ve takvim
- SQL `004_havuz_takvim.sql`: `proje_havuzu` (ağaç, `ust_id` + `seviye` CHECK, kardeşler arası tekil ad: iki filtreli tekil dizin), `takvim_tatil` (004 ilk sürüm: tarih+dilim; 005 ile yeniden kuruldu, aşağıya bakın), `fn_kayitli_mi()` (`sp_ben` ile aynı rol çözümü; listeleme yordamlarının kapısı), yazma yordamları `fn_yonetici_mi()` ile kilitli. Geçici tablolar `COLLATE DATABASE_DEFAULT` (tempdb harmanlaması farklı olabilir; CI bunu yakaladı).
- Birleştirme yumuşaktır: kaynak silinmez, pasif olur ve `birlestirildi_id` hedefi gösterir; Dilim 4+ tabloları eski kimliği buradan çözer.
- C#: `HavuzService`, `TakvimService`, `TakvimCozumleyici` (iki kip: STANDART = resmi takvim tablosunun liste satırları, günler/aralık/yarım gün/yıllık izin işareti ve yıl hücresi; TABLO = sütunlu CSV/TSV, başlık varsa adından; Türkçe I/İ katlama), `XlsxOkuyucu` (ZipArchive+XDocument, DTD kapalı, 50 MB girdi / 20 000 satır sınırı, tarih biçimli sayıları ISO'ya çevirir). Sunucu yine her satırı doğrular.
- SQL `005_takvim_standart.sql` (takvim revizyonu, 18.11.2026; kullanıcının 2024_Takvim.xlsx standardı): `takvim_tatil` aralıklı kayıt olur (`baslangic`, `bitis`, `zaman_dilimi`, `tur` RESMI/IDARI, `yillik_izinden_kesilir`); AKADEMIK türü kalktı (eski satırlar IDARI'ye, tek günlük kayıt olarak taşındı). CHECK: bitiş≥başlangıç, tek yıl, <60 gün, yarım gün yalnız tek günde. `fn_takvim_cakisma` (ÖÖ+ÖS serbest), `fn_is_gunu` (DATEFIRST'ten bağımsız hafta içi sayımı), `sp_takvim_ozet`. Yıllık izin toplamı yalnız bilgidir.

## Talep (Dilim 4)
- SQL `006_talep.sql`: `talepler` (`kod` = TLP-NNNN hesaplı sütun, `sorumlu_sicil_no`, `havuz_id` = Konum yaprağı; üst zinciri Ana Proje › Alt Proje › Faaliyet), `talep_gunleri` (PK talep+tarih+dilim; kişi sayısı 1–500), `talep_oneri`, `gecmis_gorev` (tarihsiz eski geçmiş; şimdilik boş). Durumlar CHECK'te hepsi tanımlı; bu dilim yalnız TASLAK/ONAY_BEKLIYOR/GERI_CEKILDI üretir.
- Yordamlar `WITH EXECUTE AS OWNER`: `sp_talep_kaydet` (SERIALIZABLE; gün/öneri JSON'u OPENJSON; havuz yolunu çözer/oluşturur; logu yazar), `sp_talep_geri_cek`, `sp_talep_listele`, `sp_talep_getir` (gün ve öneriler JSON sütunu: tek sonuç kümesi), `sp_personel_ara`. Yardımcı işlevler: `fn_ben_sicil`, `fn_sorumlu_mu` (sp_ben ile aynı çözüm).
- C#: `TalepService`, `TalepCommands`. Arayüz: `ui-src/app/004_talep.js` (liste + form; form sağda yazdıkça güncellenen Özet kartı (📍🕣📅📑📡🙋‍♀️🧍‍♂️) taşır; form alanları kontrolsüz girdi, durum değişiminde önce `oku()` ile DOM'dan alınır).

## Atama (Dilim 5)
- SQL `007_atama.sql`: `atamalar` (gün + dilim bazlı satır; durum AKTIF/CIKARILDI; filtreli tekil dizin AKTIF için; çıkarma izi: kim/ne zaman/neden/hangi talep), `bildirimler`, `talepler.ret_nedeni`. İşlevler: `fn_havuz_ana`, `fn_talep_durum` (0 atama → ONAY_BEKLIYOR; istenen sayıya ulaşınca TAMAMEN_ATANDI; arası KISMEN_ATANDI), `fn_atama_cakisma` (TAM her dilimle, ÖÖ–ÖS birbiriyle örtüşmez).
- `sp_atama_onayla`: SERIALIZABLE + UPDLOCK; doğrular (talepte olan gün/dilim, kapasite, pasif kişi, tekrar, aynı talepte aynı gün), çakışmada `REDDET` → 50030, `CIKAR` → çakışan atamalar CIKARILDI + sorumluya bildirim + log (ATAMA_CIKAR); başarıda TALEP_ATAMA logu, sorumluya ATANDI bildirimi, tatil uyarısı döner. `sp_talep_reddet` (neden zorunlu), `sp_atama_adaylar`, `sp_atama_cakisma_kontrol`, `sp_bildirim_listele/okundu`. `sp_talep_listele/getir` atama sayıları, atananlar (iç içe JSON) ve ret nedeniyle genişletildi.
- Arayüz: `ui-src/app/004_atama.js` (panel; çakışma karar kutusu sunucunun `cakisma` hatasına da tepki verir), talep listesinde Yönetici için Ata/Reddet, Sorumlu için Atananlar ve bildirim bandı. İzin/rapor çakışması Dilim 7'de aynı karar akışına eklenir (reddedilir, çıkarma seçeneği yok).

## Haftalık matris (Dilim 6)
- SQL `008_matris.sql`: `atamalar.surum` (ROWVERSION), `fn_hafta_basi` (pazartesi; `DATEFIRST`'e bağlı değil), `sp_matris_hafta` (personel satırı + hücreler JSON; filtreler bölüm/Ana Proje/ad/yalnız görevli), `sp_matris_surum`, `sp_matris_bolumler`. Yalnız okuma; kayıtlı her rol (`fn_kayitli_mi`).
- Arayüz `004_matris.js`: hafta gezinmesi (◀ ▶, Bu hafta, GG.AA.YYYY), filtreler, ÖÖ/ÖS bölünmüş hücre (TAM tek blok), Ana Proje renkleri (ad hücrede yazılı), tatil sütunu, günlük görevli sayısı, hücre ayrıntısı. 30 sn'de bir yalnız `matrisSurum` sorulur; değişmişse matris yeniden çekilir; sayfa DOM'dan kalkınca sayaç durur.
- Excel: `MatrisExcel` (paketsiz ZipArchive + XML, SQL'siz birim testli); kayıt penceresi `MatrisCommands` içinde STA iş parçacığında açılır.

## Eski veri denetimi (Dilim 3b)
`EskiVeriOkuyucu` (Microsoft.Data.Sqlite, `Mode=ReadOnly`, eksik tablo/sütuna dayanıklı) → `EskiVeri` bellek modeli → `EskiVeriDenetimi.Raporla` (saf mantık: personel eşleşmesi sicil→ad, atama çözümleme, kişi+gün çakışması, sorumlu eşleşmesi, proje ağacı derinlik/yetim/döngü/kardeş tekrarı) → `EskiVeriRaporu` (sayılar + düz metin). Komut `eskiVeriDenetle` dosyayı STA iş parçacığında seçtirir; kadro ve havuz bilgisi `sp_kadro_listele` / `sp_havuz_listele` ile okunur (SQL'e yazılmaz).

## İzin ve rapor (Dilim 7)
- Tablolar `izin_talepleri`, `izin_gunleri` (gün/dilim bazlı), `raporlar` (evrak `varbinary(max)`). Yazma `EXECUTE AS OWNER` yordamlarla; `sp_izin_isle` içsel ortak onay mantığıdır.
- `tr_atamalar_izin_rapor`: onaylı izinli ya da raporlu güne atama eklenirse 50031 (`izin_rapor`) ile reddedilir; sunucu son savunmadır.
- Rapor kazanır: kayıt anında aralıktaki izin günleri IPTAL olur. Çakışan atamalar otomatik silinmez; Yöneticiye "ikame gerekli" bildirimi gider.
- Evrak yolu: arayüz dosya yolunu (`raporEvrakSec`) taşır, baytları C# okur (`IzinRaporService.EvrakTuru`: uzantı + dosya imzası + boyut).
- `matrisSurum` izin/rapor değişimini de içerir; matris izinleri gri, raporu kırmızı blok gösterir.

## Revize, iptal, ikame (Dilim 8)
- `revize_talepleri` (tek bekleyen revize/talep), `sorumlu_devir` (geçmiş). Yazma `EXECUTE AS OWNER` yordamlarla; `sp_revize_uygula` içsel ortak uygulama mantığıdır.
- İkame, eski kişinin atamalarını kapatıp `sp_atama_onayla`yı çağırır; kapasite, çakışma kararı ve izin/rapor tetikleyicisi tek yerde kalır. `REDDET` çakışması iç yordam çağrılmadan önce 50030 ile denetlenir.
- İptal yalnız hiç günü geçmemiş talepte; başlamış görev "erken bitiş" ile kısaltılır. Atamalar silinmez, `CIKARILDI` olur (neden ve çıkaran kaydıyla).

## Analiz ve arşiv (Dilim 9)
- `011_analiz.sql` yalnız okuma yordamlarıdır (tablo eklemez). Kapsam sunucuda uygulanır: Yönetici tümü, Sorumlu `talepler.sorumlu_sicil_no = ben`, Saha 50023.
- Adam-gün hesabı SQL'dedir (`TAM → 1,0`, diğer `0,5`); arayüz yalnız gruplar ve toplar. Excel tabloları `AnalizService.*Tablo` ile (saf, birim testli); `MatrisExcel.Xlsx` sayısal hücre ve sütun dondurma parametresi aldı.

## Canlıya geçiş ve aktarım (Dilim 10)
- `012_canli_aktarim.sql`: `fn_canli_kontrol` (8 madde; 1–4 zorunlu: ortam TEST, yönetici var, kadro dolu, havuzda konum var), `sp_ortam_canli` (onay `CANLI`, kontrol eksikse 50024, ORTAM=CANLI + isteğe bağlı asgari sürüm, log), `sp_eski_aktar` / `sp_eski_aktar_durum` / `sp_eski_aktar_geri_al`. Hepsi `EXECUTE AS OWNER`, yetki `fn_yonetici_mi()`.
- Aktarım planı C#'ta (`EskiAktarim.Planla`, saf mantık, birim testli) JSON üretir; SQL tek işlemde doğrular ve yazar. Her kayıt `kaynak='ESKI_ARAC'` (tarihsiz geçmiş `ESKI_ARAC_TARIHSIZ`). Geri alma yalnız bunları ve kullanılmayan aktarım havuz satırlarını siler (alt seviyeden üste).
- Aktarım ve geri alma yalnız `ORTAM='TEST'`; canlıda reddedilir. Canlıdan TEST'e dönüş uygulamada yoktur: `tools/sql/gorev_geri_donus.sql` (db_owner, elle).


## Senaryo tamamlama (Dilim 11)
- `013_senaryo_tamamlama.sql`: `nitelik` sütunları 1000 karakter (arayüzde "Saha / Operasyon Notu"); `sp_talep_kaydet/revize_*` statik kopyalarla güncellenir (dinamik SQL yok, dbo koruma temiz); yeni `sp_talep_iletisim`, `fn_ikame_bekleyenler`, `sp_ikame_bekleyenler`, `sp_sayaclar`; `sp_analiz_personel`, `sp_atama_adaylar`, `sp_rapor_evrak`, `sp_matris_hafta` genişletildi.
- Arayüz: menü rozetleri `sayaclar` ile; 30 sn zamanlayıcı (`S.zaman`) yalnız odak giriş alanında değilken sayfanın `S.yenile` kancasını çağırır.

## Dilim 12
`014_senaryo_eksikleri.sql`: `fn_rol_kisileri`, `sp_rol_personel`, `sp_log_listele`, `sp_log_islem_turleri`, `sp_rapor_duzelt`, `sp_revize_fazlalik`, `sp_revize_onayla(@cikar_json)`, `sp_revize_musaitlik`, `sp_analiz_kirilim`, `sp_matris_hafta(@sadece_musait)`. Arayüz: `004_ayarlar.js` (sekmeli Ayarlar; görünüm tercihi `localStorage` `ayar.gorunum`, `document.documentElement.style.zoom` ile uygulanır; tema `data-tema`).

## Bağlantı yapılandırması (Dilim 13)
`Data/BaglantiDeposu.cs`: `ConnectionStore` (DPAPI, kullanıcıya özel), `SharedConnection` (`Gorevlendirme.baglanti.json` → `Ozluk.baglanti.json`; doğrulama, atomik yazma), `PencereKonumu` (aynı dosyadaki `pencere` anahtarı; Dilim 42'den beri tek JSON: `{server, database, encrypt, trust, pencere:{X,Y,W,H}}`, eski `Gorevlendirme.pencere.json` geriye dönük okunur). Konum dosyada tutulur çünkü kurum varsayılanı tüm kullanıcılara exe klasöründen dağıtılır; kullanıcı kendi konumunu tarayıcı depolamasında tutar. **Çalışma yeri (Dilim 46):** `Shell/YerelCalistirici.cs` — exe ağ yolundaysa (UNC ya da eşlenmiş sürücü) `%LocalAppData%\\Gorevlendirme\\app` altına atomik kopyalar ve `--yerel --kaynak <ortak klasör>` ile yeniden başlatır; `CalismaYeri.Klasor` bağlantı dosyalarının ve sabit WebView2 klasörünün okunduğu ortak klasördür. Kopyalama başarısızsa ağdan devam. `Data/BaglantiTani.cs` bağlantı hatası tanı metnini üretir (`baglantiTani`). Bağlantı zaman aşımı `zamanAsimi` anahtarından (`ConnInfo.ZamanAsimi`). Arayüz: `ui-src/app/003b_baglanti.js` (bilgi ekranı, yönetici formu, yüzen pencere); açılış `006_basla.js` (`otoBaglan`).

## Yeni arayüz (Dilim 14)
`005_kabuk.js` (üst çubuk, rol düğmeleri `ROL_DUGME`, sekme şeridi `SAYFALAR`), `004_gorunum.js` (Yazı Ayarları + tema + buzlu cam; CSS değişkenleri `documentElement` üzerinde, tercih `localStorage`), `004_yetki.js` (Kullanıcı Yetki), `004_havuz_takvim.js` (Dilim 15 iskeleti). Varsayılan yazı tipi `build.py` ile `index.html`'e base64 gömülür (çalışma zamanı CDN yok). `015_sayac_sahada.sql`: `sp_sayaclar` iki sütun.

## Havuz ve takvim (Dilim 15)
`016_havuz_arsiv.sql`: `proje_havuzu` üç arşiv sütunu, `sp_havuz_arsivle(@id,@arsiv,@neden)`. Arayüz: `004_havuz.js` (kademeli panel + ağaç), `004_takvim.js` (`takvimSayfa()` artık `{ust, alt}` döndürür: yönetim kartı ve yıllık çizelge), `004_havuz_takvim.js` (yerleşim). Takvim kategorileri arayüzde `YILLIK/RESMI/YARIM`; sunucuya `tur`+`zaman`+`yillik` olarak gider.

## Proje Havuzu ağaç-tablo (Dilim 18)
`004_havuz.js`: `havuzListe` + `havuzEfor` ile ağaç-tablo; filtre `AKTIF|PASIF|TUMU`, açık düğümler `durum.acik`, satır içi düzenleme `durum.duzenle`. Efor yüklenemezse sütun "—" gösterir (sayfa çalışır). `sp_havuz_efor` yalnız okur.

## Görünüm yardımcıları (Dilim 17)
`002b_pencere_tarih.js`: `pencereAc(baslik, govde)` (Esc/dış tıklama ile kapanan pencere; takvim yönetimi bunu kullanır) ve tarih seçici (placeholder'ında GG.AA.YYYY geçen metin kutularına 📅 + gizli `type=date`, `showPicker`). `004_logo.js`: logo `localStorage` `ayar.logo` (data URL ≤300 KB), `#filigran` sabit katman. Talep kartı `.govde3`; Revize & İkame `durum.filtre='REVIZE'` ile talep sayfasında (kendi `S.yenile`'sini kurar, başka düğmeye geçince `talepYenile` geri gelir). `takvimSayfa()` `{ust: yönetim içeriği, alt: sayfa}` döndürür; sayfa `takvimSekmesi()`.

## Otomatik yenileme (denetim, Dilim 16)
**Dilim 92 notu: aşağıdaki 30 sn tam yenileme yerine ~10 sn `nabiz` (sp_nabiz, 4 sayı) yoklaması vardır; yalnız değer değişince sayaçlar + açık sayfa yenilenir, 5 dk'da bir güvenlik yenilemesi; yazma komutundan sonra rozetler `Kopru.kanca.yazildi` ile anında yenilenir.** Kabuk (`005_kabuk.js`) eskiden her 30 sn: üst sayaçları (`sayaclar`: KPI + sekme rozetleri) yeniler; sayfa `S.yenile` tanımlıysa onu çağırır (sekme gizliyse ya da kullanıcı o sayfada bir giriş alanındaysa atlanır). Sayfa bazında: **Talepler** (yalnız liste görünümünde; tavsiye 5 dk önbellek), **İzin Onayları/Görevlerim** (liste), **Revize & İkame** (panel kapalıyken), **Haftalık Özet** (30 sn'de yalnız hafta sürümü sorulur, değişmişse tablo çekilir), **Analiz**, **İzin/Rapor Bilgisi** yenilenir. **Yenilenmeyenler:** Proje Havuzu & Takvim, Kullanıcı Yetki, Ayarlar (yönetici düzenleme sayfaları; elle ⟳ Yenile). Form/atama paneli açıkken yenileme yapılmaz (girişler silinmesin).

## Haftalık Özet matrisi (Dilim 19)
`ui-src/app/004_matris.js`: sunucudan yalnız `matrisHafta`/`matrisSurum`/`takvimListe`/`havuzListe`; gün çözümleme (`gunCoz`) her personel×gün×dilim (OO/OS) için GOREV/IZIN/TATIL/MUSAIT üretir; KPI, gruplama, odak ve çakışma istemcide hesaplanır. Görünüm tercihleri `localStorage` (`gorev_hafta_*`).

## Kullanıcı Yetki Yönetimi (Dilim 20)
`ui-src/app/004_yetki.js`: `kadroListe` + `istisnaListe` + `eslestirmeListe` ile çalışır; "etkin yetki" (kart sayıları, Etkin Yetki Test Et) sunucudaki kuralın istemci yansımasıdır (istisna → bölüm rolü). Bölüm rol değişiklikleri istemcide taslak tutulur, Kaydet'te `eslestirmeKaydet` ile sırayla işlenir.

## Denetim Merkezi (Dilim 43)
Çift katmanlı denetim. **Katman 1 `gorev.islem_log`**: veri değişiklikleri, yordamların içinde yazılır, süresiz, değiştirilemez. **Katman 2 `gorev.olay_log`**: okuma, dışa aktarım, oturum, 50023/50024 engelleri, arayüz hareketleri; saklama `OLAY_SAKLAMA_AY` (12), değiştirilemez (DELETE yalnız `sp_olay_temizle` oturum bayrağıyla). Alan (8 modül) ve tip (YAZMA/OKUMA/DISA_AKTARIM/OTURUM/YETKI_HATASI/DOGRULAMA/ARAYUZ) iki katmanda ortaktır; islem_log alanı `fn_denetim_alan(islem)` ile türetilir (yeni islem kodu eklenince fonksiyona da eklenir).
Yazım yolları: (a) sunucuda yordam içinde (hassas evrak `sp_rapor_evrak`, log görüntüleme) — arayüzü atlayan çağrılar da izlenir; (b) `Bridge` olay kancası (`DenetimService.KancaAsync/HataAsync`): hassas okuma, dışa aktarım, reddedilen komut; (c) `oturumBildir`/pencere kapanışı/zaman aşımı; (d) arayüz yığını `olayToplu` (alan/tür beyaz liste, ≤300 olay, etiket ≤60). Kullanıcıyı her zaman sunucu yazar (`ORIGINAL_LOGIN()`); istemci ad göndermez. Sınırlar: (b)-(d) istemci üzerinden geçer, bu yüzden SQL'e doğrudan bağlanıp yordam çağıran biri bu olayları atlatabilir; veri değişiklikleri ve hassas evrak okuması buna rağmen sunucuda kayıtlıdır.
Ekran: `ui-src/app/004_denetim.js` (+`css/dn.css`, `.dn` kapsamı), tıklama yakalama `004_denetim_olay.js`. Kapsam denetimi: `sp_denetim_kapsam` + CI `kontrol_tarama`/SqlTests (veri yazan her yordam islem_log yazmalı).

## Posta durumu denetimi (Dilim 52)
Bağlantı penceresi açılışta ve 30 sn'de bir `epostaDurum` çağırır: `OutlookTani.Denetle` uygulamanın yetkisini ve OUTLOOK.EXE'nin belirtecini okur (posta göndermez). Karar `OutlookTani.Karar`: yalnız ikisi de normalse aktif; Outlook kapalıysa gönderimde `Activator.CreateInstance` ile açıldığı için engel sayılmaz.

## Gönderim takibi (Dilim 51)
Arayüz 5 sn'de bir `epostaBenim` ile kişinin KENDİ gönderdiği (`gonderen = ORIGINAL_LOGIN()`) kuyruk satırlarını okur. "Gönderiliyor"da ≥10 sn kalan posta, Outlook'ta onay (sınıflandırma) penceresi bekliyor sayılır: uyarı bandı + `OutlookPencere.OneGetir` (Outlook sürecinin sahipsiz üst düzey pencereleri, `GetLastActivePopup` ile modal pencere). Hatalı postayı kişi kendisi `sp_eposta_tekrar` ile sıraya alır.

## Yetki düşürme (Dilim 50)
`Program.Main` ilk iş `YetkiDusurucu.Dene`yi çağırır: süreç yöneticiyse normal yetkili örnek başlatılır (sıra: `explorer.exe` argümansız, kabuk belirteci, Görev Zamanlayıcı `/RL LIMITED`; yönetici dönerse sıradaki yöntem; yöntem no ve exe yolu işaret dosyasında), bu süreç kapanır; deneme `%LocalAppData%\Gorevlendirme\yetki_dusur.log` dosyasına yazılır. İşaret dosyası 30 sn içinde ikinci denemeyi engeller.

## E-posta taslakları ve CC (Dilim 49)
Dilim 72: `eposta_alici_kural` (olay bazında ek alıcı) + `eposta_taslak.standart_alici`; `sp_eposta_uret` ek alıcıları kuyruğa ekler.

Bildirim türleri 16 olaya eşlenir (16 = vekâleten talep: `tr_talep_eposta` `acan_hesap`≠sorumlu ise sorumluya ve açana) (`eposta_tur_ayar.olay_no`). Kuyruk satırını `sp_eposta_uret` üretir: olayın taslağı (`eposta_taslak`) yer tutucularla doldurulur (talep, proje zinciri, konum, tarih/saat, sorumlu), CC alıcıları `eposta_cc_kural`dan çözülür (asıl alıcı, işlemi yapan, adresi olmayan ve pasifler atılır). Kaynaklar: `tr_bildirim_eposta` (bildirimler), `tr_talep_eposta` (talep onaya gitti), `tr_atama_eposta` (kişiye atama). Zorunlu olay genel anahtardan ve olay kapatmadan bağımsız gider. `dbo` ile ilgisi yoktur.

## Otomatik e-posta (Dilim 48)
Akış: bildirim (`gorev.bildirimler`) → tetik `tr_bildirim_eposta` → `gorev.eposta_kuyrugu` (`gonderen = ORIGINAL_LOGIN()` = işlemi yapan) → o kişinin uygulaması (`MainForm` 15 sn zamanlayıcısı) `sp_eposta_al` ile kendi satırlarını alır, `OutlookGonderici` (COM, geç bağlama, STA) ile gönderir, `sp_eposta_sonuc` ile sonucu yazar. Alıcı adresi `gorev.personel.eposta` (Özlük `e_mail_int`, yoksa `e_mail`; kadro eşitlemeyle gelir). Kişinin kendi işlemi için kendine posta üretilmez. Tür bazında ayar `eposta_tur_ayar`, genel anahtar `sistem_ayarlari.EPOSTA_BILDIRIM`. Outlook ile uygulama aynı yetki düzeyinde olmalıdır (yönetici + normal karışımı 0x80080005 verir; kalıcı hata sayılır). Takılan satır 10 dk sonra yeniden sıraya girer; 5 denemeden sonra HATA; Yönetici `sp_eposta_ustlen` ile kendi bilgisayarına alabilir.

## Dilim 62 notu
- `arayuz_denetim.py` sabit px/rem `font-size` yazımını hata sayar (Dilim 60 ölçeği korunur). İstisna gerekirse `var(--fs-…)` kullan; denetimi gevşetme.

## Dilim 60 notu
- Yazı ölçeği: her px/rem yazı boyutu `calc(N * var(--yk,1))`. `--yk` alan köklerinde (body, h1–h4, table, input/select/textarea, `.tk/.atama-kok`, `.ayar-kok`) `--yk-<alan>` değerine ayarlanır (`css/zz_yazi.css`); `gorunumUygula` `--fs-<alan>`, `--ff-<alan>`, `--yk-<alan>` yazar. `--k` renk değişkenidir, ölçek için kullanılmaz. Yeni CSS'te yazı boyutunu daima `calc(Npx * var(--yk,1))` yaz. Mono (`--ff-mono`) bilerek ayrı.

## Dilim 59 notu
- `sp_eposta_uret` yer tutucu zinciri: yapısal alanlar önce, kullanıcı kaynaklı metinler (`{ret_nedeni}`, `{izin_aciklama}`, `{rapor_aciklama}`, `{mesaj}`, `{alici_adi}`) en dışta uygulanır; içlerindeki `{...}` dönüşmez. İzin/rapor alanları bildirim iletisinin ilk sözcüğündeki koddan (IZN-/RPR-) çözülür. Uygulama bağlantısı `sistem_ayarlari.UYGULAMA_KISAYOL` (tek merkez).

## Dilim 58 notu
- `gorev.talepler` kodu (`kod` = yıl + yıl_sira) INSERT sonrası `trg_talepler_kod` ile atanır; AFTER INSERT tetikleyici sırası belirsiz olduğundan `tr_talep_eposta` INSERT satırında posta üretmez, kod atanınca (yil_sira 0→n UPDATE'i, iç içe tetikleyici) ya da durum ONAY_BEKLIYOR'a geçince üretir. Sunucuda iç içe tetikleyici (NESTED_TRIGGERS) kapatılmamalı.

## Dilim 57 notu
- Menü düzeni yalnız arayüz tercihidir (`ayar.gorunum.menu` 'ust'|'sol'; varsayılan 'sol', `menuDar`; yerel). `kabukCiz` aynı `nav.sekmeler` düğmelerini sol modda `aside.yanmenu` içine koyar (sayaç/rozet kodu değişmez); bağlantı kutusu `menuYer` olayıyla `#yanAlt` içine taşınır, `kabukCiz` başında gövdeye geri alınır (goster() eski menüyü sildiği için).

## Dilim 56 notu
- Arayüz ayarları (bağlantı kutusu konumu `pencere`, kurum logosu `logo`) `gorev.arayuz_ayar` tablosunda (JSON, anahtar başına tek satır); okuma `sp_arayuz_ayar_oku` (kayıtlı herkes), yazma `sp_arayuz_ayar_yaz` (Yönetici). Dosya (`baglanti.json`) yalnız bağlantı bilgisini taşır.
- `fn_ikame_bekleyenler` CIKARILDI atamaları da (başka göreve atama, Yönetici çıkarması, izin nedeniyle çıkarma) listeler; bunlar için ikame ONAY_BEKLIYOR taleplerde de çalışır.

## Dilim 54 notu
- Revizede sorumlu devri `revize_talepleri.yeni_sorumlu_sicil` ile; `sp_revize_uygula` devri uygular. İkame listesi `BASKA_GOREV` nedeniyle çakışmada çıkarılan atamaları da içerir. Kurum logosu ve bağlantı kutusu konumu ortak `Gorevlendirme.baglanti.json` dosyasındadır (`logo`, `pencere`).
- Rapor: `raporlar.durum` AKTIF/ONAY_BEKLIYOR/RED/IPTAL (Dilim 55). Etki (izin iptali, atama durması, `tr_atamalar_izin_rapor`) yalnız AKTIF raporda; onay bekleyen etkisizdir.
