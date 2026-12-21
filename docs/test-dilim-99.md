# Dilim 99 sınama listesi
SQL 074 sunucuda sınanmadı (CI sql-test sınar). Önce şema kurulum ekranı 074'ü uygular.

| Kim | Ne yapar | Beklenen |
|---|---|---|
| Yönetici | Menüden "Kadro Tahmini & Yük"ü açar | Bugünden 14 gün listelenir; her günde gerekli / atanmış / eksik / müsait saha ve durum görünür |
| Yönetici | Eksik kadrosu olan, müsait personelin yetmediği bir gün arar | Gün "Risk: müsait yetmiyor" rozetiyle işaretlenir; üstte "doldurulamayabilir" uyarısı çıkar |
| Yönetici | Gündeki "Göster" düğmesine basar | Bekleyen Talepler yalnız o günün eksik görevleriyle açılır ("Süzgeci kaldır" ile tümü döner) |
| Yönetici | Üstteki gün seçiminden 28 gün seçer | 28 gün listelenir |
| Yönetici | Hafta sonu ve tatil günlerine bakar | "Tatil" rozeti; müsait saha 0 |
| Yönetici | "Yük dengesi" sekmesinde "Son 30 gün" ile "Bu ay"ı dener | Aktif saha personeli doluluk çubuğuyla listelenir; üstte ortalama, yüksek/düşük/boşta sayıları |
| Yönetici | Durum süzgecinden "Boşta"yı seçer | Yalnız hiç görevi olmayanlar kalır |
| Yönetici | Her iki sekmede "⬇ Excel"e basar | Kayıt penceresi açılır; .xlsx'te sayı sütunları sayısaldır, tahminde "Eksik görevler" sütunu dolu |
| Yönetici/Sorumlu | Bekleyen Talepler'de "⬇ Excel"e basar | Görebildiği talepler (Sorumlu yalnız kendininkiler) .xlsx olur |
| Proje Sorumlusu / Saha | Menüye bakar | "Kadro Tahmini & Yük" görünmez |
| Yönetici | Denetim merkezinde olay günlüğüne bakar | Excel kayıtları `PLANLAMA_EXCEL` / `TALEP_EXCEL` olarak görünür |
