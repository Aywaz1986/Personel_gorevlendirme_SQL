# Gorevlendirme.App (Personel Görevlendirme – SQL Server sürümü)

Merkezi personel görevlendirme, talep ve izleme sistemi: proje sorumluları talep açar, merkez yöneticisi onaylayıp atar, saha personeli kendi görevini, izin ve rapor beyanını izler.
Teknoloji: .NET + WinForms kabuğu + WebView2 + Microsoft.Data.SqlClient; kurulum gerektirmeyen tek exe. Veriler Özlük ile aynı sunucudaki `SST_Ozluk` veritabanında, yalnızca `gorev` şemasında durur.

> Bu depo, eski tek dosya HTML/SQLite aracından (`personel-gorevlendirme-araci`) **ayrı bir projedir**. Atama mantığı korunur; talep akışı, ÖÖ/ÖS yarım gün, izin/rapor beyanı, çok kullanıcılı çalışma eklenir. Fazla mesai ve yıllık izin bu sürümde yoktur.

## Çalışma kuralları (önce bunları okuyun)
1. **dbo.* nesnelerine dokunulmaz.** Yazma, DDL, GRANT yok; okuma yalnızca kadro eşitleme yordamında. CI `tools/dbo_koruma.py` ile denetler.
2. **Dallı akış.** `main`'e doğrudan yazılmaz. Her dilim `dilim-N-ad` dalında gelir, GitHub Actions derler, exe indirilip denenir, onaylanırsa birleştirilir.
3. **Bir dilim bitmiş sayılması için:** kod derleniyor + testler geçiyor + sınama listesi yazılmış + `CHANGELOG.md`, `docs/PLAN.md`, `README.md` ve (ekran/akış değiştiyse) `docs/Kullanma-Kilavuzu.docx` güncel.
4. **Sınanmayan şey "bitti" değildir.** SQL Server gerektiren dilimler sunucuda denenmeden `[~]` kalır.
5. **Depoya veri girmez:** personel verisi, `.db`, Excel, fotoğraf, parola, bağlantı bilgisi. Sınama verisi uydurmadır.
6. **Kararlar `CLAUDE.md` içinde ve değişmezdir**; değişecekse önce yazılı onay.

## Süreç durumu
Ayrıntı: [`docs/PLAN.md`](docs/PLAN.md), dilim içerikleri: [`docs/DILIMLER.md`](docs/DILIMLER.md). Değişiklikler: [`CHANGELOG.md`](CHANGELOG.md).

