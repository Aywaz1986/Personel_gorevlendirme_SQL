# Kontrol raporu (Dilim 38)

Kapsam ve yöntem: main üzerinde (Dilim 37 sonrası) statik tarama + otomatik arayüz testleri. T-SQL ve C# gerçek sunucu/derleme olmadan yalnız statik incelenir: bu bulgular **sınanmadı**; CI `derle` ve `sql` işleri asıl doğrulamadır.

## Durum özeti
| Aşama | Kapsam | Durum |
|---|---|---|
| A1 | Köprü komutu ↔ arayüz çağrısı | Yapıldı (`arayuz_denetim.py`): 0 hata; 3 komut arayüzde kullanılmıyor (bilgi) |
| A2 | Kullanılmayan JS adları | Yapıldı: 15 silindi, 2 yanlış alarm |
| A3 | Kullanılmayan CSS | Yapıldı: 21 sınıf silindi (~3,7 KB) |
| A5 | Çağrılmayan SQL nesneleri | Yapıldı: 0 bulgu |
| B1/B4 | Düğme ve tam duman testi | Tam duman koşusu: 297 tıklama, 193 sn, 0 bulgu (4 rol × tüm sekmeler × düğmeler) |
| B2 | Satır içi işleyici tanımları | Yapıldı: 0 tanımsız |
| C1 | Yinelenen üst düzey JS adı | Yapıldı: 0 |
| D1 | Yordam statik incelemesi | Yapıldı: 86 yordam; hepsi `EXECUTE AS OWNER` ve başında yetki/kimlik denetimi (kadro eşitleme bilinçli istisna) |
| D2 | Göç zinciri | Yapıldı: numara boşluğu, sürüm kaydı, dbo dokunuşu: 0 hata |
| D3 | C# kalıpları | Yapıldı: `async void`, `.Result`, `.Wait()`, SQL birleştirme yok; yalnız `UiHost`/`WebViewLocator` temizlik `catch { }` (bilinçli) |
| E1 | Komut kapıları | Yapıldı: kapısız 15 komut tümü bilinçli (bağlantı, şema, dosya, kapat) |
| E3 | `innerHTML` kaçışları | Yapıldı: takvim şablonları `tkEsc` kullanıyor |
| F2 | İşlevsel senaryo testleri | Yapıldı (Dilim 39): `tests/ui/ui_senaryo.py`, 9 senaryo |
| E1/F1 | Yetki haritası, C# test boşlukları | Yapıldı (Dilim 40): `tools/yetki_haritasi.py`, `docs/YETKI-HARITASI.md`; takvim etiket testleri. Diğer servisler SQL gerektirir (CI `sql`) |

## Bulgular
**K-1 (düşük, kesin) mock_kopru.py geçersiz kaçış:** `"ALAN\ornek…"` Python'da SyntaxWarning; gelecek sürümlerde hata olur. Düzeltildi (`\\`).

**K-2 (düşük, ölü kod, şüpheli) kullanılmayan JS adları:** `AY_RENK`, `TAKVIM_KATEGORI`, `takvimAralikYaz`, `takvimAyAd`, `takvimGunYaz`, `takvimKategoriAlanlar`, `takvimKategoriSatirdan`, `takvimTurAd`, `takvimZamanAd` (004_takvim.js, prototip uyarlamasından kalan); `HZ_AG`, `HZ_HAZIR`, `HZ_VARSAYILAN` (004_matris.js); `bosSayfa` (005_kabuk.js); `havuzSeviyeAd` (004_havuz.js); `izinDurumAd`, `izinDurumTur` (004_izin_rapor.js, İzin sekmesi Dilim 33'te taşındı); `talepKisiGun` (004_talep.js). Silindi (Dilim 38b): 15 ad. `HZ_VARSAYILAN` ve `HZ_HAZIR` tarayıcının yanlış alarmıydı (`...HZ_VARSAYILAN` yayılım kullanımı); geri konuldu ve tarayıcı düzeltildi.

**K-3 (bilgi) kullanılmayan CSS:** `.adimlayici .alt-panel .araccubuk .ayb .diff-* .diger-sekme-kutu .govde2 .grafik-ipucu .hv-izgara .ikame-aday-secenek .izgara-2 .izgara-4 .kt .personel-kart .takbar .tamsatir .tk3 .uyarili .yonet`. Dilim 35'in Görevi Yönet CSS'inin bir kısmı (adimlayici, alt-panel, diff-*, ikame-*, izgara-*, personel-kart) kullanılmıyor: taslak/canlı etki modeli yapılmadığı için. Murat'ın kararıyla (29.11.2026) 21 sınıfın hepsi silindi (Dilim 38b); gerekirse prototipten yeniden alınır.

**K-4 (bilgi) arayüzde kullanılmayan komutlar:** `baglantiUnut`, `ping`, `runtime` (köprü tarafı hazır, arayüz çağırmıyor).

**K-5 (bilgi) `semaUygula` kapısız:** şema göçünü bağlantı öncesi çalıştırır; yetkisi SQL tarafındaki veritabanı rolüne bağlı. Sunucuda sınanmalı.

## Çalıştırılamayanlar (kullanıcı sunucusu gerekir)
Gerçek SQL Server'a karşı kabul listeleri (`docs/test-dilim-*.md`) Murat'ın ana bilgisayarında yapılır; CI'daki `sql` işi SqlTests'i geçici sunucuda çalıştırır (yeşil).
