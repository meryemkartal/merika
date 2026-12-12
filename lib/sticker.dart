import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<String, IconData> _ikonlar = {
  // Hayvanlar
  'cat': PhosphorIconsFill.cat,
  'dog': PhosphorIconsFill.dog,
  'bird': PhosphorIconsFill.bird,
  'fish': PhosphorIconsFill.fish,
  'fishSimple': PhosphorIconsFill.fishSimple,
  'butterfly': PhosphorIconsFill.butterfly,
  'horse': PhosphorIconsFill.horse,
  'cow': PhosphorIconsFill.cow,
  'rabbit': PhosphorIconsFill.rabbit,
  'bug': PhosphorIconsFill.bug,
  'bugBeetle': PhosphorIconsFill.bugBeetle,
  'shrimp': PhosphorIconsFill.shrimp,
  'bone': PhosphorIconsFill.bone,
  'pawPrint': PhosphorIconsFill.pawPrint,
  'feather': PhosphorIconsFill.feather,
  'egg': PhosphorIconsFill.egg,
  // Okul
  'book': PhosphorIconsFill.book,
  'bookOpen': PhosphorIconsFill.bookOpen,
  'books': PhosphorIconsFill.books,
  'pencil': PhosphorIconsFill.pencil,
  'graduationCap': PhosphorIconsFill.graduationCap,
  'backpack': PhosphorIconsFill.backpack,
  'calculator': PhosphorIconsFill.calculator,
  'flask': PhosphorIconsFill.flask,
  'microscope': PhosphorIconsFill.microscope,
  'atom': PhosphorIconsFill.atom,
  'ruler': PhosphorIconsFill.ruler,
  'notebook': PhosphorIconsFill.notebook,
  'exam': PhosphorIconsFill.exam,
  'student': PhosphorIconsFill.student,
  'chalkboard': PhosphorIconsFill.chalkboard,
  'highlighter': PhosphorIconsFill.highlighter,
  'scissors': PhosphorIconsFill.scissors,
  'paperclip': PhosphorIconsFill.paperclip,
  'globe': PhosphorIconsFill.globe,
  'alarm': PhosphorIconsFill.alarm,
  // Doğa
  'flower': PhosphorIconsFill.flower,
  'leaf': PhosphorIconsFill.leaf,
  'tree': PhosphorIconsFill.tree,
  'plant': PhosphorIconsFill.plant,
  'cactus': PhosphorIconsFill.cactus,
  'sun': PhosphorIconsFill.sun,
  'moon': PhosphorIconsFill.moon,
  'cloud': PhosphorIconsFill.cloud,
  'rainbow': PhosphorIconsFill.rainbow,
  'drop': PhosphorIconsFill.drop,
  'mountains': PhosphorIconsFill.mountains,
  'planet': PhosphorIconsFill.planet,
  'lightning': PhosphorIconsFill.lightning,
  'fire': PhosphorIconsFill.fire,
  // Eğlence
  'star': PhosphorIconsFill.star,
  'heart': PhosphorIconsFill.heart,
  'sparkle': PhosphorIconsFill.sparkle,
  'rocket': PhosphorIconsFill.rocket,
  'trophy': PhosphorIconsFill.trophy,
  'medal': PhosphorIconsFill.medal,
  'crown': PhosphorIconsFill.crown,
  'target': PhosphorIconsFill.target,
  'lightbulb': PhosphorIconsFill.lightbulb,
  'smiley': PhosphorIconsFill.smiley,
  'coffee': PhosphorIconsFill.coffee,
  'ghost': PhosphorIconsFill.ghost,
  'gift': PhosphorIconsFill.gift,
  'balloon': PhosphorIconsFill.balloon,
  'cake': PhosphorIconsFill.cake,
  'pizza': PhosphorIconsFill.pizza,
  'musicNote': PhosphorIconsFill.musicNote,
  'headphones': PhosphorIconsFill.headphones,
  'puzzlePiece': PhosphorIconsFill.puzzlePiece,
  'palette': PhosphorIconsFill.palette,
};

