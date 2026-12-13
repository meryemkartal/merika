import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'database.dart';

const _kagit = Color(0xFFFFFDF7);

String _tarihYaz(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  String iki(int n) => n.toString().padLeft(2, '0');
  return '${iki(d.day)}.${iki(d.month)}.${d.year} ${iki(d.hour)}:${iki(d.minute)}';
}

// ---------------------------------------------------------------- çizim modeli

class _Cizgi {
  _Cizgi(this.renk, this.kalinlik, this.nokta);

  final int renk;
  final double kalinlik; // sayfa genişliğine oran
  final List<Offset> nokta; // sayfa genişliğine oranlı konumlar

  Map<String, Object?> toJson() => {
        'r': renk,
        'k': kalinlik,
        'p': [
          for (final o in nokta) ...[
            double.parse(o.dx.toStringAsFixed(4)),
            double.parse(o.dy.toStringAsFixed(4)),
          ],
        ],
      };

  factory _Cizgi.fromJson(Map<String, dynamic> j) {
    final p = (j['p'] as List).cast<num>();
    return _Cizgi(
      j['r'] as int,
      (j['k'] as num).toDouble(),
      [
        for (var i = 0; i + 1 < p.length; i += 2)
          Offset(p[i].toDouble(), p[i + 1].toDouble()),
      ],
    );
  }
}

List<_Cizgi> _cizgileriOku(String icerik) {
  if (icerik.trim().isEmpty) return [];
  try {
    final m = json.decode(icerik) as Map<String, dynamic>;
    return [
      for (final s in (m['s'] as List))
        _Cizgi.fromJson(s as Map<String, dynamic>),
    ];
  } catch (_) {
    return [];
  }
}

int _sayfaAdediOku(String icerik) {
  if (icerik.trim().isEmpty) return 1;
  try {
    final m = json.decode(icerik) as Map<String, dynamic>;
    final n = m['n'];
    return n is num ? math.max(1, n.toInt()) : 1;
  } catch (_) {
    return 1;
  }
}

String _cizgileriYaz(List<_Cizgi> l, {int adet = 1}) => json.encode({
      's': [for (final c in l) c.toJson()],
      if (adet > 1) 'n': adet,
    });

void _cizgiCiz(Canvas canvas, double w, _Cizgi c) {
  final kalem = Paint()
    ..color = Color(c.renk)
    ..strokeWidth = math.max(1.0, c.kalinlik * w)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  final n = c.nokta.length;
  if (n == 0) return;
  if (n == 1) {
    canvas.drawCircle(
      Offset(c.nokta[0].dx * w, c.nokta[0].dy * w),
      kalem.strokeWidth / 2,
      kalem..style = PaintingStyle.fill,
    );
    return;
  }
  final yol = Path()..moveTo(c.nokta[0].dx * w, c.nokta[0].dy * w);
  if (n == 2) {
    yol.lineTo(c.nokta[1].dx * w, c.nokta[1].dy * w);
  } else {
    for (var i = 1; i < n - 1; i++) {
      final a = c.nokta[i];
      final b = c.nokta[i + 1];
      yol.quadraticBezierTo(
        a.dx * w,
        a.dy * w,
        (a.dx + b.dx) / 2 * w,
        (a.dy + b.dy) / 2 * w,
      );
    }
    yol.lineTo(c.nokta[n - 1].dx * w, c.nokta[n - 1].dy * w);
  }
  canvas.drawPath(yol, kalem);
}

/// Kalemli notu sayfa sayfa PNG dosyalarına çevirir (paylaşmak için).
Future<List<XFile>> _sayfaResimleri(
  List<_Cizgi> cizgiler,
  String stil,
  String ad, {
  int adet = 1,
}) async {
  if (cizgiler.isEmpty && adet <= 1) return [];
  const w = 1080.0;
  const h = w * _sayfaOrani;
  var enAlt = 0.0;
  for (final c in cizgiler) {
    for (final n in c.nokta) {
      if (n.dy > enAlt) enAlt = n.dy;
    }
  }
  final sayfaSayisi = math.max(adet, (enAlt / _sayfaOrani).floor() + 1);
  final dizin = kIsWeb ? null : await getTemporaryDirectory();
  var guvenli = ad.replaceAll(RegExp(r'[^A-Za-z0-9_\-]+'), '_');
  if (guvenli.isEmpty) guvenli = 'not';
  final dosyalar = <XFile>[];
  for (var i = 0; i < sayfaSayisi; i++) {
    final kayit = ui.PictureRecorder();
    final canvas = Canvas(kayit);
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = _kagit);
    canvas.clipRect(const Rect.fromLTWH(0, 0, w, h));
    canvas.translate(0, -(i * h));
    _desenCiz(
      canvas,
      Size(w, h * sayfaSayisi),
      stil,
      w * 0.07,
      0,
      const Color(0xFFC5D0E0),
      const Color(0xFFE57373),
    );
    for (final c in cizgiler) {
      _cizgiCiz(canvas, w, c);
    }
    final resim = await kayit.endRecording().toImage(w.round(), h.round());
    final veri = await resim.toByteData(format: ui.ImageByteFormat.png);
    resim.dispose();
    if (veri == null) continue;
    final bayt = veri.buffer.asUint8List();
    if (dizin == null) {
      dosyalar.add(XFile.fromData(
        bayt,
        mimeType: 'image/png',
        name: 'merika_${guvenli}_${i + 1}.png',
      ));
      continue;
    }
    final dosya = File('${dizin.path}/merika_${guvenli}_${i + 1}.png');
    await dosya.writeAsBytes(bayt);
    dosyalar.add(XFile(dosya.path, mimeType: 'image/png'));
  }
  return dosyalar;
}

/// Sayfa düzenleri: id, ad.
const _sayfaDuzenleri = <(String, String)>[
  ('duz', 'Düz'),
  ('cizgili', 'Çizgili'),
  ('kareli', 'Kareli'),
  ('noktali', 'Noktalı'),
  ('defter', 'Defter'),
];

