import 'package:flutter/material.dart';

/// Bir dersin hangi bölümde (TYT / AYT / YDT / AGS / ÖABT) olduğunu verir.
/// Bölümsüz sınavlarda (KPSS, ALES...) boş metin döner.
String bolumOf(String sinav, String ders) {
  if (ders.startsWith('TYT ')) return 'TYT';
  if (ders.startsWith('AYT ')) return 'AYT';
  if (ders.startsWith('YDT ')) return 'YDT';
  if (ders.startsWith('ÖABT: ')) return 'ÖABT';
  if (sinav.startsWith('ÖABT ')) return 'AGS';
  return '';
}

/// Bölüm başlığı varken ders adındaki ön eki ("TYT ", "ÖABT: ") atar.
String bolumsuzAd(String ders) {
  if (ders.startsWith('ÖABT: ')) return ders.substring(6);
  if (ders.startsWith('TYT ') ||
      ders.startsWith('AYT ') ||
      ders.startsWith('YDT ')) {
    return ders.substring(4);
  }
  return ders;
}

String bolumAciklama(String bolum) => switch (bolum) {
      'TYT' => 'Temel Yeterlilik Testi',
      'AYT' => 'Alan Yeterlilik Testi',
      'YDT' => 'Yabancı Dil Testi',
      'AGS' => 'Akademik Giriş Sınavı',
      'ÖABT' => 'Öğretmenlik Alan Bilgisi Testi',
      _ => '',
    };

Color bolumRenk(String bolum, ColorScheme tema) => switch (bolum) {
      'AGS' => const Color(0xFF3B7DE0),
      'ÖABT' => const Color(0xFF2E9E5B),
      'YDT' => const Color(0xFF0097A7),
      _ => tema.primary,
    };

/// Bölüm başlığı: renkli etiket + açıklama (+ isteğe bağlı sağda metin).
Widget bolumBasligi(
  BuildContext context,
  String bolum, {
  String? sag,
  EdgeInsets padding = const EdgeInsets.fromLTRB(20, 20, 20, 4),
}) {
  final tema = Theme.of(context);
  final renk = bolumRenk(bolum, tema.colorScheme);
  return Padding(
    padding: padding,
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: renk,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            bolum,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(bolumAciklama(bolum), style: tema.textTheme.bodySmall),
        ),
        if (sag != null) Text(sag, style: tema.textTheme.titleMedium),
      ],
    ),
  );
}
