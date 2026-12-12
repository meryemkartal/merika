# Merika — Claude Code Devir Notu (12 Aralık 2026)

## 1. Amaç
**Merika**: tek kişilik (solo) Flutter Android sınav hazırlık uygulaması. Sahibi: Siirt'te Bilgisayar Mühendisliği 3. sınıf öğrencisi. Hedef kitle: KPSS (Lisans/Önlisans/Ortaöğretim), AGS, ALES, YKS (TYT/AYT/YDT), 17 ÖABT alanı.

Özellikler: günlük soru takibi, konu bazlı tamamlanma %, fotoğraflı soru defteri ("Defter"), istatistikler (fl_chart), sticker'lar, Pomodoro/Kronometre, "Notlarım" (yazılı + kalemle not).

## 2. Çalışma kuralları (kullanıcının tercihi)
- **Hemen uygulamaya başlama.** Önce isteği nasıl anladığını/planı yaz, kullanıcı "tamam" deyince uygula.
- Cevaplar **Türkçe**, kısa (mobilde okunuyor). Kod: **tam dosya** olarak (parça yama değil), adım adım.
- Uygulamayı baştan başlatması gerekirse: `flutter run -d RFGYB48V0MZ` komutunu yaz. Hot reload yetmeyen değişiklikte (yeni paket, initState, DB) tam yeniden başlatma iste.
- Kullanıcı terminal/git komutlarında eksiksiz adım ister (hangi komut nereye yazılacak).
- Telefon: Samsung SM S938B. Geliştirme: Windows 11, VS Code.

## 3. Teknik yapı
- Flutter/Dart, Material 3. Paketler: sqflite, shared_preferences, image_picker, fl_chart, phosphoricons_flutter, flutter_local_notifications, **share_plus, path_provider** (son eklenenler: `flutter pub add share_plus path_provider`).
- DB sürümü **v7** (`database.dart`). `hizli_notlar` tablosu: `id, tur ('yazi'|'kalem'), baslik, icerik, sayfa` (+ tarih alanı). Diğer tablolar: konular, calisma_kayitlari, soru_notlari vb.
- Dosyalar (`lib/`): `main.dart, ana_sayfa.dart, bolum.dart, database.dart, defter.dart, istatistik.dart, sinav_secim.dart, sticker.dart, notlar.dart, zamanlayici.dart, bildirim.dart`. Varlıklar (`assets/`): `mufredat.json`, `mufredat_yks.json`.
- Sürüm: `pubspec` 1.0.0+4.

### Müfredat mekanizması (`mufredatiYukle`)
- Konu kimliği: `sinav|ders|ad`. JSON'da konu `"Ad"` ya da `{"ad":..., "grup":..., "eski":[...]}`.
- `eski`: aynı ders içindeki eski konu adları ya da `"<ders>|<konu>"` (ders adı değiştiyse). İlk eşleşen eski satır yeniden kullanılır (**ilerleme korunur**), diğer eski satırlar ona birleştirilir (calisma_kayitlari ve soru_notlari yeniden bağlanır, en yüksek ilerleme kalır, eski satırlar silinir).
- Kaydı ve ilerlemesi olmayan artık (orphan) konular silinir; kaydı olanlar kalır.
- Yedekler: `mufredat_yedek.json … mufredat_yedek4.json`. JSON'u değiştirirken önce yedek al, `json.load` ile doğrula.

### Notlar (`notlar.dart`, ~1850 satır)
- **Kalem notu:** JSON `{"s":[{"r":renk,"k":kalınlık,"p":[x,y,...]}], "n": sayfaSayısı}`; koordinatlar sayfa genişliğine göre normalize. `n` sadece >1 ise yazılır (boş not `{"s":[]}` kalmalı: `hizliBosTemizle` buna bakıyor). Sayfa oranı A4 (`_sayfaOrani = 1.4142`).
  - Sayfa sayısı = `max(_sayfaAdet, çizimin kapladığı sayfa)`. Alttaki hazır boş sayfa **yok**.
  - Yeni sayfa: düzenleme modunda, hareket **zaten en alttayken başlamışsa** ve 120 px aşağı çekilirse (iki parmak/kaydır aracı/sadece-kalem modunda tek parmak). Bir harekette en fazla 1 sayfa.
  - Sayfaya 550 ms basılı tutma (Listener tabanlı, >10 px hareket iptal) → "Sayfayı sil". Silince alttakiler `_sayfaOrani` kadar yukarı kayar; sınırı taşan çizgi uçları kesilir. Tek sayfa kalınca menü "Notu sil" olur → not silinir, listeye dönülür.