void _desenCiz(
  Canvas canvas,
  Size size,
  String stil,
  double aralik,
  double ofset,
  Color renk,
  Color vurgu,
) {
  if (stil == 'duz' || aralik < 4) return;
  final cizgi = Paint()
    ..color = renk
    ..strokeWidth = 1;
  final yatay = stil == 'cizgili' || stil == 'defter' || stil == 'kareli';
  if (yatay) {
    for (var y = ofset + aralik; y < size.height; y += aralik) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), cizgi);
    }
  }
  if (stil == 'kareli') {
    for (var x = aralik; x < size.width; x += aralik) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), cizgi);
    }
  }
  if (stil == 'noktali') {
    final nokta = Paint()..color = renk;
    for (var y = ofset + aralik; y < size.height; y += aralik) {
      for (var x = aralik; x < size.width; x += aralik) {
        canvas.drawCircle(Offset(x, y), 1.4, nokta);
      }
    }
  }
  if (stil == 'defter') {
    canvas.drawLine(
      Offset(aralik * 2.4, 0),
      Offset(aralik * 2.4, size.height),
      Paint()
        ..color = vurgu
        ..strokeWidth = 1.5,
    );
  }
}

class _DesenPainter extends CustomPainter {
  _DesenPainter(this.stil, this.aralik, this.ofset, this.renk, this.vurgu);

  final String stil;
  final double aralik;
  final double ofset;
  final Color renk;
  final Color vurgu;

  @override
  void paint(Canvas canvas, Size size) =>
      _desenCiz(canvas, size, stil, aralik, ofset, renk, vurgu);

  @override
  bool shouldRepaint(covariant _DesenPainter eski) =>
      eski.stil != stil ||
      eski.aralik != aralik ||
      eski.renk != renk ||
      eski.vurgu != vurgu;
}

class _CizimPainter extends CustomPainter {
  _CizimPainter(
    this.cizgiler,
    this.yeni, {
    this.sayfaYuksekligi = 0,
    this.stil = 'duz',
    this.ofset = Offset.zero,
    this.icerik,
    this.numara = false,
  });

  final List<_Cizgi> cizgiler;
  final _Cizgi? yeni;
  final double sayfaYuksekligi; // piksel; 0 ise sayfa çizgisi çizilmez
  final String stil;
  final Offset ofset; // görünümün içerikteki sol-üst konumu
  final Size? icerik; // tüm içeriğin boyutu (yakınlaştırılmış); null: size
  final bool numara; // sayfa numaralarını çiz

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final alan = icerik ?? size;
    canvas.translate(-ofset.dx, -ofset.dy);
    _desenCiz(
      canvas,
      alan,
      stil,
      alan.width * 0.07,
      0,
      const Color(0xFFC5D0E0),
      const Color(0xFFE57373),
    );
    if (sayfaYuksekligi > 0) {
      final cizgi = Paint()
        ..color = const Color(0xFFD9D4C4)
        ..strokeWidth = 2;
      for (var y = sayfaYuksekligi; y < alan.height - 1; y += sayfaYuksekligi) {
        canvas.drawLine(Offset(0, y), Offset(alan.width, y), cizgi);
      }
      if (numara) {
        var k = 1;
        for (var y = 0.0; y < alan.height - 1; y += sayfaYuksekligi) {
          final tp = TextPainter(
            text: TextSpan(
              text: '$k',
              style: const TextStyle(fontSize: 11, color: Color(0xFFB5AFA0)),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(alan.width - tp.width - 10, y + 6));
          k++;
        }
      }
    }
    for (final c in cizgiler) {
      _cizgiCiz(canvas, alan.width, c);
    }
    if (yeni != null) _cizgiCiz(canvas, alan.width, yeni!);
  }

  @override
  bool shouldRepaint(covariant _CizimPainter eski) => true;
}

// ----------------------------------------------------------------- not listesi

class NotlarimSayfasi extends StatefulWidget {
  const NotlarimSayfasi({super.key});

  @override
  State<NotlarimSayfasi> createState() => _NotlarimSayfasiState();
}

