import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'bolum.dart';
import 'database.dart';

enum _Filtre { cozulmedi, cozuldu, hepsi }

String _tarihYaz(String t) {
  final a = t.split('-');
  if (a.length != 3) return t;
  return '${a[2]}.${a[1]}.${a[0]}';
}

class DefterSayfasi extends StatefulWidget {
  const DefterSayfasi({super.key, required this.sinav});

  final String sinav;

  @override
  State<DefterSayfasi> createState() => _DefterSayfasiState();
}

class _DefterSayfasiState extends State<DefterSayfasi> {
  final _sayfaKontrol = PageController();
  List<Map<String, Object?>>? _notlar;
  List<String> _dersSirasi = [];
  Object? _hata;
  _Filtre _filtre = _Filtre.cozulmedi;
  bool _kayiyor = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    _sayfaKontrol.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    try {
      final notlar = await AppDatabase.instance.notlariGetir(
        sinav: widget.sinav,
      );
      final konular = await AppDatabase.instance.konulariGetir(
        sinav: widget.sinav,
      );
      final sira = <String>[];
      for (final k in konular) {
        final d = k['ders'] as String;
        if (!sira.contains(d)) sira.add(d);
      }
      if (!mounted) return;
      setState(() {
        _notlar = notlar;
        _dersSirasi = sira;
        _hata = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _hata = e);
    }
  }

  Future<void> _filtreSec(_Filtre yeni) async {
    setState(() => _filtre = yeni);
    _kayiyor = true;
    await _sayfaKontrol.animateToPage(
      yeni.index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    _kayiyor = false;
  }

  Future<void> _ekle() async {
    final kaydedildi = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NotEkleSheet(sinav: widget.sinav),
    );
    if (!mounted) return;
    if (kaydedildi == true) _yukle();
  }

