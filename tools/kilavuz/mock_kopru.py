# Sahte (MOCK) köprü ve uydurma veri; hem kılavuz görüntüleri hem arayüz duman testi kullanır.
# Sahte (MOCK) WebView2 köprüsüyle çalışır; veriler uydurmadır.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'shots') + os.sep

KADRO = [
  {"sicilNo": "1001", "adiSoyadi": "Örnek Personel 1", "bolum": "Örnek Bölüm A", "kullaniciAdi": "ornek.p1", "rol": "SORUMLU", "aktif": True, "eposta": "ornek.p1@ornek.kurum"},
  {"sicilNo": "1002", "adiSoyadi": "Örnek Personel 2", "bolum": "Örnek Bölüm B", "kullaniciAdi": "ornek.p2", "rol": "SAHA", "aktif": True, "eposta": "ornek.p2@ornek.kurum"},
  {"sicilNo": "1003", "adiSoyadi": "Örnek Personel 3", "bolum": "Örnek Bölüm D", "kullaniciAdi": "ornek.p3", "rol": None, "aktif": True, "eposta": None},
  {"sicilNo": "0987", "adiSoyadi": "Örnek Personel 4", "bolum": "Örnek Bölüm B", "kullaniciAdi": None, "rol": None, "aktif": False},
]
VERI = {
  "epostaOzet": {"benimBekleyen": 0, "toplamBekleyen": 2, "toplamHata": 1, "toplamAtlanan": 1, "toplamGonderilen": 14, "genelAcik": True, "adresimVar": True, "yonetici": False},
  "epostaListe": [
    {"id": 3, "durum": "GONDERILDI", "deneme": 1, "hata": None, "alici": "Örnek Personel 2", "adres": "ornek.p2@ornek.kurum", "cc": "yonetici@ornek.kurum", "konu": "Görevlendirme: Göreve atandınız", "olusturma": "2026-12-02 10:15", "gonderim": "2026-12-02 10:15", "gonderen": "ALAN\\\\ornek.yonetici"},
    {"id": 2, "durum": "ATLANDI", "deneme": 0, "hata": "E-posta adresi yok (Özlük'te tanımlı değil)", "alici": "Örnek Personel 3", "adres": None, "konu": "Görevlendirme: Revize onaylandı", "olusturma": "2026-12-02 09:40", "gonderim": None, "gonderen": "ALAN\\\\ornek.yonetici"},
  ],
  "epostaOlayListe": [
    {"olay": 1, "baslik": "Talep gönderildi, onay bekliyor", "alici": "Yöneticiler", "konu": "[Görevlendirme] [{talep_no}] Talep gönderildi, onay bekliyor", "govde": "Sayın {alici_adi},\n\nTalep gönderildi, onay bekliyor.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "konuVarsayilan": "[Görevlendirme] [{talep_no}] Talep gönderildi, onay bekliyor", "govdeVarsayilan": "Sayın {alici_adi},\n\nTalep gönderildi, onay bekliyor.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "acik": True, "zorunlu": False, "degistirilmis": False, "turler": "ATANDI, ATAMA_KISI", "cc": []},
    {"olay": 2, "baslik": "Atama onaylandı", "alici": "Atanan personel ve talep sorumlusu", "konu": "[Görevlendirme] [{talep_no}] Atama onaylandı", "govde": "Sayın {alici_adi},\n\nAtama onaylandı.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "konuVarsayilan": "[Görevlendirme] [{talep_no}] Atama onaylandı", "govdeVarsayilan": "Sayın {alici_adi},\n\nAtama onaylandı.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "acik": True, "zorunlu": False, "degistirilmis": False, "turler": "ATANDI, ATAMA_KISI", "cc": []},
    {"olay": 3, "baslik": "Talep reddedildi", "alici": "Talep sahibi", "konu": "[Görevlendirme] [{talep_no}] Talep reddedildi", "govde": "Sayın {alici_adi},\n\nTalep reddedildi.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "konuVarsayilan": "[Görevlendirme] [{talep_no}] Talep reddedildi", "govdeVarsayilan": "Sayın {alici_adi},\n\nTalep reddedildi.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "acik": True, "zorunlu": False, "degistirilmis": False, "turler": "ATANDI, ATAMA_KISI", "cc": []},
    {"olay": 5, "baslik": "Çakışmada görevden çıkarma", "alici": "Çıkarılan personel ve çakışan görevin sorumlusu", "konu": "[Görevlendirme] [{talep_no}] Çakışmada görevden çıkarma", "govde": "Sayın {alici_adi},\n\nÇakışmada görevden çıkarma.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "konuVarsayilan": "[Görevlendirme] [{talep_no}] Çakışmada görevden çıkarma", "govdeVarsayilan": "Sayın {alici_adi},\n\nÇakışmada görevden çıkarma.\n\n• Talep No: {talep_no}\n• Proje: {proje}\n\n{mesaj}", "acik": True, "zorunlu": True, "degistirilmis": False, "turler": "ATANDI, ATAMA_KISI", "cc": [{"tip": "YONETICILER", "sicilNo": None, "ad": None, "eposta": None}]},
  ],
  "epostaOlayKaydet": {"tamam": True}, "epostaOlaySifirla": {"tamam": True}, "epostaOlayAc": {"tamam": True}, "epostaCcKaydet": {"tamam": True}, "epostaAliciKaydet": {"tamam": True},
  "epostaGenelKaydet": {"tamam": True}, "epostaKisayol": {"deger": "https://ornek/uygulama", "baglanti": "https://ornek/uygulama"}, "epostaKisayolKaydet": {"tamam": True, "deger": "https://ornek/uygulama", "baglanti": "https://ornek/uygulama"}, "epostaUstlen": {"adet": 2},
  "epostaDurum": {"seviye": "aktif", "metin": "Posta gönderimi aktif.", "uygulamaYonetici": False, "outlookCalisiyor": True, "outlookYonetici": False},
  "epostaBenim": [], "epostaTekrar": {"tamam": True}, "epostaOutlookOneGetir": {"bulundu": True},
  "epostaTani": {"uygulamaYonetici": False, "outlookCalisiyor": True, "outlookYonetici": False, "hesap": "ornek.yonetici@ornek.kurum", "gonderildi": True, "sureMs": 1840, "hata": None, "zamanasimi": False, "yorum": "Gönderim çalışıyor: sınama postası ornek.yonetici@ornek.kurum adresine gönderildi (1840 ms). Gelen kutunuzda görmelisiniz."},
  "epostaGonder": {"gonderilen": 2, "hatali": 0, "durduruldu": False, "sonHata": None},
  "baglantiDene": {"kayit": True, "bagli": True, "kaynak": "ortak", "sunucu": "ORNEKSUNUCU,1433", "veritabani": "SST_Ozluk"},
  "baglantiTani": {"metin": "", "calismaYeri": "Yerel disk"},
  "varsayilanBaglantiDurum": {"mevcut": True, "yol": "C:\\Uygulama\\Gorevlendirme.baglanti.json", "sunucu": "ORNEKSUNUCU,1433", "veritabani": "SST_Ozluk", "ozlukDosyasi": False},
  "surumDurum": {"durum": "tamam", "mesaj": "Sürüm uyumlu.", "engelle": False, "uygulama": "0.1.0", "hedefSema": 3, "sema": 3, "asgari": "0.1.0", "ortam": "TEST", "hesap": "ALAN\\ornek.yonetici", "pollingSaniye": 20},
  "kadroOzet": {"toplam": 4, "aktif": 3, "sonZaman": "2026-11-16T14:20:00", "sonKullanici": "ALAN\\ornek.yonetici", "sonAyrinti": json.dumps({"okunan": 4, "eklenen": 1, "guncellenen": 2, "pasife_alinan": 1, "degismeyen": 0})},
  "kadroListe": KADRO,
  "eslestirmeListe": [{"bolum": "Örnek Bölüm A", "rol": "SORUMLU", "kisi": 14, "sonKullanici": "ALAN\\ornek.yonetici", "sonZaman": "2026-11-14T09:20:00"}, {"bolum": "Örnek Bölüm B", "rol": "SAHA", "kisi": 120, "sonKullanici": "ALAN\\ornek.yonetici", "sonZaman": "2026-11-14T09:25:00"}, {"bolum": "Örnek Bölüm C", "rol": "DISI", "kisi": 4, "sonKullanici": "ALAN\\ornek.yonetici", "sonZaman": "2026-11-15T11:05:00"}, {"bolum": "Örnek Bölüm D", "rol": None, "kisi": 9}],
  "havuzEfor": [{"id": 1, "adamGun": 12.5}, {"id": 2, "adamGun": 9.0}, {"id": 3, "adamGun": 9.0}, {"id": 4, "adamGun": 9.0}, {"id": 5, "adamGun": 3.5}, {"id": 6, "adamGun": 0.5}],
  "havuzListe": [
    {"id": 1, "ustId": None, "seviye": 1, "ad": "Örnek Ana Proje A", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 2, "ustId": 1, "seviye": 2, "ad": "Örnek Alt Proje 1", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 3, "ustId": 2, "seviye": 3, "ad": "Örnek Faaliyet", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 4, "ustId": 3, "seviye": 4, "ad": "Örnek Yerleşke", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 5, "ustId": 1, "seviye": 2, "ad": "Örnek Alt Proje 2", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 6, "ustId": None, "seviye": 1, "ad": "Örnek Ana Proje B", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 7, "ustId": 3, "seviye": 4, "ad": "Örnek Yerleşke ", "aktif": True, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 8, "ustId": 3, "seviye": 4, "ad": "Örnek Salon", "aktif": False, "birlestirildiId": None, "arsiv": False, "arsivNeden": None},
    {"id": 9, "ustId": 3, "seviye": 4, "ad": "Eski Konum", "aktif": True, "birlestirildiId": 4, "arsiv": False, "arsivNeden": None},
  ],
  "talepAtananAdlar": [{"talepId": 1, "adlar": "Örnek Personel 2"}],
  "izinRaporBilgi": [{"sicil": "1006", "ad": "Örnek Personel 6", "gsm": "0532 666 66 66", "tur": "RAPOR", "ilkTarih": "2026-11-24", "sonTarih": "2026-11-27", "durum": "ONAYLI"}, {"sicil": "1007", "ad": "Örnek Personel 7", "gsm": "0532 777 77 77", "tur": "IZIN", "ilkTarih": "2026-11-26", "sonTarih": "2026-11-26", "durum": "BEKLIYOR"}],
  "matrisHafta": [{"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "Örnek Bölüm B", "gsm": "0532 222 22 22", "hucreler": [{"tarih": "2026-11-23", "zaman": "TAM", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumluGsm": "0532 111 11 11", "sorumlu": "Örnek Personel 1"}, {"tarih": "2026-11-24", "zaman": "TAM", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}, {"tarih": "2026-11-25", "zaman": "OO", "talepId": 1, "kod": "TLP-0002", "ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Kayıt", "konum": "Salon", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}]}, {"sicil": "1004", "ad": "Örnek Personel 4", "bolum": "Örnek Bölüm B", "hucreler": [{"tarih": "2026-11-25", "zaman": "OO", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}, {"tarih": "2026-11-25", "zaman": "OS", "talepId": 1, "kod": "TLP-0002", "ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Kayıt", "konum": "Salon", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}, {"tarih": "2026-11-27", "zaman": "TAM", "talepId": 1, "kod": "TLP-0002", "ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Kayıt", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}]}, {"sicil": "1005", "ad": "Örnek Personel 5", "bolum": "Örnek Bölüm C", "hucreler": [{"tarih": "2026-11-24", "zaman": "TAM", "talepId": 1, "kod": "TLP-0002", "ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Kayıt", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}, {"tarih": "2026-11-26", "zaman": "TAM", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 1"}]}],
  "izinListe": [
    {"id": 1, "kod": "IZN-0001", "sicil": "1000", "ad": "Örnek Kullanıcı", "bolum": "Örnek Bölüm A", "durum": "ONAY_BEKLIYOR", "tur": "Yıllık izin", "aciklama": None, "vekaleten": None, "retNedeni": None, "ilkTarih": "2026-12-07", "sonTarih": "2026-12-11", "gunSayisi": 5, "cakisanAtama": 2, "gunler": [{"tarih": "2026-12-07", "zaman": "TAM", "durum": "BEKLIYOR"}, {"tarih": "2026-12-08", "zaman": "TAM", "durum": "BEKLIYOR"}, {"tarih": "2026-12-09", "zaman": "TAM", "durum": "BEKLIYOR"}, {"tarih": "2026-12-10", "zaman": "TAM", "durum": "BEKLIYOR"}, {"tarih": "2026-12-11", "zaman": "TAM", "durum": "BEKLIYOR"}]},
    {"id": 2, "kod": "IZN-0002", "sicil": "1000", "ad": "Örnek Kullanıcı", "bolum": "Örnek Bölüm A", "durum": "ONAYLANDI", "tur": "Mazeret izni", "aciklama": "Örnek", "vekaleten": None, "retNedeni": None, "ilkTarih": "2026-11-26", "sonTarih": "2026-11-26", "gunSayisi": 1, "cakisanAtama": 0, "gunler": [{"tarih": "2026-11-26", "zaman": "OS", "durum": "ONAYLI"}]},
    {"id": 3, "kod": "IZN-0003", "sicil": "1003", "ad": "Örnek Personel 3", "bolum": "Örnek Bölüm B", "durum": "ONAYLANDI", "tur": "İdari izin", "aciklama": None, "vekaleten": "Örnek Kullanıcı", "retNedeni": None, "ilkTarih": "2026-11-30", "sonTarih": "2026-12-03", "gunSayisi": 4, "cakisanAtama": 0, "gunler": [{"tarih": "2026-11-30", "zaman": "TAM", "durum": "ONAYLI"}, {"tarih": "2026-12-01", "zaman": "TAM", "durum": "ONAYLI"}, {"tarih": "2026-12-02", "zaman": "TAM", "durum": "ONAYLI"}, {"tarih": "2026-12-03", "zaman": "TAM", "durum": "ONAYLI"}]},
    {"id": 4, "kod": "IZN-0004", "sicil": "1004", "ad": "Örnek Personel 4", "bolum": "Örnek Bölüm B", "durum": "REDDEDILDI", "tur": "Yıllık izin", "aciklama": None, "vekaleten": None, "retNedeni": "Aynı günlerde saha kabul testi planlı.", "ilkTarih": "2026-12-14", "sonTarih": "2026-12-15", "gunSayisi": 2, "cakisanAtama": 0, "gunler": [{"tarih": "2026-12-14", "zaman": "TAM", "durum": "IPTAL"}, {"tarih": "2026-12-15", "zaman": "TAM", "durum": "IPTAL"}]},
  ],
  "raporListe": [
    {"id": 1, "kod": "RPR-0001", "sicil": "1000", "ad": "Örnek Kullanıcı", "bolum": "Örnek Bölüm A", "ilkTarih": "2026-11-16", "sonTarih": "2026-11-18", "aciklama": None, "durum": "AKTIF", "evrakAdi": "rapor.pdf", "evrakTur": "application/pdf", "evrakBoyut": 184320, "eskiKayit": False, "vekaleten": None, "iptalNedeni": None, "cakisanAtama": 0},
  ],
  "gorevlerim": [
    {"tarih": "2026-11-24", "zaman": "TAM", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 16:35", "sorumlu": "Örnek Personel 2", "gorevMetni": "Örnek"},
    {"tarih": "2026-11-25", "zaman": "OO", "talepId": 1, "kod": "TLP-0001", "ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "saat": "07:30 - 12:30", "sorumlu": "Örnek Personel 2", "gorevMetni": "Örnek"},
  ],
  "revizeListe": [{"id": 1, "kod": "REV-0001", "talepId": 3, "talepKod": "TLP-0003", "durum": "BEKLIYOR", "isteyen": "Örnek Personel 1", "neden": "Ek personel gerekti", "gorevMetni": None, "nitelik": None, "saatBaslangic": None, "saatBitis": None, "gunler": [{"tarih": "2026-11-23", "zaman": "TAM", "kisi": 3}], "tarih": "2026-11-21T10:00:00", "retNedeni": None}],
  "sorumluDevirListe": [],
  "talepDenetim": [],
  "sistemAyarListe": [
    {"anahtar": "GUNCELLEME_YOLU", "deger": "", "aciklama": "Güncelleme yolu", "guncelleme": ""},
    {"anahtar": "ATAMA_UFKU_GUN", "deger": "14", "aciklama": "Atama ufku", "guncelleme": "2026-12-01T09:00:00"},
    {"anahtar": "MIN_UYGULAMA_SURUMU", "deger": "0.1.70", "aciklama": "Asgari sürüm", "guncelleme": "2026-12-01T09:00:00"},
  ],
  "sistemAyarKaydet": {"tamam": True},
  "eksikKontenjan": [{"talepId": 100, "kod": "TLP-0100", "gorev": "Örnek görev", "sorumlu": "Örnek Sorumlu", "ilkEksikTarih": "2026-12-14", "eksikKisiGun": 2}],
  "personelTakvim": [{"tarih": "2026-12-14", "zaman": "TAM", "tur": "GOREV", "etiket": "TLP-0100 · Örnek görev", "talepId": 100}, {"tarih": "2026-12-15", "zaman": "TAM", "tur": "IZIN", "etiket": "Yıllık izin", "talepId": None}],
  "atamaCikarmaGeriAl": {"tamam": True},
  "eskiKayitTemizle": {"ay": 18, "sinirTarih": "2025-06-12", "epostaSilinecek": 3, "epostaSilinen": 0, "epostaToplam": 10, "gunlukToplam": 50},
  "kadroEsitle": {"eklenen": 0, "guncellenen": 0, "pasifeAlinan": 0},
  "analizAnaProjeler": ["Örnek Ana Proje A", "Örnek Ana Proje B"],
  "analizProje": [
    {"ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "faaliyet": "Örnek Faaliyet", "adamGun": 7.5, "kisi": 3, "gun": 5, "talep": 2, "ilk": "2026-11-02", "son": "2026-11-13"},
    {"ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet 2", "adamGun": 2.0, "kisi": 1, "gun": 2, "talep": 1, "ilk": "2026-11-16", "son": "2026-11-17"},
    {"ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "adamGun": 5.0, "kisi": 2, "gun": 5, "talep": 1, "ilk": "2026-11-09", "son": "2026-11-13"},
  ],
  "matrisSurum": {"surum": "1-7"},
  "matrisEposta": {"gonderildi": True, "alici": 1, "satir": 3},
  "matrisBolumler": ["Örnek Bölüm A", "Örnek Bölüm B", "Örnek Bölüm C"],
  "atamaAdaylar": [
    {"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "Örnek Bölüm B", "onerildi": True, "gecmis": 6, "buTalepte": 0, "cakisanGun": 1},
    {"sicil": "1004", "ad": "Örnek Personel 4", "bolum": "Örnek Bölüm B", "onerildi": False, "gecmis": 3, "buTalepte": 0, "cakisanGun": 0},
    {"sicil": "1005", "ad": "Örnek Personel 5", "bolum": "Örnek Bölüm C", "onerildi": False, "gecmis": 0, "buTalepte": 0, "cakisanGun": 0},
  ],
  "talepGetir": {"id": 3, "kod": "TLP-0003", "durum": "ONAY_BEKLIYOR", "sorumluSicil": "1001", "sorumluAdi": "Örnek Personel 1", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "gorevMetni": "Örnek görev açıklaması.", "nitelik": None, "saatBaslangic": "07:30", "saatBitis": "16:35", "retNedeni": None,
    "gunler": [{"tarih": "2026-11-23", "zaman": "TAM", "kisi": 2, "atananlar": [{"id": 1, "sicil": "1004", "ad": "Örnek Personel 4"}]}, {"tarih": "2026-11-24", "zaman": "TAM", "kisi": 2, "atananlar": []}, {"tarih": "2026-11-25", "zaman": "OO", "kisi": 1, "atananlar": []}],
    "oneri": [{"sicil": "1002", "ad": "Örnek Personel 2"}]},
  "bildirimListe": [],
  "personelAra": [{"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "Örnek Bölüm B"}],
  "talepListe": [
    {"id": 3, "kod": "TLP-0003", "durum": "ONAY_BEKLIYOR", "sorumluSicil": "1001", "sorumluAdi": "Örnek Personel 1", "ilkTarih": "2026-11-23", "sonTarih": "2026-11-27", "ana": "Örnek Ana Proje A", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "gorevMetni": "Örnek görev açıklaması.", "nitelik": None, "saatBaslangic": "07:30", "saatBitis": "16:35", "gunSayisi": 5, "kisiGun": 5.0, "oneri": "Örnek Personel 2", "guncelleme": "2026-11-20 10:00"},
    {"id": 2, "kod": "TLP-0002", "durum": "TAMAMEN_ATANDI", "sorumluSicil": "1001", "sorumluAdi": "Örnek Personel 1", "ilkTarih": "2026-11-16", "sonTarih": "2026-11-20", "ana": "Örnek Ana Proje B", "alt": "Genel", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "gorevMetni": "Örnek ikinci görev.", "nitelik": None, "saatBaslangic": "08:00", "saatBitis": "17:00", "gunSayisi": 5, "kisiGun": 10.0, "oneri": None, "guncelleme": "2026-11-13 09:00"},
    {"id": 1, "kod": "TLP-0001", "durum": "GERI_CEKILDI", "sorumluSicil": "1001", "sorumluAdi": "Örnek Personel 1", "ilkTarih": "2026-11-09", "sonTarih": "2026-11-09", "ana": "Örnek Ana Proje A", "alt": "Örnek Alt Proje 1", "faaliyet": "Örnek Faaliyet", "konum": "Örnek Yerleşke", "gorevMetni": "Geri çekilen örnek.", "nitelik": None, "saatBaslangic": "07:30", "saatBitis": "16:35", "gunSayisi": 1, "kisiGun": 1.0, "oneri": None, "guncelleme": "2026-11-05 15:30"},
  ],
  "takvimListe": [
    {"id": 1, "baslangic": "2024-04-08", "bitis": "2024-04-08", "zaman": "TAM", "tur": "IDARI", "ad": "İdari izin", "yillik": True, "gun": 1, "kesilen": 1},
    {"id": 2, "baslangic": "2024-04-09", "bitis": "2024-04-09", "zaman": "OS", "tur": "RESMI", "ad": "Ramazan Bayramı arifesi", "yillik": False, "gun": 0.5, "kesilen": 0},
    {"id": 3, "baslangic": "2024-04-10", "bitis": "2024-04-12", "zaman": "TAM", "tur": "RESMI", "ad": "Ramazan Bayramı", "yillik": False, "gun": 3, "kesilen": 0},
    {"id": 4, "baslangic": "2024-05-01", "bitis": "2024-05-01", "zaman": "TAM", "tur": "RESMI", "ad": "Emek ve Dayanışma Günü", "yillik": False, "gun": 1, "kesilen": 0},
    {"id": 5, "baslangic": "2024-06-15", "bitis": "2024-06-21", "zaman": "TAM", "tur": "RESMI", "ad": "Kurban Bayramı", "yillik": False, "gun": 7, "kesilen": 0},
  ],
  "takvimOzet": {"kayit": 5, "resmiGun": 11.5, "idariGun": 1, "akademikGun": 0, "kesilenGun": 1},
  "takvimMetinOku": {"satirlar": [
    {"sira": 5, "baslangic": "2024-05-01", "bitis": "", "zaman": "TAM", "tur": "RESMI", "ad": "Emek ve Dayanışma Günü", "yillik": False},
    {"sira": 6, "baslangic": "2024-04-08", "bitis": "", "zaman": "TAM", "tur": "IDARI", "ad": "İdari izin", "yillik": True},
    {"sira": 7, "baslangic": "2024-04-10", "bitis": "2024-04-12", "zaman": "TAM", "tur": "RESMI", "ad": "Ramazan Bayramı", "yillik": False},
    {"sira": 8, "baslangic": "2024-02-30", "bitis": "", "zaman": "TAM", "tur": "RESMI", "ad": "Bozuk tarihli satır", "yillik": False},
  ], "yil": 2024, "mod": "STANDART"},
  "takvimOnizle": [
    {"sira": 5, "baslangic": "2024-05-01", "bitis": "2024-05-01", "zaman": "TAM", "tur": "RESMI", "ad": "Emek ve Dayanışma Günü", "yillik": False, "gun": 1, "durum": "AYNI", "hata": None},
    {"sira": 6, "baslangic": "2024-04-08", "bitis": "2024-04-08", "zaman": "TAM", "tur": "IDARI", "ad": "İdari izin", "yillik": True, "gun": 1, "durum": "AYNI", "hata": None},
    {"sira": 7, "baslangic": "2024-04-10", "bitis": "2024-04-12", "zaman": "TAM", "tur": "RESMI", "ad": "Ramazan Bayramı", "yillik": False, "gun": 3, "durum": "GUNCELLE", "hata": None},
    {"sira": 8, "baslangic": "2024-02-30", "bitis": "", "zaman": "TAM", "tur": "RESMI", "ad": "Bozuk tarihli satır", "yillik": False, "gun": None, "durum": "HATA", "hata": "Tarih okunamadı."},
  ],
  "canliKontrol": [
    {"sira": 1, "kontrol": "Ortam şu an TEST", "zorunlu": True, "tamam": True, "ayrinti": "ORTAM = TEST"},
    {"sira": 2, "kontrol": "En az bir aktif Merkez Yönetici", "zorunlu": True, "tamam": True, "ayrinti": "Yönetici sayısı: 1"},
    {"sira": 3, "kontrol": "Kadro dolu (aktif personel)", "zorunlu": True, "tamam": True, "ayrinti": "Aktif personel: 120"},
    {"sira": 4, "kontrol": "Proje havuzu dolu (en az bir konum)", "zorunlu": True, "tamam": True, "ayrinti": "Aktif konum: 12"},
    {"sira": 5, "kontrol": "Akademik takvim girilmiş", "zorunlu": False, "tamam": True, "ayrinti": "Takvim kaydı: 30"},
    {"sira": 6, "kontrol": "Asgari uygulama sürümü ayarlı (eski exe bağlanamasın)", "zorunlu": False, "tamam": False, "ayrinti": "MIN_UYGULAMA_SURUMU = 0.0.0"},
    {"sira": 7, "kontrol": "Eski araç verisi aktarılmış", "zorunlu": False, "tamam": True, "ayrinti": "Eski talep: 180, tarihsiz geçmiş: 179"},
    {"sira": 8, "kontrol": "Pilotta girilmiş deneme talebi yok", "zorunlu": False, "tamam": True, "ayrinti": "Eski aktarım dışı talep: 0"},
  ],
  "eskiAktarDurum": {"talep": 180, "atama": 640, "izin": 25, "rapor": 6, "gecmis": 179, "havuz": 31, "ortam": "TEST"},
  "rolPersonel": [{"sicil": "1002", "ad": "Örnek Personel 2", "bolum": "Örnek Bölüm B"}, {"sicil": "1003", "ad": "Örnek Personel 3", "bolum": "Örnek Bölüm B"}],
  "aciktaGunler": [{"talepId": 1, "kod": "TLP-0001", "tarih": "2026-12-08", "zaman": "TAM", "istenen": 1, "atanan": 0, "eksik": 1, "sorumlu": "Örnek Sorumlu", "ana": "Örnek Proje", "yerleske": "Mersin"}],
  "analizAtanamayan": [{"id": 1, "talepId": 1, "kod": "TLP-0001", "tarih": "2026-12-08", "zaman": "TAM", "ana": "Örnek Proje", "faaliyet": "Saha", "yerleske": "Mersin", "eksik": 1, "neden": "Uygun personel bulunamadı", "kaydeden": "Örnek Yönetici", "zamani": "2026-12-07 10:00"}],
  "atamaGunAtanamadi": {"talepId": 1, "durum": "KISMI", "eksik": 1, "gun": 1},
  "ikameBekleyenler": [{"talepId": 1, "kod": "TLP-0001", "ad": "Örnek Personel 6", "sicil": "1006", "ilk": "2026-11-30", "son": "2026-12-02", "gun": 3, "neden": "RAPOR"}],
  "sayaclar": {"bekleyenTalep": 2, "izinOnay": 1, "raporOnay": 1, "revizeBekleyen": 1, "ikameUyari": 1, "sahadaBugun": 3, "sahaToplam": 6, "onaylanan": 0, "reddedilen": 0, "bildirim": 0},
  "logListe": [{"id": 5, "zaman": "2026-11-23 08:20:11", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "islem": "ATAMA_ONAY", "nesne": "talepler", "nesneId": "1", "ayrinti": "TLP-0001: 2 atama"}],
  "denetimListe": [
    {"kayitNo": "OL-9041", "katman": "olay_log", "zaman": "2026-11-29 13:24:18", "alan": "SISTEM_OTURUM", "tip": "OKUMA", "islem": "LOG_GORUNTULE", "yordam": "sp_denetim_liste", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": None, "nesne": "DenetimMerkezi", "nesneNo": "AYAR-LOG", "ayrinti": "Yönetici tarafından İşlem Günlüğü ve Denetim Merkezi açıldı.", "bugun": True},
    {"kayitNo": "IL-4812", "katman": "islem_log", "zaman": "2026-11-29 13:18:42", "alan": "TALEP", "tip": "YAZMA", "islem": "BILDIRIM_OKUNDU", "yordam": None, "kullanici": "ALAN\\ornek.personel2", "adSoyad": "Örnek Personel 2", "surum": None, "nesne": "bildirimler", "nesneNo": "7", "ayrinti": "1 bildirim okundu işaretlendi.", "bugun": True},
    {"kayitNo": "OL-9040", "katman": "olay_log", "zaman": "2026-11-29 13:11:05", "alan": "IZIN_RAPOR", "tip": "OKUMA", "islem": "RAPOR_EVRAK_AC", "yordam": "sp_rapor_evrak", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": None, "nesne": "RaporEvrak", "nesneNo": "RPR-0001", "ayrinti": "Hassas evrak erişimi: Örnek Personel 3 (sicil 1003) sağlık raporu evrakı açıldı/indirildi.", "bugun": True},
    {"kayitNo": "IL-4811", "katman": "islem_log", "zaman": "2026-11-29 12:54:30", "alan": "ATAMA", "tip": "YAZMA", "islem": "ATAMA_IKAME", "yordam": None, "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": None, "nesne": "talepler", "nesneNo": "1", "ayrinti": "TLP-0001: Örnek Personel 3 yerine Örnek Personel 5 ikame atandı.", "bugun": True},
    {"kayitNo": "OL-9039", "katman": "olay_log", "zaman": "2026-11-29 12:41:12", "alan": "YETKI_KADRO", "tip": "YETKI_HATASI", "islem": "YETKISIZ_ISLEM_DENEMESI", "yordam": "istisnaKaydet", "kullanici": "ALAN\\ornek.personel3", "adSoyad": "Örnek Personel 3", "surum": "0.1.0", "nesne": "Komut", "nesneNo": "HATA-50023", "ayrinti": "SQL 50023: Bu işlem için yetkiniz yok.", "bugun": True},
    {"kayitNo": "OL-9038", "katman": "olay_log", "zaman": "2026-11-29 12:25:00", "alan": "SISTEM_OTURUM", "tip": "OTURUM", "islem": "ZAMAN_ASIMI", "yordam": "oturumBildir", "kullanici": "ALAN\\ornek.personel2", "adSoyad": "Örnek Personel 2", "surum": "0.1.0", "nesne": "Oturum", "nesneNo": None, "ayrinti": "20 dakika hareketsizlik nedeniyle istemci oturumu otomatik olarak kapatıldı.", "bugun": True},
    {"kayitNo": "OL-9037", "katman": "olay_log", "zaman": "2026-11-29 12:10:44", "alan": "ANALIZ", "tip": "DISA_AKTARIM", "islem": "EXCEL_AKTAR", "yordam": "analizExcel", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": "0.1.0", "nesne": "AnalizRapor", "nesneNo": "analiz-proje-2026-11-01-2026-11-28.xlsx", "ayrinti": "analiz-proje-2026-11-01-2026-11-28.xlsx dosyaya kaydedildi (24 satır).", "bugun": True},
    {"kayitNo": "OL-9035", "katman": "olay_log", "zaman": "2026-11-29 11:30:00", "alan": "HAFTALIK", "tip": "ARAYUZ", "islem": "UI_TOPLU_OLAY", "yordam": "olayToplu (10 sn yığın)", "kullanici": "ALAN\\ornek.personel2", "adSoyad": "Örnek Personel 2", "surum": "0.1.0", "nesne": "Arayüz", "nesneNo": "YIGIN-3", "ayrinti": "10 sn toplu arayüz yığını (3 olay): Sekme[Haftalık Özet] → Düğme[Excel] → Filtre[Bölüm]", "bugun": True},
    {"kayitNo": "OL-9033", "katman": "olay_log", "zaman": "2026-11-29 10:19:33", "alan": "ATAMA", "tip": "DOGRULAMA", "islem": "CAKISMA_ENGELI", "yordam": "atamaOnayla", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": "0.1.0", "nesne": "Komut", "nesneNo": "HATA-50030", "ayrinti": "SQL 50030: Örnek Personel 4 aynı gün ve zaman diliminde başka görevde.", "bugun": True},
    {"kayitNo": "IL-4808", "katman": "islem_log", "zaman": "2026-11-29 09:55:20", "alan": "IZIN_RAPOR", "tip": "YAZMA", "islem": "RAPOR_KAYDET", "yordam": None, "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": None, "nesne": "raporlar", "nesneNo": "1", "ayrinti": "Örnek Personel 3 için 1 günlük sağlık raporu işlendi.", "bugun": True},
    {"kayitNo": "OL-9032", "katman": "olay_log", "zaman": "2026-11-29 08:32:04", "alan": "SISTEM_OTURUM", "tip": "OTURUM", "islem": "OTURUM_AC", "yordam": "oturumBildir", "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": "0.1.0", "nesne": "Oturum", "nesneNo": None, "ayrinti": "Windows kimlik doğrulaması başarılı. Roller: YONETICI.", "bugun": True},
    {"kayitNo": "IL-4807", "katman": "islem_log", "zaman": "2026-11-28 17:40:11", "alan": "YETKI_KADRO", "tip": "YAZMA", "islem": "KADRO_ESITLE", "yordam": None, "kullanici": "ALAN\\ornek.yonetici", "adSoyad": "Örnek Yönetici", "surum": None, "nesne": "personel", "nesneNo": "-", "ayrinti": "24 aktif personel eşitlendi.", "bugun": False},
  ],
  "denetimOzet": [
    {"katman": "islem_log", "alan": "TALEP", "tip": "YAZMA", "adet": 1, "bugun": 1, "son": "2026-11-29 13:18:42"},
    {"katman": "islem_log", "alan": "ATAMA", "tip": "YAZMA", "adet": 1, "bugun": 1, "son": "2026-11-29 12:54:30"},
    {"katman": "islem_log", "alan": "IZIN_RAPOR", "tip": "YAZMA", "adet": 1, "bugun": 1, "son": "2026-11-29 09:55:20"},
    {"katman": "islem_log", "alan": "YETKI_KADRO", "tip": "YAZMA", "adet": 1, "bugun": 0, "son": "2026-11-28 17:40:11"},
    {"katman": "olay_log", "alan": "SISTEM_OTURUM", "tip": "OKUMA", "adet": 1, "bugun": 1, "son": "2026-11-29 13:24:18"},
    {"katman": "olay_log", "alan": "SISTEM_OTURUM", "tip": "OTURUM", "adet": 2, "bugun": 2, "son": "2026-11-29 12:25:00"},
    {"katman": "olay_log", "alan": "IZIN_RAPOR", "tip": "OKUMA", "adet": 1, "bugun": 1, "son": "2026-11-29 13:11:05"},
    {"katman": "olay_log", "alan": "YETKI_KADRO", "tip": "YETKI_HATASI", "adet": 1, "bugun": 1, "son": "2026-11-29 12:41:12"},
    {"katman": "olay_log", "alan": "ANALIZ", "tip": "DISA_AKTARIM", "adet": 1, "bugun": 1, "son": "2026-11-29 12:10:44"},
    {"katman": "olay_log", "alan": "HAFTALIK", "tip": "ARAYUZ", "adet": 1, "bugun": 1, "son": "2026-11-29 11:30:00"},
    {"katman": "olay_log", "alan": "ATAMA", "tip": "DOGRULAMA", "adet": 1, "bugun": 1, "son": "2026-11-29 10:19:33"},
  ],
  "denetimKapsam": [
    {"yordam": "sp_talep_kaydet", "yazar": True, "islemLog": True, "olayLog": False},
    {"yordam": "sp_atama_onayla", "yazar": True, "islemLog": True, "olayLog": False},
    {"yordam": "sp_bildirim_okundu", "yazar": True, "islemLog": True, "olayLog": False},
    {"yordam": "sp_rapor_evrak", "yazar": False, "islemLog": False, "olayLog": True},
    {"yordam": "sp_matris_hafta", "yazar": False, "islemLog": False, "olayLog": False},
  ],
  "olayTemizle": {"silinen": 0, "saklamaAy": 12},
  "olayToplu": {"yazilan": 0},
  "oturumBildir": {"kaydedildi": True},
  "istisnaListe": [
    {"hesap": "ALAN\\ornek.yonetici", "adiSoyadi": "Örnek Yönetici", "yonetici": True, "sorumlu": False, "saha": False, "aktif": True, "aciklama": "Kalite Yönetim Sistemleri baş sorumlusu: ana merkez yönetici yetkisi.", "sicilNo": "1000"},
    {"hesap": "ALAN\\ornek.personel2", "adiSoyadi": "Örnek Personel 2", "yonetici": False, "sorumlu": True, "saha": True, "aktif": True, "aciklama": "Hem görev talebi açıyor hem saha testlerine katılıyor.", "sicilNo": "1002"},
    {"hesap": "ALAN\\ornek.personel4", "adiSoyadi": "Örnek Personel 4", "yonetici": True, "sorumlu": False, "saha": False, "aktif": False, "aciklama": "Yıllık izin döneminde geçici vekalet (pasif).", "sicilNo": "1004"}],
}
def ben(kayitli, y, s, sa, g):
    return {"hesap": "ALAN\\ornek.kullanici", "kayitli": kayitli, "adiSoyadi": "Örnek Kullanıcı", "sicilNo": "1000", "bolum": "Örnek Bölüm A", "yonetici": y, "sorumlu": s, "saha": sa, "kaynak": "ISTISNA", "gorunumler": g, "varsayilan": g[0] if g else None}

def mock(benv):
    v = dict(VERI); v["ben"] = benv
    return """
window.__V=%s; window.__L=[];
window.chrome={webview:{addEventListener(t,f){window.__f=f},postMessage(m){setTimeout(()=>{const v=window.__V[m.cmd];if(v&&v.__hata){window.__f({data:{id:m.id,ok:false,code:v.__kod||'baglanti',error:v.__hata}});return}window.__f({data:{id:m.id,ok:true,data:(v!==undefined?v:{tamam:true})}})},0)}}};
""" % json.dumps(v)