class _NotlarimSayfasiState extends State<NotlarimSayfasi> {
  List<Map<String, Object?>>? _liste;
  Object? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      await AppDatabase.instance.hizliBosTemizle();
      final l = await AppDatabase.instance.hizliNotlariGetir();
      if (!mounted) return;
      setState(() {
        _liste = List.of(l);
        _hata = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _hata = e);
    }
  }

  Future<void> _ac(Map<String, Object?> n, {bool duzenle = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotDuzenleSayfasi(
          id: n['id'] as int,
          tur: n['tur'] as String,
          baslik: n['baslik'] as String,
          icerik: n['icerik'] as String,
          sayfa: (n['sayfa'] as String?) ?? 'duz',
          duzenleBasla: duzenle,
        ),
      ),
    );
    if (!mounted) return;
    _yukle();
  }

  Future<void> _yeni() async {
    final tur = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                'Not türü',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.keyboard_outlined),
              title: const Text('Yazılı not'),
              subtitle: const Text('Klavyeyle yaz'),
              onTap: () => Navigator.pop(ctx, 'yazi'),
            ),
            ListTile(
              leading: const Icon(Icons.draw_outlined),
              title: const Text('Kalemli not'),
              subtitle: const Text('Parmakla veya kalemle çiz, yaz'),
              onTap: () => Navigator.pop(ctx, 'kalem'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (tur == null || !mounted) return;
    final id = await AppDatabase.instance.hizliNotEkle(tur);
    if (!mounted) return;
    await _ac(
      {'id': id, 'tur': tur, 'baslik': '', 'icerik': '', 'sayfa': 'duz'},
      duzenle: true,
    );
  }

  Future<bool> _silOnay() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Not silinsin mi?'),
        content: const Text('Bu not kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    return onay == true;
  }

  Future<void> _paylas(Map<String, Object?> n) async {
    final mesaj = ScaffoldMessenger.of(context);
    try {
      final tur = n['tur'] as String;
      final baslik = (n['baslik'] as String).trim();
      final icerik = n['icerik'] as String;
      if (tur == 'kalem') {
        final dosyalar = await _sayfaResimleri(
          _cizgileriOku(icerik),
          (n['sayfa'] as String?) ?? 'duz',
          baslik,
          adet: _sayfaAdediOku(icerik),
        );
        if (dosyalar.isEmpty) {
          mesaj.showSnackBar(
            const SnackBar(content: Text('Paylaşılacak bir şey yok')),
          );
          return;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: dosyalar,
            subject: baslik.isEmpty ? null : baslik,
          ),
        );
      } else {
        final govde = icerik
            .split('\u000c')
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .join('\n\n');
        final metin = [if (baslik.isNotEmpty) baslik, if (govde.isNotEmpty) govde]
            .join('\n\n');
        if (metin.isEmpty) {
          mesaj.showSnackBar(
            const SnackBar(content: Text('Paylaşılacak bir şey yok')),
          );
          return;
        }
        await SharePlus.instance.share(
          ShareParams(text: metin, subject: baslik.isEmpty ? null : baslik),
        );
      }
    } catch (e) {
      mesaj.showSnackBar(SnackBar(content: Text('Paylaşılamadı: $e')));
    }
  }

  Future<void> _notMenusu(Map<String, Object?> n) async {
    final baslik = (n['baslik'] as String).trim();
    final ad = baslik.isNotEmpty
        ? baslik
        : (n['tur'] == 'kalem' ? 'Kalemli not' : 'Yazılı not');
    final secim = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                ad,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Paylaş'),
              onTap: () => Navigator.pop(ctx, 'paylas'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Sil', style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(ctx, 'sil'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (secim == null || !mounted) return;
    if (secim == 'sil') {
      if (!await _silOnay() || !mounted) return;
      await AppDatabase.instance.hizliNotSil(n['id'] as int);
      if (!mounted) return;
      setState(() => _liste?.removeWhere((x) => x['id'] == n['id']));
    } else {
      await _paylas(n);
    }
  }

  Widget _kart(Map<String, Object?> n) {
    final tema = Theme.of(context);
    final tur = n['tur'] as String;
    final baslik = (n['baslik'] as String).trim();
    final icerik = (n['icerik'] as String).replaceAll('\u000c', '\n');
    final tarih = _tarihYaz(n['guncelleme'] as String);

    String baslikMetni;
    String alt;
    if (tur == 'kalem') {
      baslikMetni = baslik.isEmpty ? 'Kalemli not' : baslik;
      alt = tarih;
    } else {
      final ilk = icerik.trim().split('\n').first;
      baslikMetni = baslik.isNotEmpty
          ? baslik
          : (ilk.isNotEmpty ? ilk : 'Başlıksız not');
      final onizleme = icerik.trim();
      alt = onizleme.isEmpty ? tarih : '$onizleme\n$tarih';
    }

    Widget sol;
    if (tur == 'kalem') {
      final cizgiler = _cizgileriOku(icerik);
      sol = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 56,
          height: 56,
          color: _kagit,
          child: CustomPaint(painter: _CizimPainter(cizgiler, null)),
        ),
      );
    } else {
      sol = Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: tema.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.notes,
          color: tema.colorScheme.onSecondaryContainer,
        ),
      );
    }

    return Dismissible(
      key: ValueKey(n['id']),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _silOnay(),
      onDismissed: (_) async {
        setState(() => _liste?.removeWhere((x) => x['id'] == n['id']));
        await AppDatabase.instance.hizliNotSil(n['id'] as int);
      },
      background: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        padding: const EdgeInsets.only(right: 24),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: ListTile(
          leading: sol,
          title: Text(
            baslikMetni,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            alt,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _ac(n),
          onLongPress: () => _notMenusu(n),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget govde;
    if (_hata != null) {
      govde = Center(child: Text('Hata: $_hata'));
    } else if (_liste == null) {
      govde = const Center(child: CircularProgressIndicator());
    } else if (_liste!.isEmpty) {
      govde = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              const Text(
                'Henüz notun yok.\nAklına gelen bir şeyi hemen yazabilirsin.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    } else {
      govde = ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 96),
        children: [for (final n in _liste!) _kart(n)],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notlarım')),
      body: govde,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _yeni,
        icon: const Icon(Icons.add),
        label: const Text('Yeni not'),
      ),
    );
  }
}

// --------------------------------------------------------------- not düzenleme

const _renkPaleti = <int>[
  0xFF212121, // siyah
  0xFF757575, // gri
  0xFF1E6FD9, // mavi
  0xFF29B6F6, // açık mavi
  0xFFD32F2F, // kırmızı
  0xFFEC407A, // pembe
  0xFFE8771E, // turuncu
  0xFFF9A825, // sarı
  0xFF2E9E5B, // yeşil
  0xFF1B5E20, // koyu yeşil
  0xFF7B4FD1, // mor
  0xFF6D4C41, // kahve
];

const _sayfaOrani = 1.4142; // A4: yükseklik / genişlik

enum _Arac { kalem, silgi, kaydir }

class NotDuzenleSayfasi extends StatefulWidget {
  const NotDuzenleSayfasi({
    super.key,
    required this.id,
    required this.tur,
    required this.baslik,
    required this.icerik,
    this.sayfa = 'duz',
    this.duzenleBasla = false,
  });

  final int id;
  final String tur;
  final String baslik;
  final String icerik;
  final String sayfa;
  final bool duzenleBasla;

  @override
  State<NotDuzenleSayfasi> createState() => _NotDuzenleSayfasiState();
}

