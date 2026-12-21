# Dilim planı – ayrıntı

Her dilimin ortak kuralı: dal `dilim-N-ad` → Actions derler ve testler çalışır → exe indirilip denenir → birleştirme. Sınama listesi dilim teslim mesajında sohbette verilir. Karmaşık ekranlarda önce tasarım önizlemesi.

## Dilim 0 – İskelet (SQL gerekmez)
Depo yapısı, belgeler, `CLAUDE.md`, gitleaks, dbo koruma denetimi + testi.
Bitiş: `python3 tools/test_dbo_koruma.py` geçer; CI `dbo-koruma` ve `guvenlik` yeşil.

## Dilim 1 – Şema çekirdeği ve kabuk (SQL gerekir)
`gorev_sahip`, `gorev_kullanici`, `gorev` şeması; `sema_surumleri`, `sistem_ayarlari` (`ORTAM`, `MIN_UYGULAMA_SURUMU`), `islem_log` (değiştirilemez); `tools/sql/gorev_sifirla.sql`, `gorev_kaldir.sql`; `sp_surum_bilgi`; `Migrator` (kendi kilidi), `Surum`, `SunucuDenetimi`; exe kabuğu (WebView2, bağlantı, sürüm kapısı, şema kurulumu); `sql-test.yml` (CI'da SQL Server); `tools/sql/dbo_iz.sql`. `sp_ortam_canli` yönetici kavramıyla Dilim 2'ye kaldı.
Bitiş: temiz kurulum/yükseltme tekrarlanabilir; `gorev_kaldir` yalnız gorev nesnelerini kaldırır, `dbo`'ya dokunmadığı CI testiyle kanıtlı; ORTAM=CANLI iken sıfırlama reddedilir.

## Dilim 2 – Kimlik, kadro, ilk arayüz
`personel`, `rol_bolum_eslestirme`, `kullanici_yetki_istisna`, `sp_ben`, son yönetici koruması; `*_kadro_esitleme.sql` (`sp_ozluk_esitle`); rol bazlı açılış ekranı + görünüm geçişi; tasarım önizlemesi; `tools/kilavuz` kurulumu.
Bitiş: yetkisiz kişi hiçbir veri görmez; yönetici kadroyu eşitler; güvenlik kapısı (eksik okuma) testli.

## Dilim 3 – Proje havuzu ve akademik takvim
`proje_havuzu` (4 seviye, birleştirme, pasife alma), `takvim_tatil` (TAM/ÖÖ/ÖS, Excel/CSV yükleme).

## Dilim 3b – Eski veri aktarımı (ERKEN)
`docs/TASIMA.md`: kuru çalıştırma raporu, aktarım, `ESKI_ARAC` işareti. Bitiş: kullanıcı raporu onaylar; aktarım sonrası geçmiş görevler ve proje havuzu dolu.

## Dilim 4 – Talep (Proje Sorumlusu)
`talepler`, `talep_gunleri`, `talep_oneri`, `gecmis_gorev` (tarihsiz eski geçmiş; doldurma eski veri aktarımında); form (havuzdan veya yeni hiyerarşi yazımı; Alt Proje boşsa "Genel"), talep düzeyinde saat aralığı, önerilen personel (bağlayıcı değil), kopyalama, revize (onaydan önce), geri çekme, durum rozetleri. Test listesi: `docs/test-dilim-4.md`.

## Dilim 5 – Atama (Yönetici)
`atamalar`, `sp_atama_onayla` (`SERIALIZABLE`+`UPDLOCK`); kısmi ve gün bazlı bölünmüş atama; çakışmada yönetici kararı (vazgeç / çakışandan çıkar ve ata); Ana Proje geçmişinden tavsiye listesi; ret nedeni zorunlu.

Test listesi: `docs/test-dilim-5.md`. Uygulanan: `atamalar` (gün+dilim satırı, AKTIF/CIKARILDI), `bildirimler`, `sp_atama_adaylar`, `sp_atama_cakisma_kontrol`, `sp_atama_onayla`, `sp_talep_reddet`; hata kodu 50030 (çakışma).

## Dilim 6 – Haftalık matris
7 günlük ortak tablo (ÖÖ/ÖS bölünmüş hücre), filtreler, hafta geçişi, 30 sn yenileme (`rowversion`), Excel çıktısı.

Test listesi: `docs/test-dilim-6.md`. Uygulanan: `008_matris.sql`, `matrisHafta/Surum/Bolumler/Excel`, `004_matris.js`; tüm roller görür. İzin/rapor hücreleri Dilim 7'de eklenecek.

## Dilim 7 – İzin ve rapor
`izin_talepleri/_gunleri`, `raporlar` (varbinary, ≤10 MB, PDF/JPG/PNG), rapor–izin çakışma önceliği, vekaleten giriş, ikame uyarıları.

Test listesi: `docs/test-dilim-7.md`. Uygulanan: `009_izin_rapor.sql`, 12 komut (`izinKaydet` … `gorevlerim`), `004_izin_rapor.js` (Saha "Görevlerim"; Sorumlu/Yönetici "İzin ve rapor"), matriste izin/rapor hücreleri. Kararlar (Murat, 21.11.2026): rapor kaydedilir, çakışan atama DURUR ve Yönetici uyarılır; izin onayında çakışmayı Yönetici seçer (vazgeç / çakışandan çıkar).

## Dilim 8 – Revize, iptal, ikame
`revize_talepleri`, `sorumlu_devir`; erken bitiş, görev iptali, personel değiştirme, kişi sayısı değişimi.

Test listesi: `docs/test-dilim-8.md`. Uygulanan: `010_revize_ikame.sql`, 11 komut (`talepIptal` … `revizeListe`), `004_revize.js` (talep listesinde atanmış taleplerde **Yönet…**). Kararlar (Murat'a sorulmadan varsayılan; Pazartesi sınamasında teyit): iptal yalnız atama başlamış ve **hiçbir günü geçmemiş** talepte; başlamışsa erken bitiş. İkame çakışmada Dilim 5/7'deki karar kutusunu kullanır (izin/rapor her zaman red). Revize: Sorumlu ister, Yönetici onaylar (Yönetici doğrudan uygular); atanmış kişiden az kişi sayısı ya da atanmış günün kaldırılması onaylanamaz (önce çıkarılır).

## Dilim 9 – Analiz ve arşiv
Ana Proje bazlı adam-gün (TAM=1,0, ÖÖ/ÖS=0,5), personel detay analizi, arşiv, Excel.

Test listesi: `docs/test-dilim-9.md`. Uygulanan: `011_analiz.sql` (salt okuma yordamları), 6 komut (`analizProje` … `analizExcel`), `004_analiz.js` (menüde **Analiz**: Proje adam-gün / Personel / Arşiv sekmeleri). Varsayılanlar (Pazartesi sınamasında teyit): yalnız AKTIF atamalar sayılır; Yönetici tümünü, Sorumlu yalnız kendi taleplerini görür, Saha göremez; izin/rapor sütunları yalnız Yönetici'de; rapor günü takvim günü olarak sayılır; "arşiv" = tarihsiz eski görevler + geçmiş dönemleri tarih aralığıyla sorgulama.

## Dilim 10 – Canlıya geçiş
Son aktarım, `sp_ortam_canli`, Özlük ile birlikte yayın, geri dönüş planı, tam fonksiyon testi.

Test listesi: `docs/test-dilim-10.md`; geçiş adımları: `docs/CANLIYA-GECIS.md`. Uygulanan: `012_canli_aktarim.sql` (`fn_canli_kontrol`, `sp_canli_kontrol`, `sp_ortam_canli`, `sp_eski_aktar`, `sp_eski_aktar_durum`, `sp_eski_aktar_geri_al`), 5 komut (`canliKontrol`, `canliyaGec`, `eskiAktarDurum`, `eskiAktar`, `eskiAktarGeriAl`), Sistem sayfasında **Canlıya geçiş** kartı, Eski veri sayfasında **Aktarım** kartı, `tools/sql/gorev_geri_donus.sql`. Varsayılanlar (Pazartesi sınamasında teyit): eşleşmeyen sorumlu → aktarımı yapan Yönetici sorumlu olur (eski ad talep metnine eklenir); kadroda eşleşmeyen kişinin görevleri tarihsiz geçmişe adıyla gider; eski görevlere varsayılan saat 07:30–16:35; aynı kişi+gün çakışmasında öncelik rapor > görev > izin; canlıya geçişten sonra uygulama içinden geri dönüş yok.

## Dilim 11 – Senaryo tamamlama
İş senaryosu belgesiyle karşılaştırma sonrası eksiklerin kapatılması (Murat 22.11.2026: "hiçbir eksik olmamalı"; eksikler tekrar tekrar belirlenecek).

Test listesi: `docs/test-dilim-11.md`. Uygulanan: `013_senaryo_tamamlama.sql`. Kararlar: **nitelik → "Saha / Operasyon Notu"** (fiziksel sütun `nitelik` ve köprü bağımsız değişkeni aynı kalır; yalnız arayüz adı ve uzunluk 1000); belgeler veritabanında kalır; bağlantı ekranı aynen durur. Yeni: `talepIletisim` (saha notu + sorumlu/atanan telefonu; görünürlük Yönetici / kendi Sorumlusu / atanmış Saha, atananlar listesi Saha'ya kapalı), `sayaclar` (menü rozetleri), `ikameBekleyenler` (rapor / ayrılma / birim değişikliği nedeniyle ikame bekleyen ileri atamalar; "birim" nedeni bölüm eşleştirmesi eksikse gürültülü olabilir), aday kartında görev/adam-gün/yerleşke/müsait gün, analizde müsait gün + tatil + tatilde çalışma, matriste `konum` süzgeci, rapor evrakı standart adı, 30 sn otomatik yenileme.

## Dilim 12 – Senaryo eksikleri ve Ayarlar
Murat 23.11.2026: eksikler bitmeden görsel/yapılandırmaya geçilmez; Özlük'teki ayar yapısı buraya taşınır (yazı ayarları, kullanıcılar, rol eşleştirme ayarlara); rol eşleşmesine göre talep ekranı personel listeleri.

Test listesi: `docs/test-dilim-12.md`. Uygulanan: `014_senaryo_eksikleri.sql`. Yeni: **Ayarlar** menüsü (herkes: Görünüm; Yönetici: Kullanıcılar ve yetkiler, Rol eşleştirme, Kadro, İşlem günlüğü, Eski veri, Sistem); `rolPersonel` (SORUMLU/SAHA listeleri: kişi başı istisna varsa o, yoksa bölüm eşleştirmesi); `logListe`/`logIslemTurleri`; `raporDuzelt`; `revizeFazlalik`/`revizeMusaitlik` + `revizeOnayla.cikar`; `analizKirilim`; `matrisHafta.sadeceMusait`. Karar: yazı/tema tercihi bilgisayara özeldir (sunucuya yazılmaz). Atama aday listesi (Yönetici) henüz rolle süzülmez; yalnız talep ekranı listeleri rol bazlıdır.

## Dilim 13 – Gizli bağlantı yapılandırması ve yüzen pencere
Murat 23.11.2026: Özlük'teki gizli bağlantı yapılandırması ve yüzen bağlantı penceresi aynı özelliklerle bu uygulamaya. Test listesi: `docs/test-dilim-13.md`. SQL değişikliği yok.

## Dilim 14 – Yeni arayüz tasarımı
Murat 24.11.2026: referans tasarım ("Merkezi Personel Görevlendirme Arayüz Tasarımı") renk, yapı ve buton işleviyle aktarılır. Test listesi: `docs/test-dilim-14.md`. SQL: yalnız `015_sayac_sahada.sql` (`sp_sayaclar` + `sahada_bugun`, `saha_toplam`).
- Üst çubuk: yalnızca kişinin sahip olduğu rollerin düğmesi görünür (yetkisiz roller gizli); KPI kartları; sekme şeridi (Yönetici: Talepler, İzin Onayları, Revize & İkame, Matris, Analiz, Proje Havuzu & Akademik Takvim, Kullanıcı Yetki, Ayarlar).
- Talep kartı: altta ortalanmış küçük "Atama Yap / Gün Bazlı Böl" ve "Zorunlu Açıklamayla Reddet"; sağda kaydırmalı "Ana Proje bazlı geçmiş deneyim tavsiye" kutusu.
- Kullanıcı Yetki sekmesi: kullanıcı rolleri, yönetici tanımları, işlem günlüğü; sağ üstte "+ Yeni yetkili ekle". Ayarlar'dan bu üçü kaldırıldı.
- Ayarlar › Görünüm ve yazı: Özlük'teki Yazı Ayarları (alan bazında yazı tipi/boyutu), hazır + özel temalar, buzlu cam. Varsayılan yazı tipi yapıya gömülü (`ui-src/fonts`, `build.py`). Tercihler bilgisayara özel.
- Eksik/bilinçli: Sorumlu iki sütunlu form ve vekâlet düğmesi (gezinme penceresi) tam birebir değil; Proje Havuzu & Akademik Takvim sayfası Dilim 15'e kadar iskelettir.

## Dilim 15 – Akademik takvim ve Proje/Görev Havuzu yönetimi
Murat 24.11.2026 istek dosyası madde 5–6. Test listesi: `docs/test-dilim-15.md`. SQL: `016_havuz_arsiv.sql` (`proje_havuzu.arsiv/arsiv_neden/arsiv_tarih`, `sp_havuz_arsivle`, `sp_havuz_listele` genişledi, `sp_havuz_durum` arşivdekini etkinleştirmez). Yeni komut: `havuzArsiv`.
- Havuz (sekmenin sol kartı): kademeli açılır listeler (Ana Proje → Alt Proje → Faaliyet → Yerleşke), seçili kayda işlemler + ağaç. Ad düzelt, Tamamlandı (pasife al; analiz bozulmaz, yeni talep listelerinde gizli), Birleştir (veri kaybı yok, kaynak hedefi gösterir), Arşivle (nedenli; altındakilerle), tümü `islem_log`'da (HAVUZ_EKLE/ADLANDIR/PASIF/AKTIF/BIRLESTIR/ARSIV/ARSIVDEN_CIKAR).
- Takvim (sağ kart + alt çizelge): tür combobox **Yıllık İzin** (= `IDARI` + yıllık izinden kesilir bayrağı) / **Resmi Tatil** (`RESMI`) / **Yarım Gün** (ÖÖ/ÖS). Takvim şeması değişmedi.
- Excel/CSV/yapıştır: dosya taranır, bulunan her tarih için tür seçilir (toplu çevirme, satır dışlama), Doğrula (önizleme) sonra toplu ekleme; hatalıysa hiçbiri eklenmez.
- Varsayım: "2024 tasarımı" olarak Dilim 3b'deki standart (2024_Takvim.xlsx: mavi resmi, turuncu idari/yıllık izin, daire yarım gün, ISO hafta) yıllık çizelge korunmuştur; farklı renk/açıklama istenirse ayrıca düzeltilir.

## Dilim 16 – Mantık ve matris (Murat 24.11.2026 istek listesi 1, 2, 7, 11–16)
Test listesi: `docs/test-dilim-16.md`. SQL: `017_dilim16.sql`. Yeni komutlar: `talepAtananAdlar`, `izinRaporBilgi`; `matrisHafta/matrisExcel` + `sadeceSaha`.
- Talep kodu `TLP-YYYY-NNNN` (yıl + yıl içi sıra; `yil`,`yil_sira` + `trg_talepler_kod`; eski kayıtlar oluşturma yılına göre yeniden numaralanır).
- Adaylar (`sp_atama_adaylar`) yalnız SAHA rolündeki kişiler. Tavsiye kutusunda **Ata**: günlük tek kişi isteniyorsa tüm günlere tek tıkla; çok kişi/çakışma varsa atama ekranı.
- Atama ufku: `sistem_ayarlari.ATAMA_UFKU_GUN` (varsayılan 14); `sp_atama_onayla` daha ilerisini reddeder (50024). Geriye dönük atama sınırlanmadı.
- Görev kartı başlığında "✔ Ad atandı" (`sp_talep_atanan_adlar`).
- Haftalık Özet (eski "Ortak 7 Günlük Özet Matris"): varsayılan "Saha personeli (tümü)"; boş hafta içi günler yeşil "Müsait"; personel adı altında telefon (bölüm kaldırıldı); görev bloğu altında sorumlu + telefon. Telefonlar yalnız Yönetici ve Sorumluya (Saha göremez).
- Sorumlu "İzin / Rapor Bilgisi": `sp_izin_rapor_bilgi`, yalnız okuma.
- Otomatik yenileme denetimi: aşağıda (MIMARI).

## Dilim 17 – Görünüm (Murat 24.11.2026 istek listesi 3, 4, 5, 6, 8, 9, 10)
Test listesi: `docs/test-dilim-17.md`. Yalnız arayüz; SQL/komut değişikliği yok.
- Yönetici talep kartı üç sütun: Özet | Görev ve Saha Bilgisi | Ana Proje Bazlı Geçmiş Görev Tavsiye Bloğu (`.govde3`).
- Kullanıcı Yetki: tek sütun (Yönetici tanımı, bölüm→rol eşleştirme); işlem günlüğü Ayarlar › İşlem Günlüğü.
- Proje Havuzu ve Akademik Takvim ayrı sekmeler; takvim 3×4 renkli ay başlıkları, altında ayrıntılar, "AKADEMİK TATİL VE RESMİ TATİL YÖNETİMİ" düğmesi yönetimi açılır pencerede açar.
- Revize & İkame Uyarıları: Talepler sayfasında 4. düğme (Kapalı 5.).
- Tarih seçici: `placeholder` içinde GG.AA.YYYY olan her metin kutusuna 📅 (`002b_pencere_tarih.js`, MutationObserver).
- Logo: Ayarlar › Görünüm › Logo ve filigran (`004_logo.js`); sol üst logo + silik filigran, tarayıcı deposunda.
- Hizalama: `.satir` kontrolleri 40 px, alt hizalı; Analiz tarih kutuları/düğmeleri düzeltildi.

## Dilim 18 – Proje Havuzu ağaç-tablo (Murat 25.11.2026: "Ağaç-Tablo Prototipi")
Test listesi: `docs/test-dilim-18.md`. Kademeli açılır listeler ve eski ağaç kalktı; tek ağaç-tablo: Hiyerarşi | Kapsam Özeti | Toplam Efor | Durum | Hızlı İşlemler.
- Üstte özet kartları (Ana Proje/Alt Proje/Faaliyet/Yerleşke aktif–pasif sayıları, toplam adam-gün); arama; Tümü / Sadece Aktifler / Pasif-Arşiv; derinlik düğmeleri.
- Satır içi ad düzeltme (Enter/Esc), "+ Alt kayıt", Pasife al/Aktifleştir, Birleştir, Arşivle (mevcut komutlar).
- Yeni: `havuzEfor` komutu + `018_havuz_efor.sql` (`sp_havuz_efor`, yalnız Yönetici; TAM=1,0 ÖÖ/ÖS=0,5, üst düğümlere yuvarlanır).
- Prototipten alınmayanlar: SQL çekmecesi ve ekran içi audit paneli (günlük Ayarlar'da).

## Dilim 19 – Haftalık Özet matrisi (Murat 26.11.2026: "7 Günlük Personel Durum Matrisi" prototipi)
Test listesi: `docs/test-dilim-19.md`. Yalnız arayüz (`004_matris.js`, CSS); sunucu komutu değişmedi.
- KPI şeridi (adam-gün, izin/rapor, çakışma), hafta listesi, istemci tarafı arama, hazır + kişisel görünümler, 5 katmanlı çekmece, odak, gruplama, 📌 sabitleme, tatil rozetleri, ÖÖ/ÖS bölünmüş kartlar, ayrıntı/müsait/çakışma pencereleri.
- Tercihler `localStorage` (bilgisayar başına; kalıcı olmayabilir). Çakışma = aynı gün/zaman diliminde atama + izin/rapor kaydı.
- Prototipten alınmayanlar: rol önizleme seçici ve tema düğmesi (gerçek rol ve Ayarlar › Görünüm kullanılır); hızlı atama/ikame modalı yerine ilgili sekmeye yönlendirme (kural ve yetki sunucuda).

## Dilim 20 – Kullanıcı Yetki Yönetimi (Murat 26.11.2026: "Kullanıcı Yetki Yönetimi" prototipi)
Test listesi: `docs/test-dilim-20.md`. `004_yetki.js` yeniden yazıldı; `004_kadro.js`'ten eski eşleştirme/istisna sayfaları kaldırıldı.
- 4 kart; Bölüm 1 istisna tablosu (rozetler, çoklu rol, son yönetici kilidi, güvenlik bandı), Yeni/Düzenle penceresi (personel arama, rol kartları, zorunlu gerekçe); Bölüm 2 bölüm→rol segmentleri, taslak + toplu kaydet, personel listesi, Özlükten Güncelle (= kadro eşitleme); Etkin Yetki Test Et.
- Sunucu: `019_yetki_kapsam_disi.sql` — `rol_bolum_eslestirme.rol` artık `DISI` (kapsam dışı) de olabilir; satır yok = "eşleşme bekliyor". `eslestirmeListe` son güncelleyen/zamanı döner. DISI rol vermez. Bilinen sınır: 013'teki "BIRIM" ikame uyarısı, DISI satırı olan bölümde tetiklenmez (satır var sayılır).
- Prototipten alınmayanlar: üst başlık/sekme çubuğu ve tema düğmesi (uygulama kabuğu var); örnek personel verisi yerine gerçek kadro.

## Dilim 24 – Akademik ve Kurumsal Takvim (Murat 26-27.11.2026: prototip %100'e yakın)
Bkz. CHANGELOG Dilim 24; sınama: docs/test-dilim-24.md. Üçüncü tür AKADEMIK (021).

## Dilim 25 – İzin ve Sağlık Raporu ekranı (Murat 27.11.2026: prototip %100'e yakın)
Bkz. CHANGELOG Dilim 25; sınama: docs/test-dilim-25.md. Yalnız arayüz (`.izv`).

## Dilim 26 – Görünürlük, Yenile, talep arama (Murat 27.11.2026 madde 1, 3, 7)
Bkz. CHANGELOG Dilim 26; sınama: docs/test-dilim-26.md.

## Dilim 27 – Havuz düzeltmeleri (Murat 27.11.2026 madde 4–5)
Bkz. CHANGELOG Dilim 27; sınama: docs/test-dilim-27.md.

## Dilim 28 – Haftalık Özet'ten yönetim, proje bağlamı (Murat 27.11.2026 madde 2, 6)
Bkz. CHANGELOG Dilim 28; sınama: docs/test-dilim-28.md.

## Dilim 29 – Dört düzeltme (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 29; sınama: docs/test-dilim-29.md.

## Dilim 30 – Yedi düzeltme (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 30; sınama: docs/test-dilim-30.md.

## Dilim 31 – Test altyapısı (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 31; elle kabul: docs/KABUL-LISTESI.md.

## Dilim 32 – Süre uzatma otomatik atama + tarih seçici (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 32; sınama: docs/test-dilim-32.md.

## Dilim 33 – Sekme düzeni, zaman aşımı, simge (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 33; sınama: docs/test-dilim-33.md.

## Dilim 34 – Vekâleten talep, takvim ÖÖ/ÖS, şablon yükleme (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 34; sınama: docs/test-dilim-34.md.

## Dilim 35 – Görev / Durum Detayı + Görevi Yönet (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 35; sınama: docs/test-dilim-35.md.

## Dilim 36 – Analiz kokpiti (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 36; sınama: docs/test-dilim-36.md.

## Dilim 37 – Takvim şablonu okuma düzeltmesi (Murat 28.11.2026)
Bkz. CHANGELOG Dilim 37; sınama: docs/test-dilim-37.md.

## Dilim 38/38b/39 – Kontrol aşaması (Murat 28–29.11.2026)
Bkz. docs/KONTROL-RAPORU.md ve CHANGELOG; sınama: docs/test-dilim-39.md.

## Dilim 40 – Yetki haritası (Murat 29.11.2026)
Bkz. CHANGELOG ve docs/YETKI-HARITASI.md.

## Dilim 41 – Tarih seçici katmanı (Murat 29.11.2026)
Bkz. CHANGELOG Dilim 41.

## Dilim 42 – Tek yapılandırma dosyası (Murat 29.11.2026)
Bkz. CHANGELOG Dilim 42.

## Dilim 43 – Denetim Merkezi (Murat 29.11.2026)
Bkz. CHANGELOG Dilim 43. Prototipten bire bir: 5 KPI, 3 sekme, 8 alan haritası, süzgeçler, ayrıntı, CSV; sunucuda olay_log + 028.

## Dilim 44 – CANLI'da sade Sistem sayfası (Murat 30.11.2026)
Bkz. CHANGELOG Dilim 44.

## Dilim 45 – Düzeltmeler (Murat 30.11.2026)
Bkz. CHANGELOG Dilim 45.

## Dilim 46 – Yerel kopyadan çalışma (Murat 1.12.2026)
Bkz. CHANGELOG Dilim 46. Ağ klasöründen açılan exe, TLS el sıkışması zaman aşımına uğruyordu; yerel kopyadan çalışınca bağlanıyor.

## Dilim 47 – Vekâlet yetkisi, kişi bazlı hariç tutma, bağlantı kutusu (Murat 2.12.2026)
Bkz. CHANGELOG Dilim 47. SQL 030/031 gerçek sunucuda sınanmadı.

## Dilim 70 – Kapalı görevi kalıcı sil (Murat 9.12.2026)
Bkz. CHANGELOG Dilim 70.

## Dilim 68 – Özet Onay Kutusu (Murat 8.12.2026)
Bkz. CHANGELOG Dilim 68.

## Dilim 67 – Görevi başka tarihe taşı / ertele (Murat 8.12.2026)
Bkz. CHANGELOG Dilim 67.

## Dilim 66 – Atanamadı e-postası, açıkta günler, çoklu bildirim, rapor (Murat 8.12.2026)
Bkz. CHANGELOG Dilim 66.

## Dilim 65 – Atama yapılamayan günü bildirme (Murat 7.12.2026)
Bkz. CHANGELOG Dilim 65.

## Dilim 64 – Talep No Konum'un üstünde (Murat 6.12.2026)
Bkz. CHANGELOG Dilim 64.

## Dilim 63 – Kapsamlı kontrol, temizlik (5.12.2026)
Bkz. CHANGELOG Dilim 63 ve KONTROL-RAPORU.

## Dilim 62 – Yazı ölçeği denetimi, SQL yedek listesi (5.12.2026)
Bkz. CHANGELOG Dilim 62.

## Dilim 61 – Atamada Hepsi kutusu, logo kaydırıcısı (Murat 5.12.2026)
Bkz. CHANGELOG Dilim 61.

## Dilim 60 – Yazı ayarları tüm alanlara (Murat 5.12.2026)
Bkz. CHANGELOG Dilim 60: 6 yazı alanı, `--yk` ölçeği, kapsam dışı kalan yer yok.

## Dilim 59 – HASC e-posta şablonları (Murat 5.12.2026)
Bkz. CHANGELOG Dilim 59: 18 şablon, yeni yer tutucular, Ayarlar › E-posta › Uygulama kısayolu.

## Dilim 58 – Postada talep numarası (Murat 5.12.2026)
Bkz. CHANGELOG Dilim 58: TLP-0-0000 hatası, tetikleyici sırası + canlı kod okuma.

## Dilim 57 – Sol menü düzeni (Murat 4.12.2026)
Bkz. CHANGELOG Dilim 57: Ayarlar › Görünüm › Menü düzeni (Üstte/Solda), daraltma, Yeni talep en üstte, bağlantı kutusu menü altında.

## Dilim 56 – Posta, gösterge, ikame, ayar (Murat 4.12.2026)
Bkz. CHANGELOG Dilim 56: rapor postaları (olay 17/18), rapor göstergesi, her çıkarmada ikame, konum/logo veritabanında + filigran boyutu.

## Dilim 55 – Rapor yönetici onayı (Murat 4.12.2026)
Bkz. CHANGELOG Dilim 55: Yönetici dışı rapor yüklemesi onay bekler; onayda tarih düzeltilir.

## Dilim 54 – Düzeltmeler (Murat 4.12.2026)
Bkz. CHANGELOG Dilim 54: revizede sorumlu devri, ikame düşmesi, sabit logo/bağlantı kutusu, revize formu kaybı.

## Dilim 53 – Vekâleten talepte posta (Murat 4.12.2026)
Bkz. CHANGELOG Dilim 53: olay 16; vekâleten onaya gönderilen talepte sorumluya ve vekâleten açana posta.

## Dilim 52 – Posta durumu denetimi (Murat 3.12.2026)
Bkz. CHANGELOG Dilim 52: bağlantı penceresinde uygulama + Outlook yetki denetimi, hata/uyarıda kırmızı/turuncu kutu.

## Dilim 51 – Gönderim takibi (Murat 3.12.2026)
Bkz. CHANGELOG Dilim 51: kişinin kendi postalarını izlediği rozet + pencere, Outlook onayı bekleyen postada uyarı bandı ve Outlook'u öne getirme, hatalıyı tekrar deneme.

## Dilim 50 – Yetki düşürme (Murat 3.12.2026)
Bkz. CHANGELOG Dilim 50. Yönetici olarak açılan exe kendini normal yetkiyle yeniden başlatır (Outlook yetki uyumu).

## Dilim 75 – Görevi Yönet yeni arayüz (Murat 11.12.2026)
Bkz. CHANGELOG Dilim 75. Yalnız arayüz.

## Dilim 74 – Revizede gün atlama (Murat 10.12.2026)
Bkz. CHANGELOG Dilim 74. Yalnız arayüz.

## Dilim 73 – Görevi Yönet'ten personel atama (Murat 10.12.2026)
Bkz. CHANGELOG Dilim 73. Yalnız arayüz.

## Dilim 72 – E-posta alıcı/CC düzenleme (Murat 10.12.2026)
Bkz. CHANGELOG Dilim 72. SQL 050 sunucuda sınanmadı.

## Dilim 49 – E-posta taslakları ve CC (Murat 3.12.2026)
Bkz. CHANGELOG Dilim 49. Kararlar: taslaklar yer tutucuyla sunucuda doldurulur; CC olay bazında (rol ve kişi); #5 zorunlu (kapatılamaz); yoğun gün özet postası yok. SQL 034 gerçek sunucuda sınanmadı.

## Dilim 48 – Otomatik e-posta (Murat 2.12.2026)
Bkz. CHANGELOG Dilim 48. Karar: adres Özlük'ten (e_mail_int, yoksa e_mail); gönderen işlemi yapanın Outlook'u; tüm türler başta açık. SQL 032/033 ve Outlook gönderimi gerçek sunucuda sınanmadı.

## Dilim 76 – Onay kutusunda e-posta tiki (Murat 11.12.2026)
Bkz. CHANGELOG Dilim 76. SQL 051 sunucuda sınanmadı.

## Dilim 77 – Tek günlük ikame, görev denetim günlüğü (Murat 11.12.2026)
Bkz. CHANGELOG Dilim 77. SQL 052 sunucuda sınanmadı.

## Dilim 78 – Havuz günlük paneli düzeltmesi (Murat 11.12.2026)
Bkz. CHANGELOG Dilim 78. SQL 053 sunucuda sınanmadı.

## Dilim 79 – Sistem ayarları, e-posta hata kartı, denetim süzgeci (Murat 12.12.2026)
Bkz. CHANGELOG Dilim 79. SQL 054 sunucuda sınanmadı.

## Dilim 80 – Öneri paketi (Murat 12.12.2026)
Bkz. CHANGELOG Dilim 80. SQL 055–060 sunucuda sınanmadı.

## Dilim 81 – Haftalık Özet tablosunu e-postayla gönderme (Murat 13.12.2026)
Bkz. CHANGELOG Dilim 81. SQL değişikliği yok; gerçek Outlook gönderimi sınanmadı.

## Dilim 82 – Adres listeleri, yazdır/PDF, ikame geri alma, toplu çıkarma (Murat 13.12.2026)
Bkz. CHANGELOG Dilim 82. SQL 061–062 sunucuda sınanmadı.

## Dilim 83 – Pazartesi sabahı otomatik haftalık özet (Murat 13.12.2026)
Bkz. CHANGELOG Dilim 83 ve docs/HAFTALIK-OZET.md. SQL 063 sunucuda sınanmadı.

## Dilim 84 – E-posta almayacak kişiler (Murat 13.12.2026)
Bkz. CHANGELOG Dilim 84. SQL 064 sunucuda sınanmadı.

## Dilim 85 – Erken bitiş nedeni kutusu (Murat 14.12.2026)
Bkz. CHANGELOG Dilim 85.

## Dilim 86 – Eksik Kadro 5 gün + doğrudan liste (Murat 14.12.2026)
Bkz. CHANGELOG Dilim 86.

## Dilim 87 – Haftalık özet ayarı E-posta sayfasına (Murat 14.12.2026)
Bkz. CHANGELOG Dilim 87.

## Dilim 88 – ATANAMADI durumu (Murat 14.12.2026)
Bkz. CHANGELOG Dilim 88. SQL 065 sunucuda sınanmadı.

## Dilim 89 – Yeniden aç, muaf rozeti, e-posta eksik raporu (Murat 14.12.2026 önerileri)
Bkz. CHANGELOG Dilim 89.

## Dilim 90 – Tarih biçimi, rapor onayı sayacı, yönetici bildirimi (Murat 15.12.2026)
Bkz. CHANGELOG Dilim 90. SQL 067 sunucuda sınanmadı.

## Dilim 91 – Geçmiş güne düşen rapor otomatik Atanamadı (Murat 15.12.2026)
Bkz. CHANGELOG Dilim 91. SQL 068 sunucuda sınanmadı.

## Dilim 93 – Revize e-postasında istenen değişiklikler (Murat 16.12.2026)
Bkz. CHANGELOG Dilim 93. SQL 070 sunucuda sınanmadı.
## Dilim 92 – Nabız yoklaması ve anında rozet (Murat 16.12.2026)
Bkz. CHANGELOG Dilim 92. SQL 069 sunucuda sınanmadı.

## Dilim 95 – Haftalık özet e-postası hafta seçimi (Murat 16.12.2026)
Bkz. CHANGELOG Dilim 95. SQL değişikliği yok.
## Dilim 96 – E-posta tablosu Haftalık Özet görünümünde (Murat 16.12.2026)
Bkz. CHANGELOG Dilim 96. SQL değişikliği yok.

## Dilim 97 – E-posta alıcı önerisi, görev listesi, önizleme (Murat 17.12.2026)
Bkz. CHANGELOG Dilim 97. SQL 072 sunucuda sınanmadı.

## Dilim 98 – Haftalık özet tekrar gönderim (Murat 17.12.2026)
Bkz. CHANGELOG Dilim 98. SQL 073 sunucuda sınanmadı.

## Dilim 99 – Kadro tahmini, yük dengesi, Excel (Murat 20.12.2026)
Bkz. CHANGELOG Dilim 99. SQL 074 sunucuda sınanmadı.

## Dilim 100 – Vekâleten açana onay/ret e-postası (Murat 21.12.2026)
Bkz. CHANGELOG Dilim 100. SQL 075 sunucuda sınanmadı.