  Future<void> _sil(Map<String, Object?> not) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu soru defterden kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (onay != true) return;
    await AppDatabase.instance.notSil(not['id'] as int);
    try {
      await File(not['foto_yolu'] as String).delete();
    } catch (_) {}
    if (!mounted) return;
    _yukle();
  }

  void _buyut(String yol) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: InteractiveViewer(child: Image.file(File(yol))),
          ),
        ),
      ),
    );
  }

  List<Map<String, Object?>> _filtrele(
    List<Map<String, Object?>> notlar,
    _Filtre f,
  ) {
    return notlar.where((n) {
      final c = (n['cozuldu'] as int) == 1;
      return switch (f) {
        _Filtre.hepsi => true,
        _Filtre.cozulmedi => !c,
        _Filtre.cozuldu => c,
      };
    }).toList();
  }

  String _bosMetin(_Filtre f) => switch (f) {
        _Filtre.cozulmedi => 'Çözülmemiş soru yok',
        _Filtre.cozuldu => 'Henüz çözülen soru yok',
        _Filtre.hepsi => 'Burada henüz soru yok',
      };

  Widget _kart(Map<String, Object?> n) {
    final yol = n['foto_yolu'] as String;
    final aciklama = (n['aciklama'] as String?) ?? '';
    final cozuldu = (n['cozuldu'] as int) == 1;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _buyut(yol),
            child: Image.file(
              File(yol),
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 120,
                child: Center(child: Icon(Icons.broken_image)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n['konu_ad'] as String,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('${n['ders']} · ${_tarihYaz(n['tarih'] as String)}'),
                if (aciklama.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(aciklama),
                  ),
              ],
            ),
          ),
          CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Çözüldü'),
            value: cozuldu,
            secondary: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _sil(n),
            ),
            onChanged: (v) async {
              await AppDatabase.instance.notCozuldu(
                n['id'] as int,
                v ?? false,
              );
              if (!mounted) return;
              _yukle();
            },
          ),
        ],
      ),
    );
  }

  Widget _sayfa(_Filtre f, List<Map<String, Object?>> notlar) {
    final liste = _filtrele(notlar, f);
    if (liste.isEmpty) {
      return Center(child: Text(_bosMetin(f)));
    }

    final gruplar = <String, List<Map<String, Object?>>>{};
    for (final n in liste) {
      gruplar.putIfAbsent(n['ders'] as String, () => []).add(n);
    }
    final dersler = <String>[
      for (final d in _dersSirasi)
        if (gruplar.containsKey(d)) d,
      for (final d in gruplar.keys)
        if (!_dersSirasi.contains(d)) d,
    ];

    final bolumler = <String, List<String>>{};
    for (final d in dersler) {
      bolumler.putIfAbsent(bolumOf(widget.sinav, d), () => []).add(d);
    }
    final bolumlu = bolumler.length > 1;

    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        for (final b in bolumler.entries) ...[
          if (bolumlu)
            bolumBasligi(
              context,
              b.key,
              sag: '${b.value.fold<int>(0, (t, d) => t + gruplar[d]!.length)} soru',
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            ),
          for (final d in b.value)
            ExpansionTile(
              key: PageStorageKey<String>('defter-${f.name}-$d'),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(
                '${bolumlu ? bolumsuzAd(d) : d} · ${gruplar[d]!.length} soru',
                style: tema.textTheme.titleMedium,
              ),
              children: [for (final n in gruplar[d]!) _kart(n)],
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hata != null) {
      return Center(child: Text('Hata: $_hata'));
    }
    final notlar = _notlar;
    if (notlar == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ekle,
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Soru ekle'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<_Filtre>(
              segments: const [
                ButtonSegment(
                  value: _Filtre.cozulmedi,
                  label: Text('Çözülmedi'),
                ),
                ButtonSegment(value: _Filtre.cozuldu, label: Text('Çözüldü')),
                ButtonSegment(value: _Filtre.hepsi, label: Text('Hepsi')),
              ],
              selected: {_filtre},
              onSelectionChanged: (s) => _filtreSec(s.first),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _sayfaKontrol,
              onPageChanged: (i) {
                if (_kayiyor) return;
                setState(() => _filtre = _Filtre.values[i]);
              },
              children: [
                for (final f in _Filtre.values) _sayfa(f, notlar),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotEkleSheet extends StatefulWidget {
  const _NotEkleSheet({required this.sinav});

  final String sinav;

  @override
  State<_NotEkleSheet> createState() => _NotEkleSheetState();
}

class _NotEkleSheetState extends State<_NotEkleSheet> {
  final _aciklama = TextEditingController();
  List<Map<String, Object?>>? _konular;
  int? _konuId;
  XFile? _foto;
  bool _kaydediliyor = false;

  @override
  void initState() {
    super.initState();
    _konulariYukle();
  }

  @override
  void dispose() {
    _aciklama.dispose();
    super.dispose();
  }

  Future<void> _konulariYukle() async {
    final k = await AppDatabase.instance.konulariGetir(sinav: widget.sinav);
    if (!mounted) return;
    setState(() => _konular = k);
  }

  Future<void> _sec(ImageSource kaynak) async {
    final x = await ImagePicker().pickImage(
      source: kaynak,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (x == null) return;
    if (!mounted) return;
    setState(() => _foto = x);
  }

  Future<void> _kaydet() async {
    final foto = _foto;
    final konuId = _konuId;
    if (foto == null || konuId == null) return;
    setState(() => _kaydediliyor = true);

    final belgeler = await getApplicationDocumentsDirectory();
    final klasor = Directory(p.join(belgeler.path, 'defter'));
    await klasor.create(recursive: true);
    final hedef = p.join(
      klasor.path,
      '${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(foto.path).copy(hedef);

    await AppDatabase.instance.notEkle(
      konuId: konuId,
      fotoYolu: hedef,
      aciklama: _aciklama.text.trim(),
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final konular = _konular;
    final hazir = _foto != null && _konuId != null && !_kaydediliyor;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yapamadığım soru',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (konular == null)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _konuId,
                decoration: const InputDecoration(
                  labelText: 'Konu',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final k in konular)
                    DropdownMenuItem(
                      value: k['id'] as int,
                      child: Text(
                        '${k['ders']} · ${k['ad']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _konuId = v),
              ),
            const SizedBox(height: 16),
            if (_foto != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_foto!.path),
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _sec(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _sec(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _aciklama,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: hazir ? _kaydet : null,
                child: const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}