const _paketler = <(String, List<String>)>[
  (
    'Hayvanlar',
    [
      'cat', 'dog', 'bird', 'fish', 'fishSimple', 'butterfly', 'horse', 'cow',
      'rabbit', 'bug', 'bugBeetle', 'shrimp', 'bone', 'pawPrint', 'feather',
      'egg',
    ],
  ),
  (
    'Okul',
    [
      'book', 'bookOpen', 'books', 'pencil', 'graduationCap', 'backpack',
      'calculator', 'flask', 'microscope', 'atom', 'ruler', 'notebook', 'exam',
      'student', 'chalkboard', 'highlighter', 'scissors', 'paperclip', 'globe',
      'alarm',
    ],
  ),
  (
    'Doğa',
    [
      'flower', 'leaf', 'tree', 'plant', 'cactus', 'sun', 'moon', 'cloud',
      'rainbow', 'drop', 'mountains', 'planet', 'lightning', 'fire',
    ],
  ),
  (
    'Eğlence',
    [
      'star', 'heart', 'sparkle', 'rocket', 'trophy', 'medal', 'crown',
      'target', 'lightbulb', 'smiley', 'coffee', 'ghost', 'gift', 'balloon',
      'cake', 'pizza', 'musicNote', 'headphones', 'puzzlePiece', 'palette',
    ],
  ),
];

class Sticker {
  Sticker({
    required this.id,
    required this.tur,
    required this.icerik,
    required this.fx,
    required this.fy,
  });

  final String id;
  final String tur; // 'ikon', 'foto' (eski sürümden: 'emoji')
  final String icerik; // ikon adı, dosya yolu ya da emoji metni
  double fx; // 0..1, yatay konum
  double fy; // 0..1, dikey konum

  Map<String, Object?> toJson() => {
        'id': id,
        'tur': tur,
        'icerik': icerik,
        'fx': fx,
        'fy': fy,
      };

  factory Sticker.fromJson(Map<String, dynamic> j) => Sticker(
        id: j['id'] as String,
        tur: j['tur'] as String,
        icerik: j['icerik'] as String,
        fx: (j['fx'] as num).toDouble(),
        fy: (j['fy'] as num).toDouble(),
      );
}

class StickerDeposu extends ChangeNotifier {
  StickerDeposu._();
  static final StickerDeposu instance = StickerDeposu._();

  final List<Sticker> liste = [];
  double boyut = 30;
  bool duzenle = false;
  Size alan = Size.zero; // sticker katmanının boyutu (katman yazar)
  final _rnd = math.Random();

  static const double _bosluk = 2;

  Offset _piksel(double fx, double fy) {
    final w = alan.width - boyut - 8;
    final h = alan.height - boyut - 8;
    return Offset(4 + fx * w, 4 + fy * h);
  }

  bool _carpisir(String haric, double fx, double fy) {
    final p = _piksel(fx, fy);
    final lim = boyut + _bosluk;
    for (final o in liste) {
      if (o.id == haric) continue;
      final q = _piksel(o.fx, o.fy);
      if ((p.dx - q.dx).abs() < lim && (p.dy - q.dy).abs() < lim) {
        return true;
      }
    }
    return false;
  }

  /// İstenen konum başka sticker'la çakışıyorsa, aynı kenar boyunca en yakın
  /// boş konumu verir. Hiç yer yoksa null döner.
  (double, double)? bosYer(String haric, double fx, double fy) {
    if (alan == Size.zero) return (fx, fy);
    if (!_carpisir(haric, fx, fy)) return (fx, fy);

    final w = alan.width - boyut - 8;
    final h = alan.height - boyut - 8;
    final yatayKenar = fx == 0 || fx == 1; // sol/sağ kenarda: dikey kay
    final dikeyKenar = fy == 0 || fy == 1; // üst/alt kenarda: yatay kay
    const adim = 4.0;
    final enCok = (math.max(w, h) / adim).ceil();

    for (var k = 1; k <= enCok; k++) {
      final d = k * adim;
      final adaylar = <(double, double)>[];
      if (yatayKenar) {
        adaylar.add((fx, fy + d / h));
        adaylar.add((fx, fy - d / h));
      }
      if (dikeyKenar) {
        adaylar.add((fx + d / w, fy));
        adaylar.add((fx - d / w, fy));
      }
      for (final a in adaylar) {
        if (a.$1 < 0 || a.$1 > 1 || a.$2 < 0 || a.$2 > 1) continue;
        if (!_carpisir(haric, a.$1, a.$2)) return a;
      }
    }
    return null;
  }

  Future<void> yukle() async {
    final prefs = await SharedPreferences.getInstance();
    var kayitliBoyut = prefs.getDouble('sticker_boyut') ?? 30;
    // Eski boyutları yeni (daha küçük) boyutlara çevir.
    if (kayitliBoyut == 28) kayitliBoyut = 22;
    if (kayitliBoyut == 36) kayitliBoyut = 30;
    if (kayitliBoyut == 48) kayitliBoyut = 40;
    boyut = kayitliBoyut;
    final metin = prefs.getString('stickerlar');
    if (metin != null) {
      try {
        final List ham = json.decode(metin) as List;
        liste
          ..clear()
          ..addAll(
            ham.map((e) => Sticker.fromJson(e as Map<String, dynamic>)),
          );
      } catch (_) {
        liste.clear();
      }
    }
    notifyListeners();
  }