| Dilim | Konu | Durum |
|---|---|---|
| 0 | İskelet, belgeler, dbo koruma denetimi | birleştirildi |
| 1 | Şema çekirdeği, ORTAM bayrağı, kaldır/sıfırla, `Migrator`, kabuk | birleştirildi |
| 2 | Kimlik, roller, kadro eşitleme, ilk arayüz, kılavuz aracı | birleştirildi (PR #3) |
| 3 | Proje havuzu + akademik takvim | dal `dilim-3-havuz-takvim` (kodlandı; CI, el sınaması bekliyor) |
| 3b | **Eski veri: kuru çalıştırma raporu** | kodlandı, CI/el sınaması bekliyor |
| 4 | **Talep (Proje Sorumlusu)**: talep formu, liste, kopyala, revize, geri çek, önerilen personel | dal `dilim-4-talep` (kodlandı; CI, el sınaması bekliyor) |
| 5 | **Atama (Yönetici)**: gün/dilim bazlı atama, kısmi atama, çakışma kararı, ret nedeni, bildirim, aday önerisi | dal `dilim-5-atama` (kodlandı; CI, el sınaması bekliyor) |
| 6 | **Haftalık matris**: 7 günlük ortak tablo (ÖÖ/ÖS bölünmüş hücre), filtreler, hafta geçişi, 30 sn yenileme, Excel çıktısı | dal `dilim-6-matris` (kodlandı; CI, el sınaması bekliyor) |
| 7 | **İzin ve rapor**: izin talebi/onay/ret/kısaltma, vekaleten giriş, rapor evrakı (veritabanında), rapor kazanır, matriste izin/rapor hücreleri, Saha "Görevlerim" | dal `dilim-7-izin-rapor` (kodlandı; CI, el sınaması bekliyor) |
| 8 | **Revize, iptal, ikame, devir**: görev iptali, erken bitiş, atamadan çıkarma, ikame (personel değiştirme), revize isteği/onayı (metin, saat, kişi sayısı), sorumlu devri | dal `dilim-8-revize-ikame` (kodlandı; CI, el sınaması bekliyor) |
| 9 | **Analiz ve arşiv**: ana proje bazlı adam-gün, personel analizi (izin/rapor dahil), kişi detayı, tarihsiz geçmiş görevler arşivi, Excel'e aktarma | dal `dilim-9-analiz` (kodlandı; CI, el sınaması bekliyor) |
| 10 | **Canlıya geçiş**: canlı kontrol listesi + tek yönlü `sp_ortam_canli`, eski veri gerçek aktarımı (geri alınabilir), geri dönüş betiği, tam fonksiyon testi | dal `dilim-10-canli-gecis` (kodlandı; CI, el sınaması bekliyor) |
| 11 | **Senaryo tamamlama**: Saha / Operasyon Notu (nitelik yerine), talep iletişim (telefon), aday özeti, müsait/tatil analizi, yerleşke filtresi, ikame bekleyen kutusu, menü rozetleri, 30 sn yenileme, standart evrak adı | dal `dilim-11-senaryo-tamamlama` (kodlandı; CI, el sınaması bekliyor) |
| 12 | **Senaryo eksikleri + Ayarlar**: Ayarlar sayfası (yazı/tema, kullanıcılar, rol eşleştirme, kadro, işlem günlüğü), rol bazlı talep listeleri, revizede kişi seçerek çıkarma + müsaitlik, rapor tarihi düzeltme, analiz kırılımı, "Sadece müsaitler", ayrı sayaçlar | dal `dilim-12-senaryo-eksikleri` (kodlandı; CI, el sınaması bekliyor) |
| 13 | **Gizli bağlantı + yüzen pencere**: bağlantı exe klasöründeki dosyadan sessizce kurulur (normal kullanıcı form görmez), Yönetici varsayılanı yazar/siler, iğnelenebilir yüzen bağlantı penceresi (Özlük ile aynı), sade bilgi ekranları | dal `dilim-13-baglanti-yapilandirma`, test: `docs/test-dilim-13.md` |
| 14 | **Yeni arayüz tasarımı**: referans tasarımın renk/yapı/düğmeleri (üst çubuk, rol düğmeleri yalnız yetkili olanlara, KPI kartları, sekme şeridi), talep kartı (sağda kaydırmalı tavsiye kutusu, ortalanmış düğmeler), Kullanıcı Yetki sekmesi (+ Yeni yetkili ekle), Ayarlar ayrı sekme, gömülü yazı tipi + Yazı Ayarları, tema ve buzlu cam, `015` sayaç | dal `dilim-14-yeni-tasarim`, test: `docs/test-dilim-14.md` |
| 15 | **Havuz + takvim**: Proje/Görev Havuzu merkezî panel (kademeli açılır listeler, ağaç, ad düzeltme, birleştirme, pasife alma, **arşiv** nedenli), Akademik Takvim & Resmi Tatil yönetimi (Yıllık İzin/Resmi Tatil/Yarım Gün seçimi), Excel taramasında tarih başına tür seçimi, yıllık çizelge | dal `dilim-15-takvim-havuz`, test: `docs/test-dilim-15.md` |
| 16 | **Mantık + matris**: yıllı talep kodu (TLP-2026-0001), tavsiye kutusunda yalnız Saha rolü + tek tıkla **Ata**, 14 gün atama ufku, başlıkta "atandı", Haftalık Özet (saha durumları, Müsait, iletişim/sorumlu telefonu), Sorumlu için salt-okunur izin/rapor bilgisi, `017` | dal `dilim-16-mantik-matris`, test: `docs/test-dilim-16.md` |
| 17 | **Görünüm**: yönetici talep kartı 3 sütunlu özet, Revize & İkame talepler içinde 4. düğme, Proje Havuzu ve Akademik Takvim ayrı sekmeler (3×4 çizelge + yönetim penceresi), Kullanıcı Yetki alt alta, İşlem Günlüğü Ayarlar'da, tarih seçici (📅), logo + filigran, hizalama | PR bekliyor |
| 20 | **Kullanıcı Yetki Yönetimi** (prototip): 4 kart, Bölüm 1 istisna tablosu + modal, Bölüm 2 bölüm→rol (Kapsam Dışı / Eşleşme Bekliyor), taslak kaydetme, Etkin Yetki Test Et; `019_yetki_kapsam_disi.sql` | PR bekliyor |
| 21–23 | Hafta Pazartesi (özel tarih seçici); Proje düzeltmeleri (alt projesiz faaliyet, eski veri proje adı çözümü); Havuzda ↗ Taşı (`020`). Ayrıntı: CHANGELOG | PR #28–#30 |
| 24 | **Akademik ve Kurumsal Takvim** (prototip): yıl seçici, KPI, 3×4 matris, liste, toplu ekleme, CSV; üçüncü tür Akademik Tatil (`021`) | `dilim-24-takvim-prototip` |
| 25 | **İzin ve Sağlık Raporu ekranı** (prototip): KPI, 3 sekmeli yönetici görünümü, vekaleten pencere, saha/sorumlu self-servis kartları, arşiv CSV (yalnız arayüz) | `dilim-25-izin-prototip` |
| 26 | **Görünürlük + Yenile + talep arama**: takvim Sorumlu/Saha'da salt okunur, Yenile tüm veriyi yeniler, otomatik yenileme pencereyi bozmaz, talep araması, İletişim hep açık (yalnız arayüz) | `dilim-26-gorunurluk-yenile` |
| 35 | **Görev / Durum Detayı + Görevi Yönet ekranı** (5 sekme, özet kopyala/.eml, aynı ekiple devam talebi) | `dilim-35-gorev-yonet` |
| 36 | **Analiz kokpiti** (KPI kartları, görsel panel, 4 sekme, ▾ süzgeç, personel çekmecesi) | `dilim-36-analiz` |
| 37 | **Takvim şablonu okuma düzeltmesi** (kendi CSV şablonu: tür/zaman etiketleri) | `dilim-37-sablon-okuma` |
| 38 | **Kontrol aşaması** (yapı taraması, ölü kod/CSS temizliği, rapor) | `dilim-38-kontrol`, `dilim-38b-olu-kod` |
| 39 | **Arayüz işlevsel senaryo testleri** (9 senaryo, CI) | `dilim-39-senaryo` |
| 40 | **Yetki haritası + takvim etiket testleri** | `dilim-40-yetki-matrisi` |
| 41 | **Tarih seçici / bildirim katman düzeltmesi** | `dilim-41-secici-katman` |
| 42 | **Tek yapılandırma dosyası** (baglanti.json + pencere.json birleşti) | `dilim-42-tek-json` |
| 43 | **Denetim Merkezi** (çift katmanlı işlem günlüğü: islem_log + olay_log, tıklama/oturum/okuma/dışa aktarım izi) | `dilim-43-olay-log` |
| 44 | **CANLI'da sade Sistem sayfası** (Canlıya geçiş kartı tek satır, Eski veri sekmesi kaldırıldı) | kodlandı, CI bekliyor |
| 46 | **Yerel kopyadan çalışma**: ağ klasöründen açılan exe yerel kopyadan yeniden başlar, bağlantı zaman aşımı ayarı, bağlantı tanı çıktısı | kodlandı, CI bekliyor |
| 47 | **Vekâleten talepte Proje Sorumlusu yetkisi**, bölüm rolünden kişi bazlı hariç tutma, bağlantı kutusunda çalışma yeri + kadro eşitleme | kodlandı, CI bekliyor |
| 48 | **Otomatik e-posta bildirimleri**: Özlük'ten adres, bildirimden kuyruk, işlemi yapanın Outlook'u ile gönderim, tür bazında açma/kapama | kodlandı, CI bekliyor |
| 50 | **Yetki düşürme**: yönetici olarak açılan exe normal yetkiyle yeniden başlar (Outlook ile uyum) | kodlandı, CI bekliyor |
| 56 | **Rapor postası + göstergesi, her çıkarmada ikame, konum/logo veritabanında (filigran boyutu)** | kodlandı, CI bekliyor |
| 57 | **Sol menü düzeni** (Ayarlar › Görünüm, isteğe bağlı), daraltma, Yeni talep en üstte, bağlantı kutusu menü altında | kodlandı, CI bekliyor |
| 58 | **Postada talep numarası düzeltmesi** (TLP-0-0000 → gerçek kod) | kodlandı, CI bekliyor |
| 68 | **Özet Onay Kutusu** (tüm aksiyonlarda önce özet + onay; gönderim durumu kutuda) | kodlandı, CI bekliyor |
| 67 | **Görevi başka tarihe taşı / ertele** (SQL 045) | kodlandı, CI bekliyor |
| 66 | **Atanamadı e-postası, açıkta günler, çoklu bildirim, Analiz raporu** (SQL 044) | kodlandı, CI bekliyor |
| 65 | **Atama yapılamayan günü bildirme** (Atanamadı düğmesi: talebi reddetmeden gün düşer; SQL 043) | kodlandı, CI bekliyor |
| 64 | **Talep No satırı Konum'un üstünde** (izin/rapor hariç tüm postalar; SQL 042) | kodlandı, CI bekliyor |
| 63 | **Kapsamlı yapı kontrolü** + güvenli temizlik (ölü CSS, arayüzün çağırmadığı 5 köprü komutu) | kodlandı, CI bekliyor |
| 62 | **Yazı ölçeği denetimi** (CI) + SQL migrasyon öncesi kontrol listesi | kodlandı, CI bekliyor |
| 61 | **Atamada "Hepsi" kutusu** (tüm günleri tek tıkla seç) + logo boyutu kaydırıcısı belirginleştirildi | kodlandı, CI bekliyor |
| 60 | **Yazı ayarları tüm alanlara** (genel, başlık, tablo, form, talep, ayar; kapsam dışı yok) | kodlandı, CI bekliyor |
| 59 | **HASC e-posta şablonları** (18 olay) + Ayarlar › E-posta › Uygulama kısayolu | kodlandı, CI bekliyor |
| 55 | **Rapor yönetici onayı**: saha raporu onay bekler, onayda tarih düzeltme, ret | kodlandı, CI bekliyor |
| 54 | **Düzeltmeler**: revizede sorumlu devri, ikame düşmesi, sabit logo/bağlantı kutusu, revize formu kaybı | kodlandı, CI bekliyor |
| 53 | **Vekâleten talepte posta**: vekâleten onaya gönderilen talepte proje sorumlusuna ve vekâleten açana posta (olay 16) | kodlandı, CI bekliyor |
| 49 | **E-posta taslakları**: 15 olay için yönetilebilir konu/gövde (yer tutuculu), olay bazında CC (rol + kişi), zorunlu olay kilidi, talep gönderme / kişiye atama postaları | kodlandı, CI bekliyor |
| 45 | **Düzeltmeler**: TLP sıralaması, Görevi Yönet Vazgeç, havuz hedef arama, Talep Eden, .xlsx takvim şablonu | kodlandı, CI bekliyor |
| 34 | **Vekâleten talep (027), takvim ÖÖ+ÖS aynı gün, önizlemeli şablon yükleme** | `dilim-34-vekalet-takvim` |
| 33 | **Sekme düzeni + zaman aşımı + simge:** Ayarlar Yenile yanında, Bekleyen Talepler (Atanmış/Bekleyen/Revize/İzin Onayları), 20 dk boşta kapanma | `dilim-33-sekme-duzeni` |
| 32 | **Süre uzatmada otomatik atama** (026) + tarih kutularında seçici denetimi | `dilim-32-uzatma-atama` |
| 31 | **Test altyapısı:** komut/alan denetimi, ESLint, Playwright duman testi, yetki matrisi testi, kabul listesi | `dilim-31-test-altyapi` |
| 30 | **Yedi düzeltme:** havuz silme nedeni (025), geniş alan, Revize süre uzat/kısalt, takvim ipucu, Yenile=yetki/rol, özet alt proje, iletişim açık | `dilim-30-yedi-duzeltme` |
| 29 | **Dört düzeltme:** Revize&İkame uyarıları, hazır görünümler, CSV kayıt (`dosyaKaydet`), istisnada saha listesine ekle (024) | `dilim-29-dort-duzeltme` |
| 28 | **Haftalık Özet'ten görev yönetimi** (kart → Görevi yönet) + atanmış talepte proje bağlamı değiştirme (023, `talepProjeDegistir`) | `dilim-28-ozet-yonetim` |
| 27 | **Havuz düzeltmeleri**: birleştirmede talep/efor aktarımı (022), her seviyede Birleştir, aynı isimde Taşı→Birleştir, efor 0 kayıt silme (`havuzSil`) | `dilim-27-havuz-duzeltme` |
| 19 | **Haftalık Özet matrisi** (prototip): KPI şeridi, hazır/kişisel görünümler, 5 katmanlı özelleştirme çekmecesi, odak, gruplama, sabitleme, çakışma işareti (yalnız arayüz) | PR bekliyor |
| 18 | **Proje Havuzu ağaç-tablo** (Murat'un prototipine göre): özet kartları, Kapsam Özeti, Toplam Efor (adam-gün, `sp_havuz_efor`), derinlik/durum filtreleri, satır içi ad düzeltme, hızlı işlemler | PR bekliyor |

## Belgeler
| Dosya | İçerik |
|---|---|
| `CLAUDE.md` | Claude için kurallar ve değişmez kararlar |
| `docs/PLAN.md` | Durum, dış bağımlılıklar, dilim tablosu |
| `docs/DILIMLER.md` | Her dilimin içeriği ve bitiş ölçütü |
| `docs/MIMARI.md` | Katmanlar, kimlik akışı, kadro eşitleme, ortam bayrağı |
| `docs/SQL.md` | Şema standartları, ad haritası, betik düzeni, dbo koruma, test sıfırlama |
| `docs/YETKI.md` | Roller ve yetki matrisi |
| `docs/TASIMA.md` | Eski `gorevlendirme.db` → `gorev.*` aktarımı |
| `docs/ARAYUZ.md` | Köprü komutları (arayüz ↔ C#) |
| `docs/test-dilim-N.md` | Dilim sınama listeleri (SSMS adımları dahil) |

## Depo yapısı
```text
src/Gorevlendirme.App/   Bridge, Data (Migrator), Security (Surum), Services, Shell, Sql (gömülü betikler), Ui (üretilir)
tests/                   Gorevlendirme.Tests (SQL'siz), Gorevlendirme.SqlTests (CI'da SQL Server)
ui-src/                  arayüz kaynağı; `python build.py ../src/Gorevlendirme.App/Ui/index.html` ile birleşir (index.html depoda yok)
tools/                   dbo_koruma.py (+ test), sql/ (gorev_kaldir, gorev_sifirla, gorev_geri_donus, dbo_iz), kilavuz/ (Dilim 2)
docs/                    belgeler
.github/workflows/       guvenlik (gitleaks), dbo-koruma, build (derle + test + exe), sql-test (SQL Server konteyneri)
```
