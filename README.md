# Merika

KPSS, AGS, ALES, YKS ve ÖABT'ye hazırlananlar için geliştirilmiş, çevrim dışı çalışan bir **soru takip ve çalışma uygulaması**. Flutter ile Android için yazıldı.

Çözülen soruları, konu ilerlemesini ve yapamadığın soruları tek yerde tutar; böylece neyi ne kadar çalıştığını net görürsün.

## Özellikler

- **Sınav seçimi:** KPSS (Lisans, Önlisans, Ortaöğretim), AGS, ALES, YKS (TYT, AYT, YDT) ve 17 ÖABT alanı
- **Soru takibi:** Günlük, haftalık ve aylık çözülen soru sayısı; boş bırakılan sorular da kaydedilir
- **Konu ilerlemesi:** Ders ve konu bazında tamamlanma yüzdesi, %100 olan konulara tik
- **Soru defteri:** Yapamadığın sorunun fotoğrafını çek, tarihe göre geri dön
- **Notlarım:** Yazılı not ve kalemle çizim notu, çok sayfalı; PNG veya metin olarak paylaşma
- **İstatistikler:** Grafiklerle çalışma özeti
- **Zamanlayıcı:** Pomodoro ve kronometre
- **Kişiselleştirme:** Açık, koyu ve sistem teması, renk seçenekleri, ekran kenarı sticker'ları

## Teknolojiler

| Alan | Kullanılan |
|---|---|
| Çatı | Flutter (Dart), Material 3 |
| Veri | SQLite (`sqflite`), `shared_preferences` |
| Grafik | `fl_chart` |
| Diğer | `image_picker`, `share_plus`, `path_provider`, `flutter_local_notifications` |

Müfredat verisi `assets/mufredat.json` ve `assets/mufredat_yks.json` dosyalarında tutulur. Konu listesi güncellendiğinde kullanıcının mevcut ilerlemesi korunur.

## Kurulum

```bash
git clone https://github.com/meryemkartal/merika.git
cd merika
flutter pub get
flutter run
```

APK üretmek için:

```bash
flutter build apk --release --split-per-abi
```

## Proje yapısı

```
lib/
  main.dart            giriş noktası
  sinav_secim.dart     sınav ve alan seçimi
  ana_sayfa.dart       günlük takip ekranı
  bolum.dart           ders ve konu ilerlemesi
  defter.dart          fotoğraflı soru defteri
  notlar.dart          yazılı ve kalemli notlar
  istatistik.dart      grafikler
  zamanlayici.dart     Pomodoro ve kronometre
  database.dart        SQLite katmanı
assets/
  mufredat.json        sınav müfredatları
  mufredat_yks.json    YKS müfredatı
```

## Geliştirici

Meryem Kartal, Siirt Üniversitesi Bilgisayar Mühendisliği
GitHub: [@meryemkartal](https://github.com/meryemkartal)
