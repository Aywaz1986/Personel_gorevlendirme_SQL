# Haftalık özet e-postası (tasarım, 13.12.2026)

Durum: KODLANDI (Dilim 83). Alıcılar güncellendi: talep yapan Proje Sorumluları + saha personeli + Yönetici'nin seçtiği ek kişiler (ilk karar "yalnız Yönetici" idi). Karar: yalnız Yönetici; Pazartesi sabah (cari hafta); mevcut Outlook kuyruğu.

## Kararlar
- Alıcı (1. aşama): yalnız Yönetici. Sorumlu ve saha özetleri sonraki aşama.
- Zaman: Pazartesi sabah, cari hafta (Pzt–Cuma). Gün/saat Ayarlar › Sistem'den değişir.
- Gönderim: mevcut e-posta kuyruğu + Outlook; uygulama açıkken gider, kaçırılan hafta ilk açılışta telafi edilir.
- Aynı hafta ikinci kez üretilmez (kuyrukta hafta anahtarı).
- `dbo.*` nesnelerine dokunulmaz; kapsam sunucuda süzülür.

## İçerik (Yönetici)
Toplam görev; tam/kısmen atanmış; eksik kadro (görev ve kişi-gün); onay bekleyen revize ve ikame; izin/rapor boşlukları; geçen haftanın iptal ve atanamadı sayıları.

## Dilimler
1. `sp_haftalik_ozet_uret` + önizleme ekranı (yalnız Yönetici) + SQL testi
2. Şablon, kuyruğa yazma, "Şimdi gönder"
3. Zamanlama, ayarlar (açık/kapalı, gün, saat, boş hafta), telafi
4. Sorumlu ve saha özetleri, kılavuz
