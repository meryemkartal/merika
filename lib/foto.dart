import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Seçilen fotoğrafı kaydeder ve veritabanında/ayarda saklanacak değeri döner.
/// Android: uygulama klasörüne kopyalar, dosya yolunu döner.
/// Web: dosya sistemi olmadığı için "data:" adresi (base64) döner.
Future<String> fotoKaydet(XFile x, String altKlasor) async {
  if (kIsWeb) {
    final b = await x.readAsBytes();
    return 'data:image/jpeg;base64,${base64Encode(b)}';
  }
  final belgeler = await getApplicationDocumentsDirectory();
  final klasor = Directory(p.join(belgeler.path, altKlasor));
  await klasor.create(recursive: true);
  final hedef = p.join(
    klasor.path,
    '${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  await File(x.path).copy(hedef);
  return hedef;
}

Future<void> fotoSil(String yol) async {
  if (kIsWeb || yol.startsWith('data:')) return;
  try {
    await File(yol).delete();
  } catch (_) {}
}

/// Kaydedilmiş fotoğrafı gösterir (dosya yolu ya da data adresi).
Widget fotoGoster(
  String yol, {
  double? width,
  double? height,
  BoxFit? fit,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  if (yol.startsWith('data:')) {
    return Image.memory(
      base64Decode(yol.substring(yol.indexOf(',') + 1)),
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: errorBuilder,
    );
  }
  return Image.file(
    File(yol),
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}

/// Henüz kaydedilmemiş, seçilen fotoğrafın önizlemesi.
Widget xFotoGoster(XFile x, {double? width, double? height, BoxFit? fit}) {
  if (kIsWeb) {
    return Image.network(x.path, width: width, height: height, fit: fit);
  }
  return Image.file(File(x.path), width: width, height: height, fit: fit);
}