class _NotDuzenleSayfasiState extends State<NotDuzenleSayfasi>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _baslik;
  // Yazılı not: her sayfanın kendi yazı alanı var.
  final List<TextEditingController> _sayfaMetinleri = [];
  final List<FocusNode> _sayfaOdaklari = [];
  Timer? _uzunBasma;
  Offset _basmaKonumu = Offset.zero;
  Timer? _zamanlayici;
  late bool _duzenle;
  late String _sayfa;

  // Yakınlaştırma ve kaydırma (kalemli not)
  double _olcek = 1;
  double _ox = 0; // görünümün içerikteki sol-üst konumu (piksel)
  double _oy = 0;
  double _vw = 1; // görünüm genişliği / yüksekliği
  double _vh = 1;
  double _tabanH = 1; // 1x ölçekte içerik yüksekliği
  final Map<int, Offset> _dokunuslar = {};
  bool _cokluParmak = false;
  double _oncekiMesafe = 0;
  Offset _oncekiOrta = Offset.zero;
  int? _kaydirPointer;
  VelocityTracker? _hizIzleyici;
  Ticker? _ticker;
  Offset _hiz = Offset.zero;
  Duration _sonTik = Duration.zero;

  // Kalemli not durumu
  List<_Cizgi> _cizgiler = [];
  final List<List<_Cizgi>> _geri = [];
  final List<List<_Cizgi>> _ileri = [];
  _Cizgi? _yeni;
  int? _aktif;
  bool _gecici = false; // kalemin silgi ucu
  _Arac _arac = _Arac.kalem;
  bool _sadeceKalem = false;
  int _renk = _renkPaleti[0];
  double _kalinlik = 0.006;
  List<_Cizgi>? _oncesi;
  bool _silindi = false;
  int _sayfaAdet = 1; // eklenen boş sayfalar dahil sayfa sayısı
  double _asiri = 0; // son sayfanın altına çekme miktarı
  bool _altaBasladi = false; // hareket zaten en altta mı başladı
  double _yaziAsiri = 0;
  final ScrollController _yaziKaydirici = ScrollController();
  Timer? _yaziBasma;
  Offset _yaziBasmaKonum = Offset.zero;
  bool _notSilindi = false;
  double? _konumKilidi; // sayfa silinince ekranın yerinde kalması için
  Timer? _kilitZamanlayici;

  bool get _kalemli => widget.tur == 'kalem';

  @override
  void initState() {
    super.initState();
    _duzenle = widget.duzenleBasla;
    _yaziKaydirici.addListener(_konumuKorusun);
    _sayfa = widget.sayfa;
    _baslik = TextEditingController(text: widget.baslik);
    if (_kalemli) {
      _cizgiler = _cizgileriOku(widget.icerik);
      _sayfaAdet = _sayfaAdediOku(widget.icerik);
    } else {
      final parcalar = widget.icerik.split('\u000c');
      for (final p in parcalar) {
        _sayfaEkle(p);
      }
    }
  }

  void _sayfaEkle(String metin) {
    _sayfaMetinleri.add(TextEditingController(text: metin));
    _sayfaOdaklari.add(FocusNode());
  }

  String _yaziIcerigi() {
    final l = [for (final c in _sayfaMetinleri) c.text];
    if (l.length == 1) return l.first;
    return l.join('\u000c');
  }

  @override
  void dispose() {
    _zamanlayici?.cancel();
    _yaziBasma?.cancel();
    _kilitZamanlayici?.cancel();
    _yaziKaydirici.dispose();
    _baslik.dispose();
    _uzunBasma?.cancel();
    for (final c in _sayfaMetinleri) {
      c.dispose();
    }
    for (final f in _sayfaOdaklari) {
      f.dispose();
    }
    _ticker?.dispose();
    super.dispose();
  }

  void _planla() {
    _zamanlayici?.cancel();
    _zamanlayici = Timer(const Duration(milliseconds: 500), _kaydet);
  }

  Future<void> _kaydet() async {
    _zamanlayici?.cancel();
    if (_notSilindi) return;
    final icerik = _kalemli
        ? _cizgileriYaz(_cizgiler, adet: _sayfaSayisi())
        : _yaziIcerigi();
    await AppDatabase.instance.hizliNotGuncelle(
      widget.id,
      _baslik.text.trim(),
      icerik,
      sayfa: _sayfa,
    );
  }

  Future<void> _sayfaSec() async {
    final secilen = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        final tema = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sayfa düzeni', style: tema.textTheme.titleMedium),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final d in _sayfaDuzenleri)
                      GestureDetector(
                        onTap: () => Navigator.pop(ctx, d.$1),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 84,
                              decoration: BoxDecoration(
                                color: _kagit,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _sayfa == d.$1
                                      ? tema.colorScheme.primary
                                      : tema.colorScheme.outlineVariant,
                                  width: _sayfa == d.$1 ? 3 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: CustomPaint(
                                  painter: _DesenPainter(
                                    d.$1,
                                    12,
                                    0,
                                    const Color(0xFFB5C2D6),
                                    const Color(0xFFE57373),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(d.$2, style: tema.textTheme.labelMedium),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (secilen == null || !mounted || secilen == _sayfa) return;
    setState(() => _sayfa = secilen);
    _planla();
  }

  void _duzenlemeyeGec() {
    setState(() => _duzenle = true);
    if (!_kalemli) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        var i = 0;
        for (var k = 0; k < _sayfaMetinleri.length; k++) {
          if (_sayfaMetinleri[k].text.trim().isNotEmpty) i = k;
        }
        final c = _sayfaMetinleri[i];
        c.selection = TextSelection.collapsed(offset: c.text.length);
        _sayfaOdaklari[i].requestFocus();
      });
    }
  }

  Future<void> _kaydetBas() async {
    FocusScope.of(context).unfocus();
    await _kaydet();
    if (!mounted) return;
    setState(() => _duzenle = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Kaydedildi'),
          duration: Duration(seconds: 1),
        ),
      );
  }

  // ---- çizim ----

  bool _cizebilir(PointerDeviceKind k) {
    if (!_duzenle) return false;
    if (_arac == _Arac.kaydir) return false;
    if (_sadeceKalem) {
      return k == PointerDeviceKind.stylus ||
          k == PointerDeviceKind.invertedStylus ||
          k == PointerDeviceKind.mouse;
    }
    return true;
  }

  double get _cw => _vw * _olcek; // yakınlaştırılmış içerik genişliği
  double get _ch => _tabanH * _olcek;
  double get _maxOx => math.max(0.0, _cw - _vw);
  double get _maxOy => math.max(0.0, _ch - _vh);

  void _sinirla() {
    _ox = math.max(0.0, math.min(_maxOx, _ox));
    _oy = math.max(0.0, math.min(_maxOy, _oy));
  }

  Offset _norm(Offset p) => Offset((p.dx + _ox) / _cw, (p.dy + _oy) / _cw);

  double _mesafe(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    var t = ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  void _sil(Offset p) {
    final once = _cizgiler.length;
    _cizgiler = [
      for (final c in _cizgiler)
        if (!_degiyor(c, p)) c,
    ];
    if (_cizgiler.length != once) {
      _silindi = true;
      setState(() {});
    }
  }

  bool _degiyor(_Cizgi c, Offset p) {
    final r = 0.025 / _olcek + c.kalinlik / 2;
    if (c.nokta.length == 1) return (p - c.nokta[0]).distance < r;
    for (var i = 0; i + 1 < c.nokta.length; i++) {
      if (_mesafe(p, c.nokta[i], c.nokta[i + 1]) < r) return true;
    }
    return false;
  }

  void _uzunBasmaIptal() {
    _uzunBasma?.cancel();
    _uzunBasma = null;
  }

  void _kalemSayfaSil(int k) {
    final h = _sayfaOrani;
    final toplam = _sayfaSayisi();
    if (toplam <= 1) return;
    var degisti = false;
    final yeni = <_Cizgi>[];
    for (final c in _cizgiler) {
      final p = (c.nokta.first.dy / h).floor();
      if (p == k) {
        degisti = true;
        continue;
      }
      if (p > k) {
        degisti = true;
        yeni.add(
          _Cizgi(
            c.renk,
            c.kalinlik,
            [for (final n in c.nokta) Offset(n.dx, n.dy - h)],
          ),
        );
      } else {
        yeni.add(c);
      }
    }
    // Önceki sayfadan silinen sayfaya taşan çizgi uçlarını kes; yoksa sayfa
    // sayısı düşmez ve son sayfaya inilemez.
    final sinir = (toplam - 1) * h;
    for (var i = 0; i < yeni.length; i++) {
      final c = yeni[i];
      if (c.nokta.any((n) => n.dy >= sinir)) {
        final kalan = [for (final n in c.nokta) if (n.dy < sinir) n];
        if (kalan.isEmpty) kalan.add(Offset(c.nokta.first.dx, sinir - 0.001));
        yeni[i] = _Cizgi(c.renk, c.kalinlik, kalan);
        degisti = true;
      }
    }
    if (degisti) {
      _geri.add(List.of(_cizgiler));
      _ileri.clear();
    }
    setState(() {
      _cizgiler = yeni;
      _sayfaAdet = toplam - 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(_sinirla);
    });
    _planla();
  }

  /// Son sayfanın altına yeterince çekilince yeni boş sayfa ekler.
  void _asiriBiriktir(double fazla) {
    // Sadece zaten en alttayken başlayan hareket sayfa ekler;
    // yukarıdan hızlıca kaydırıp alta çarpmak sayfa eklemez.
    if (!_duzenle || !_altaBasladi) return;
    if (fazla <= 0) {
      _asiri = 0;
      return;
    }
    _asiri += fazla;
    if (_asiri >= 120 && _sayfaSayisi() < 200) {
      _asiri = 0;
      _altaBasladi = false; // bir harekette en fazla bir sayfa
      HapticFeedback.lightImpact();
      setState(() => _sayfaAdet = _sayfaSayisi() + 1);
      _planla();
    }
  }

  Future<void> _uzunBasmaTetikle(Offset konum) async {
    _uzunBasma = null;
    if (_cokluParmak) return;
    // Basılan sayfa (1x ölçekte içerik yüksekliğine göre).
    final y = (konum.dy + _oy) / _cw; // genişliğe oranlı
    final k = (y / _sayfaOrani).floor();
    if (k < 0 || k >= _sayfaSayisi()) return;
    // Başlamış çizgiyi bırak, sayfa menüsünü aç.
    _yeni = null;
    _aktif = null;
    setState(() {});
    final tek = _sayfaSayisi() <= 1;
    if (!await _sayfaSilOnay(k + 1, tek: tek)) return;
    if (!mounted) return;
    if (tek) {
      await _notuSil();
      return;
    }
    _kalemSayfaSil(k);
  }

  void _cokluBaslat() {
    _uzunBasmaIptal();
    _cokluParmak = true;
    _kaydirPointer = null;
    _hizIzleyici = null;
    // Birinci parmağın başlattığı çizgiyi / silmeyi geri al.
    if (_arac == _Arac.silgi || _gecici) {
      if (_oncesi != null) _cizgiler = _oncesi!;
      _oncesi = null;
    }
    _yeni = null;
    _aktif = null;
    _gecici = false;
    _pinchSifirla();
    setState(() {});
  }

  void _pinchSifirla() {
    if (_dokunuslar.length < 2) return;
    final k = _dokunuslar.values.take(2).toList();
    _oncekiMesafe = (k[0] - k[1]).distance;
    _oncekiOrta = (k[0] + k[1]) / 2;
  }

  void _pinch() {
    final k = _dokunuslar.values.take(2).toList();
    final mesafe = (k[0] - k[1]).distance;
    final orta = (k[0] + k[1]) / 2;
    if (_oncekiMesafe < 1) {
      _oncekiMesafe = mesafe;
      _oncekiOrta = orta;
      return;
    }
    final eskiCw = _cw;
    final u = (_ox + _oncekiOrta.dx) / eskiCw;
    final v = (_oy + _oncekiOrta.dy) / eskiCw;
    // En alttayken parmakların ortası yukarı giderse sayfa ekleme sayacı işler
    // (parmaklar bitişikken mesafe titreşimi bundan etkilenmez).
    if (_oy >= _maxOy - 2) {
      _asiriBiriktir(_oncekiOrta.dy - orta.dy);
    }
    final yeniOlcek =
        math.max(1.0, math.min(5.0, _olcek * mesafe / _oncekiMesafe));
    setState(() {
      _olcek = yeniOlcek;
      _ox = u * _cw - orta.dx;
      _oy = v * _cw - orta.dy;
      _sinirla();
    });
    _oncekiMesafe = mesafe;
    _oncekiOrta = orta;
  }

  void _kaydir(Offset d) {
    _asiriBiriktir(_oy - d.dy - _maxOy);
    setState(() {
      _ox -= d.dx;
      _oy -= d.dy;
      _sinirla();
    });
  }

  void _flingBaslat(Offset v) {
    _hiz = v;
    _sonTik = Duration.zero;
    _ticker ??= createTicker(_tik);
    _ticker!.stop();
    _ticker!.start();
  }

  void _tik(Duration gecen) {
    final dt = (gecen - _sonTik).inMicroseconds / 1e6;
    _sonTik = gecen;
    if (dt <= 0) return;
    final onceX = _ox;
    final onceY = _oy;
    setState(() {
      _ox -= _hiz.dx * dt;
      _oy -= _hiz.dy * dt;
      _sinirla();
    });
    var vx = _hiz.dx;
    var vy = _hiz.dy;
    if (_ox == onceX) vx = 0;
    if (_oy == onceY) vy = 0;
    final surtunme = math.exp(-3.5 * dt);
    _hiz = Offset(vx * surtunme, vy * surtunme);
    if (_hiz.distance < 25) _ticker?.stop();
  }

  void _olcekSifirla() {
    setState(() {
      _oy = _oy / _olcek;
      _ox = 0;
      _olcek = 1;
      _sinirla();
    });
  }

  void _asagiGenel(PointerDownEvent e) {
    _ticker?.stop();
    _asiri = 0;
    _altaBasladi = _oy >= _maxOy - 2;
    if (e.kind == PointerDeviceKind.touch) {
      _dokunuslar[e.pointer] = e.localPosition;
      if (_dokunuslar.length >= 2) {
        _cokluBaslat();
        return;
      }
      _basmaKonumu = e.localPosition;
      final konum = e.localPosition;
      _uzunBasma?.cancel();
      _uzunBasma = Timer(
        const Duration(milliseconds: 550),
        () => _uzunBasmaTetikle(konum),
      );
    }
    if (_cokluParmak) return;
    if (!_cizebilir(e.kind)) {
      // Çizim yok: tek parmak/kalem sayfayı kaydırır.
      _kaydirPointer = e.pointer;
      _hizIzleyici = VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.localPosition);
      return;
    }
    _asagi(e);
  }

  void _hareketGenel(PointerMoveEvent e) {
    if (e.kind == PointerDeviceKind.touch &&
        _dokunuslar.containsKey(e.pointer)) {
      _dokunuslar[e.pointer] = e.localPosition;
      if (_uzunBasma != null &&
          (e.localPosition - _basmaKonumu).distance > 10) {
        _uzunBasmaIptal();
      }
      if (_cokluParmak) {
        if (_dokunuslar.length >= 2) {
          _pinch();
        } else {
          _kaydir(e.delta);
        }
        return;
      }
    }
    if (e.pointer == _kaydirPointer) {
      _hizIzleyici?.addPosition(e.timeStamp, e.localPosition);
      _kaydir(e.delta);
      return;
    }
    _hareket(e);
  }

  void _yukariGenel(PointerEvent e) {
    _uzunBasmaIptal();
    if (_dokunuslar.remove(e.pointer) != null) {
      if (_dokunuslar.isEmpty) {
        _cokluParmak = false;
      } else if (_cokluParmak && _dokunuslar.length >= 2) {
        _pinchSifirla();
      }
    }
    if (e.pointer == _kaydirPointer) {
      _kaydirPointer = null;
      final v = _hizIzleyici?.getVelocity().pixelsPerSecond ?? Offset.zero;
      _hizIzleyici = null;
      if (e is PointerUpEvent && v.distance > 200) _flingBaslat(v);
      return;
    }
    _yukari(e);
  }

  void _asagi(PointerDownEvent e) {
    if (_aktif != null) return;
    if (!_cizebilir(e.kind)) return;
    _aktif = e.pointer;
    _gecici = e.kind == PointerDeviceKind.invertedStylus;
    final p = _norm(e.localPosition);
    if (_arac == _Arac.silgi || _gecici) {
      _oncesi = List.of(_cizgiler);
      _silindi = false;
      _sil(p);
    } else {
      setState(() {
        _yeni = _Cizgi(_renk, _kalinlik / _olcek, [p]);
      });
    }
  }

  void _hareket(PointerMoveEvent e) {
    if (e.pointer != _aktif) return;
    final p = _norm(e.localPosition);
    if (_arac == _Arac.silgi || _gecici) {
      _sil(p);
      return;
    }
    final y = _yeni;
    if (y == null) return;
    if ((p - y.nokta.last).distance < 0.0015 / _olcek) return;
    setState(() => y.nokta.add(p));
  }

  void _yukari(PointerEvent e) {
    if (e.pointer != _aktif) return;
    _aktif = null;
    if (_arac == _Arac.silgi || _gecici) {
      if (_silindi && _oncesi != null) {
        _geri.add(_oncesi!);
        _ileri.clear();
        _planla();
      }
      _oncesi = null;
      _gecici = false;
      setState(() {});
      return;
    }
    final y = _yeni;
    if (y != null) {
      _geri.add(List.of(_cizgiler));
      _ileri.clear();
      setState(() {
        _cizgiler = [..._cizgiler, y];
        _yeni = null;
      });
      _planla();
    }
  }

  void _geriAl() {
    if (_geri.isEmpty) return;
    _ileri.add(List.of(_cizgiler));
    setState(() => _cizgiler = _geri.removeLast());
    _planla();
  }

  void _ileriAl() {
    if (_ileri.isEmpty) return;
    _geri.add(List.of(_cizgiler));
    setState(() => _cizgiler = _ileri.removeLast());
    _planla();
  }

  Future<void> _temizle() async {
    if (_cizgiler.isEmpty) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sayfa temizlensin mi?'),
        content: const Text('Çizdiğin her şey silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    _geri.add(List.of(_cizgiler));
    _ileri.clear();
    setState(() => _cizgiler = []);
    _planla();
  }

  /// Çizimin kapladığı sayfalar ile eklenen boş sayfaların büyüğü.
  int _sayfaSayisi() {
    var enAlt = 0.0;
    for (final c in [..._cizgiler, ?_yeni]) {
      for (final n in c.nokta) {
        if (n.dy > enAlt) enAlt = n.dy;
      }
    }
    final kullanilan = (enAlt / _sayfaOrani).floor() + 1;
    return math.max(_sayfaAdet, kullanilan);
  }

  // ---- arayüz ----

  Widget _aracDugme(
    IconData ikon,
    String ipucu,
    bool secili,
    VoidCallback? tikla,
  ) {
    return IconButton(
      icon: Icon(ikon),
      tooltip: ipucu,
      onPressed: tikla,
      style: secili
          ? IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            )
          : null,
    );
  }

  Future<void> _renkPaneli() async {
    setState(() => _arac = _Arac.kalem);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, yenile) {
          final tema = Theme.of(ctx);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Renk', style: tema.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final r in _renkPaleti)
                        GestureDetector(
                          onTap: () {
                            setState(() => _renk = r);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Color(r),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _renk == r
                                    ? tema.colorScheme.primary
                                    : tema.colorScheme.outlineVariant,
                                width: _renk == r ? 4 : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Kalınlık', style: tema.textTheme.titleMedium),
                  Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: _kalinlik,
                          min: 0.002,
                          max: 0.03,
                          onChanged: (v) {
                            setState(() => _kalinlik = v);
                            yenile(() {});
                          },
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: math.max(3.0, _kalinlik * 340),
                            height: math.max(3.0, _kalinlik * 340),
                            decoration: BoxDecoration(
                              color: Color(_renk),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _kalemAraclari() {
    final tema = Theme.of(context);
    return Material(
      elevation: 3,
      color: tema.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _aracDugme(Icons.edit, 'Kalem', _arac == _Arac.kalem,
                  () => setState(() => _arac = _Arac.kalem)),
              _aracDugme(Icons.auto_fix_normal, 'Silgi', _arac == _Arac.silgi,
                  () => setState(() => _arac = _Arac.silgi)),
              _aracDugme(Icons.pan_tool_alt_outlined, 'Kaydır',
                  _arac == _Arac.kaydir,
                  () => setState(() => _arac = _Arac.kaydir)),
              InkResponse(
                onTap: _renkPaneli,
                radius: 24,
                child: Tooltip(
                  message: 'Renk ve kalınlık',
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(_renk),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: tema.colorScheme.outline,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              _aracDugme(Icons.undo, 'Geri al', false,
                  _geri.isEmpty ? null : _geriAl),
              _aracDugme(Icons.redo, 'İleri al', false,
                  _ileri.isEmpty ? null : _ileriAl),
              PopupMenuButton<String>(
                tooltip: 'Diğer',
                onSelected: (v) {
                  if (v == 'temizle') _temizle();
                  if (v == 'sadece') {
                    setState(() => _sadeceKalem = !_sadeceKalem);
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem<String>(
                    value: 'sadece',
                    checked: _sadeceKalem,
                    child: const Text('Sadece kalemle çiz\n(parmak kaydırır)'),
                  ),
                  const PopupMenuItem<String>(
                    value: 'temizle',
                    child: Text('Sayfayı temizle'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kalemGovdesi() {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: _kagit,
                child: LayoutBuilder(
                  builder: (context, c) {
                    _vw = math.max(1.0, c.maxWidth);
                    _vh = math.max(1.0, c.maxHeight);
                    final sayfaH1 = _vw * _sayfaOrani;
                    _tabanH = math.max(_vh, _sayfaSayisi() * sayfaH1);
                    final ox = math.max(0.0, math.min(_maxOx, _ox));
                    final oy = math.max(0.0, math.min(_maxOy, _oy));
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: _asagiGenel,
                            onPointerMove: _hareketGenel,
                            onPointerUp: _yukariGenel,
                            onPointerCancel: _yukariGenel,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _CizimPainter(
                                  _cizgiler,
                                  _yeni,
                                  sayfaYuksekligi: sayfaH1 * _olcek,
                                  stil: _sayfa,
                                  ofset: Offset(ox, oy),
                                  icerik: Size(_cw, _ch),
                                  numara: _sayfaSayisi() > 1,
                                ),
                                size: Size.infinite,
                              ),
                            ),
                          ),
                        ),
                        if (_olcek > 1.01)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: ActionChip(
                              avatar: const Icon(Icons.zoom_out_map, size: 18),
                              label: Text(
                                '×${_olcek.toStringAsFixed(1).replaceAll('.', ',')} · Sıfırla',
                              ),
                              onPressed: _olcekSifirla,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (_duzenle) _kalemAraclari(),
      ],
    );
  }

  /// Notun tek sayfası silinirse notun kendisi silinir ve listeye dönülür.
  Future<void> _notuSil() async {
    _notSilindi = true;
    _zamanlayici?.cancel();
    FocusScope.of(context).unfocus();
    await AppDatabase.instance.hizliNotSil(widget.id);
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<bool> _sayfaSilOnay(int numara, {bool tek = false}) async {
    final secim = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                'Sayfa $numara',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(
                tek ? 'Notu sil' : 'Sayfayı sil',
                style: const TextStyle(color: Colors.red),
              ),
              onTap: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (secim != true || !mounted) return false;
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tek ? 'Not silinsin mi?' : 'Sayfa $numara silinsin mi?'),
        content: Text(
          tek
              ? 'Bu notun tek sayfası var. Silersen not tamamen silinir.'
              : 'Bu sayfadaki her şey silinir, alttaki sayfalar yukarı kayar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    return onay == true;
  }

  /// Her sayfa (boş olanlar dahil) silme menüsü açabilir.
  bool _silinebilir(int k) => true;

  void _konumuKorusun() {
    final hedef = _konumKilidi;
    if (hedef == null || !_yaziKaydirici.hasClients) return;
    final p = _yaziKaydirici.position;
    final t = hedef.clamp(0.0, p.maxScrollExtent);
    if ((p.pixels - t).abs() > 1) p.jumpTo(t);
  }

  Future<void> _yaziSayfasiSil(int k) async {
    // Odak bir yazı alanında kalırsa, menü kapanınca kaydırmayı başa çeker.
    FocusManager.instance.primaryFocus?.unfocus();
    final tek = _sayfaMetinleri.length == 1;
    if (!await _sayfaSilOnay(k + 1, tek: tek)) return;
    if (!mounted) return;
    if (tek) {
      await _notuSil();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final eski = _yaziKaydirici.hasClients ? _yaziKaydirici.offset : 0.0;
    // Kısa süre konumu kilitle: odak/menü kapanışı kaydırmayı oynatamasın.
    _konumKilidi = eski;
    _kilitZamanlayici?.cancel();
    _kilitZamanlayici = Timer(const Duration(milliseconds: 900), () {
      _konumKilidi = null;
    });
    setState(() {
      final c = _sayfaMetinleri.removeAt(k);
      final f = _sayfaOdaklari.removeAt(k);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        c.dispose();
        f.dispose();
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _konumuKorusun());
    _planla();
  }

  /// Yazı alanı basılı tutmayı kendi aldığı için dokunuşu doğrudan dinleriz.
  void _yaziBasmaBaslat(PointerDownEvent e, int k) {
    _yaziBasma?.cancel();
    _yaziBasmaKonum = e.localPosition;
    _yaziBasma = Timer(const Duration(milliseconds: 550), () {
      _yaziBasma = null;
      if (!mounted || k >= _sayfaMetinleri.length) return;
      final c = _sayfaMetinleri[k];
      c.selection = TextSelection.collapsed(
        offset: c.selection.isValid ? c.selection.baseOffset : 0,
      );
      FocusScope.of(context).unfocus();
      _yaziSayfasiSil(k);
    });
  }

  void _yaziBasmaHareket(PointerMoveEvent e) {
    if (_yaziBasma != null &&
        (e.localPosition - _yaziBasmaKonum).distance > 10) {
      _yaziBasma?.cancel();
      _yaziBasma = null;
    }
  }

  void _yaziBasmaIptal(PointerEvent e) {
    _yaziBasma?.cancel();
    _yaziBasma = null;
  }

  Widget _yaziGovdesi() {
    const satir = 30.0;
    const yaziBoyu = 17.0;
    final tema = Theme.of(context);
    final solBosluk = _sayfa == 'defter' ? satir * 2.4 + 10 : 16.0;

    final gorunen = _sayfaMetinleri.length;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, c) {
          final sayfaMin = c.maxWidth * _sayfaOrani;
          return NotificationListener<ScrollNotification>(
            onNotification: _yaziKaydirma,
            child: SingleChildScrollView(
            controller: _yaziKaydirici,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = 0; k < gorunen; k++) ...[
                  if (k > 0)
                    Container(
                      height: 2,
                      color: tema.colorScheme.outlineVariant,
                    ),
                  Stack(
                    key: ObjectKey(_sayfaMetinleri[k]),
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(minHeight: sayfaMin),
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (e) => _yaziBasmaBaslat(e, k),
                          onPointerMove: _yaziBasmaHareket,
                          onPointerUp: _yaziBasmaIptal,
                          onPointerCancel: _yaziBasmaIptal,
                          child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (_duzenle) _sayfaOdaklari[k].requestFocus();
                          },
                          child: CustomPaint(
                            painter: _DesenPainter(
                              _sayfa,
                              satir,
                              3,
                              tema.colorScheme.onSurface
                                  .withValues(alpha: 0.13),
                              Colors.red.withValues(alpha: 0.45),
                            ),
                            child: Padding(
                              padding:
                                  EdgeInsets.fromLTRB(solBosluk, 8, 16, 24),
                              child: TextField(
                                controller: _sayfaMetinleri[k],
                                focusNode: _sayfaOdaklari[k],
                                readOnly: !_duzenle,
                                showCursor: _duzenle,
                                autofocus: widget.duzenleBasla && k == 0,
                                maxLines: null,
                                minLines: 1,
                                keyboardType: TextInputType.multiline,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                onChanged: (_) => _planla(),
                                style: const TextStyle(
                                  fontSize: yaziBoyu,
                                  height: satir / yaziBoyu,
                                ),
                                strutStyle: const StrutStyle(
                                  fontSize: yaziBoyu,
                                  height: satir / yaziBoyu,
                                  forceStrutHeight: true,
                                ),
                                decoration: InputDecoration.collapsed(
                                  hintText: k == 0 ? 'Notunu yaz...' : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ),
                      ),
                      Positioned(
                          top: 4,
                          right: 6,
                          child: _silinebilir(k)
                              ? InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _yaziSayfasiSil(k),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${k + 1}',
                                          style: tema.textTheme.labelSmall
                                              ?.copyWith(
                                            color: tema.colorScheme.outline,
                                          ),
                                        ),
                                        Icon(
                                          Icons.more_vert,
                                          size: 14,
                                          color: tema.colorScheme.outline,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(
                                    '${k + 1}',
                                    style:
                                        tema.textTheme.labelSmall?.copyWith(
                                      color: tema.colorScheme.outline,
                                    ),
                                  ),
                                ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          );
        },
      ),
    );
  }

  /// Yazılı notta son sayfanın altına çekince yeni sayfa ekler.
  bool _yaziKaydirma(ScrollNotification n) {
    if (n is ScrollStartNotification || n is ScrollEndNotification) {
      _yaziAsiri = 0;
    } else if (n is OverscrollNotification) {
      if (_duzenle && n.overscroll > 0 && n.dragDetails != null) {
        _yaziAsiri += n.overscroll;
        if (_yaziAsiri >= 60 && _sayfaMetinleri.length < 200) {
          _yaziAsiri = 0;
          HapticFeedback.lightImpact();
          setState(() => _sayfaEkle(''));
          _planla();
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _kaydet();
        if (!context.mounted) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _baslik,
            readOnly: !_duzenle,
            showCursor: _duzenle,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _planla(),
            style: Theme.of(context).textTheme.titleLarge,
            decoration: const InputDecoration.collapsed(hintText: 'Başlık'),
          ),
          actions: [
            IconButton(
              onPressed: _sayfaSec,
              icon: const Icon(Icons.grid_on_outlined),
              tooltip: 'Sayfa düzeni',
            ),
            if (_duzenle)
              TextButton.icon(
                onPressed: _kaydetBas,
                icon: const Icon(Icons.check),
                label: const Text('Kaydet'),
              )
            else
              IconButton(
                onPressed: _duzenlemeyeGec,
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Düzenle',
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: _kalemli ? _kalemGovdesi() : _yaziGovdesi(),
      ),
    );
  }
}