  Future<void> _kaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'stickerlar',
      json.encode(liste.map((s) => s.toJson()).toList()),
    );
    await prefs.setDouble('sticker_boyut', boyut);
  }

  Sticker _yeni(String tur, String icerik) {
    var fx = _rnd.nextBool() ? 0.0 : 1.0;
    var fy = 0.15 + _rnd.nextDouble() * 0.7;
    final yer = bosYer('', fx, fy) ?? bosYer('', 1 - fx, fy);
    if (yer != null) {
      fx = yer.$1;
      fy = yer.$2;
    }
    return Sticker(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      tur: tur,
      icerik: icerik,
      fx: fx,
      fy: fy,
    );
  }

  Future<void> ikonEkle(String ad) async {
    liste.add(_yeni('ikon', ad));
    notifyListeners();
    await _kaydet();
  }

  Future<bool> fotoEkle() async {
    final dosya = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 512,
      maxHeight: 512,
    );
    if (dosya == null) return false;

    final belgeler = await getApplicationDocumentsDirectory();
    final klasor = Directory('${belgeler.path}/stickers');
    if (!await klasor.exists()) {
      await klasor.create(recursive: true);
    }
    final hedef =
        '${klasor.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(dosya.path).copy(hedef);

    liste.add(_yeni('foto', hedef));
    notifyListeners();
    await _kaydet();
    return true;
  }

  Future<void> konumla(String id, double fx, double fy) async {
    final i = liste.indexWhere((s) => s.id == id);
    if (i < 0) return;
    liste[i]
      ..fx = fx
      ..fy = fy;
    notifyListeners();
    await _kaydet();
  }

  Future<void> sil(String id) async {
    final i = liste.indexWhere((s) => s.id == id);
    if (i < 0) return;
    final s = liste.removeAt(i);
    if (s.tur == 'foto') {
      try {
        await File(s.icerik).delete();
      } catch (_) {}
    }
    notifyListeners();
    await _kaydet();
  }

  Future<void> hepsiniSil() async {
    for (final s in List<Sticker>.from(liste)) {
      if (s.tur == 'foto') {
        try {
          await File(s.icerik).delete();
        } catch (_) {}
      }
    }
    liste.clear();
    duzenle = false;
    notifyListeners();
    await _kaydet();
  }

  Future<void> boyutSec(double b) async {
    boyut = b;
    notifyListeners();
    await _kaydet();
  }

  void duzenleBaslat() {
    duzenle = true;
    notifyListeners();
  }

  void duzenleBitir() {
    duzenle = false;
    notifyListeners();
  }
}

/// Tüm sayfaların üstünde duran sticker katmanı.
class StickerKatmani extends StatelessWidget {
  const StickerKatmani({super.key});