- **Yazılı not:** her sayfa ayrı TextField; sayfalar `\u000c` ile birleştirilir. Alttaki hazır boş sayfa yok; yeni sayfa en alttayken 60 px overscroll ile eklenir (düzenleme modu). Basılı tutma yine Listener ile (TextField long-press'i yuttuğu için). Sayfa silince kaydırma konumu ~900 ms kilitlenir (başa dönme sorunu için). Tek sayfa → notu sil.
- Liste: nota uzun bas → Paylaş (yazı: metin, kalem: sayfa sayfa PNG, 1080 px) / Sil; kaydırarak silme duruyor.

## 4. Yapılanlar (bu oturum)
1. **Alan Eğitimi** (Sınıf, Okul Öncesi, Özel Eğitim): konular öğretim alanı başına tek konuda birleştirildi, ilerleme korundu. (Sınıf 8, Okul Öncesi 3, Özel Eğitim 5 konu.)
2. **Müfredat denetimi** (ÖSYM 2026 MEB-AGS kılavuzu Tablo-1'e karşı): AGS'den "Eğitim ve Öğretimde Etik" kaldırıldı; Sayısal Yetenek 31 konu; ÖABT Tarih dersi "ÖABT: Eski Çağ Tarihi" oldu; ÖABT Sosyal Bilgiler "İktisat"→"Ekonomi".
3. **ÖABT Din Kültürü kontrolü:** resmî 15 başlığın hepsi karşılanıyor (Ortak Alan %20 + Temel İslam Bilimleri + İslam Tarihi/Felsefe/Din Bilimleri). "Türk-İslam Devletleri (Karahanlı, Gazneli, Selçuklu)" konusu İslam Tarihi ve Siyer dersine eklendi.
4. **Notlar:** sayfa silme (okuma+düzenleme modunda, boş sayfalar dahil), tek sayfa kalınca notu silme, talebe bağlı yeni sayfa ekleme (iki not türünde de), liste uzun basma menüsü (Paylaş/Sil), paylaşım (PNG/metin), başa dönme düzeltmesi denemeleri.
5. Flutter'ı yükseltmeme kararı: önce APK alınsın, sonra düşünülsün.

## 5. Önemli: test durumu
Geliştirme ortamında Dart/Flutter yoktu; kod yalnızca parantez dengesi ve JSON geçerliliği ile kontrol edildi, **cihazda doğrulanan kısım sınırlı**. Kullanıcıdan şu noktalarda geri bildirim bekleniyor / test edilmeli:
- Yazılı notta son sayfayı silince ekranın yerinde kalması (önceki iki denemede başa dönüyordu; son düzeltme konum kilidi + odak bırakma, doğrulanmadı).
- Kalem notunda iki parmakla en alttan yeni sayfa ekleme (eşik/jest ayarı gerekebilir).
- Liste menüsü Paylaş (share_plus, path_provider tam yeniden başlatma gerekir).
- Sınıra taşan çizgi olan notta alt sayfayı silme.
- Yeni "Türk-İslam Devletleri" konusunun müfredatta görünmesi.

## 6. Sıradaki işler
1. Yukarıdaki testler; sorun çıkan yerler düzeltilecek.
2. **Release APK:** `flutter build apk --release --split-per-abi` (sürüm 1.0.0+4; imzalama ayarı kontrol edilmeli).
3. ÖABT diğer alanlar için gerekirse benzer resmî doğrulama (Din Kültürü bitti).
4. **YKS:** ÖSYM resmî konu listesi yayımlamıyor (MEB TTKB kazanımları baz). 2027 kapsamı yayımlanınca `mufredat_yks.json` yeniden kontrol edilecek (2026'da çıkarılan konular ikincil kaynaklardan).
5. İsteğe bağlı: kalem notunda silmeyi okuma modunda çizgi bazında yapma sorusu cevapsız kalmıştı.

## 7. Dikkat
- Kullanıcıya ait ilerleme verisini silecek her değişiklikte (konu adı değişimi, birleştirme) `eski` anahtarıyla taşıma kullan.
- Arıza çıktığında kullanıcı genellikle ekran görüntüsü atar; kısa, net cevap ver.