  @override
  Widget build(BuildContext context) {
    final depo = StickerDeposu.instance;
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        if (depo.liste.isEmpty && !depo.duzenle) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, c) {
            final alan = Size(c.maxWidth, c.maxHeight);
            depo.alan = alan;
            return Stack(
              children: [
                // Düzenleme sırasında alttaki sayfa hiçbir dokunuşu almasın:
                // sayfa kaymaz, sticker'lar her kenara bırakılabilir.
                if (depo.duzenle)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragStart: (_) {},
                      onVerticalDragUpdate: (_) {},
                      onHorizontalDragStart: (_) {},
                      onHorizontalDragUpdate: (_) {},
                      onTap: () {},
                      child: const AbsorbPointer(child: SizedBox.expand()),
                    ),
                  ),
                for (final s in depo.liste)
                  _StickerOgesi(key: ValueKey(s.id), sticker: s, alan: alan),
                if (depo.duzenle)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: FilledButton.icon(
                        onPressed: depo.duzenleBitir,
                        icon: const Icon(Icons.check),
                        label: const Text('Bitti'),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _StickerOgesi extends StatefulWidget {
  const _StickerOgesi({super.key, required this.sticker, required this.alan});

  final Sticker sticker;
  final Size alan;

  @override
  State<_StickerOgesi> createState() => _StickerOgesiState();
}

class _StickerOgesiState extends State<_StickerOgesi> {
  late double _fx;
  late double _fy;
  bool _suruklenir = false;

  @override
  void initState() {
    super.initState();
    _fx = widget.sticker.fx;
    _fy = widget.sticker.fy;
  }

  @override
  void didUpdateWidget(covariant _StickerOgesi eski) {
    super.didUpdateWidget(eski);
    if (!_suruklenir) {
      _fx = widget.sticker.fx;
      _fy = widget.sticker.fy;
    }
  }

  void _birak() {
    var fx = _fx;
    var fy = _fy;
    final dl = fx;
    final dr = 1 - fx;
    final dt = fy;
    final db = 1 - fy;
    final en = math.min(math.min(dl, dr), math.min(dt, db));

    // Yalnızca en yakın kenara yapış; diğer eksen serbest kalır,
    // böylece köşelere yakın konumlar da seçilebilir.
    if (en == dl) {
      fx = 0;
    } else if (en == dr) {
      fx = 1;
    } else if (en == dt) {
      fy = 0;
    } else {
      fy = 1;
    }

    // Başka bir sticker'la çakışıyorsa en yakın boş yere kaydır.
    final yer = StickerDeposu.instance.bosYer(widget.sticker.id, fx, fy);
    if (yer == null) {
      fx = widget.sticker.fx; // yer yok: eski konuma dön
      fy = widget.sticker.fy;
    } else {
      fx = yer.$1;
      fy = yer.$2;
    }

    setState(() {
      _suruklenir = false;
      _fx = fx;
      _fy = fy;
    });
    StickerDeposu.instance.konumla(widget.sticker.id, fx, fy);
  }

  Widget _icerik(double s) {
    final st = widget.sticker;
    final renk = Theme.of(context).colorScheme.primary;

    if (st.tur == 'ikon') {
      return Center(
        child: Icon(
          _ikonlar[st.icerik] ?? Icons.help_outline,
          size: s * 0.9,
          color: renk,
          shadows: const [Shadow(color: Colors.black26, blurRadius: 4)],
        ),
      );
    }
    if (st.tur == 'emoji') {
      return Center(
        child: Text(st.icerik, style: TextStyle(fontSize: s * 0.8)),
      );
    }
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
      child: ClipOval(
        child: Image.file(
          File(st.icerik),
          fit: BoxFit.cover,
          width: s,
          height: s,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final depo = StickerDeposu.instance;
    final s = depo.boyut;
    final w = widget.alan.width - s - 8;
    final h = widget.alan.height - s - 8;
    final duzenle = depo.duzenle;

    return AnimatedPositioned(
      duration: _suruklenir ? Duration.zero : const Duration(milliseconds: 200),
      left: 4 + _fx * w,
      top: 4 + _fy * h,
      child: IgnorePointer(
        ignoring: !duzenle,
        child: GestureDetector(
          onPanStart: (_) => setState(() => _suruklenir = true),
          onPanUpdate: (d) {
            setState(() {
              _fx = (_fx + d.delta.dx / w).clamp(0.0, 1.0);
              _fy = (_fy + d.delta.dy / h).clamp(0.0, 1.0);
            });
          },
          onPanEnd: (_) => _birak(),
          child: SizedBox(
            width: s,
            height: s,
            child: Stack(
              children: [
                Positioned.fill(child: _icerik(s)),
                if (duzenle)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => depo.sil(widget.sticker.id),
                      child: const CircleAvatar(
                        radius: 10,
                        backgroundColor: Colors.red,
                        child: Icon(Icons.close, size: 13, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StickerSheet extends StatefulWidget {
  const StickerSheet({super.key});

  @override
  State<StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<StickerSheet> {
  int _paket = 0;

  Future<void> _hepsiniSilOnay() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Tüm sticker'lar silinsin mi?"),
        content: const Text('Bu işlem geri alınamaz.'),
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
    if (onay == true) {
      await StickerDeposu.instance.hepsiniSil();
    }
  }

  @override
  Widget build(BuildContext context) {
    final depo = StickerDeposu.instance;
    final tema = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Sticker'lar", style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  for (var i = 0; i < _paketler.length; i++)
                    ButtonSegment(value: i, label: Text(_paketler[i].$1)),
                ],
                selected: {_paket},
                onSelectionChanged: (s) => setState(() => _paket = s.first),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (final ad in _paketler[_paket].$2)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => depo.ikonEkle(ad),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        _ikonlar[ad] ?? Icons.help_outline,
                        size: 32,
                        color: tema.colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await depo.fotoEkle();
              },
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden fotoğraf ekle'),
            ),
            const SizedBox(height: 20),
            Text('Boyut', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 22.0, label: Text('Küçük')),
                  ButtonSegment(value: 30.0, label: Text('Orta')),
                  ButtonSegment(value: 40.0, label: Text('Büyük')),
                ],
                selected: {depo.boyut},
                onSelectionChanged: (s) {
                  depo.boyutSec(s.first);
                  setState(() {});
                },
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      depo.duzenleBaslat();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.open_with),
                    label: const Text('Konumlandır'),
                  ),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: _hepsiniSilOnay,
                  child: const Text('Hepsini sil'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}