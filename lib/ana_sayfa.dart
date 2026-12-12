import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bolum.dart';
import 'database.dart';

(Color, List<Object>) _dersStili(String ders) {
  if (ders.startsWith('YDT ')) {
    return (
      const Color(0xFF0097A7),
      [Icons.translate, Icons.language, 'A', Icons.chat_bubble_outline,
        Icons.menu_book, 'Z'],
    );
  }
  if (ders.contains('Coğrafya')) {
    return (
      const Color(0xFF2E9E5B),
      [Icons.public, Icons.terrain, Icons.explore, Icons.map, Icons.water,
        Icons.landscape],
    );
  }
  if (ders.contains('Eğitim')) {
    return (
      const Color(0xFFE0A100),
      [Icons.school, Icons.psychology, Icons.menu_book, Icons.groups,
        Icons.lightbulb],
    );
  }
  if (ders.contains('Türkçe') ||
      ders.contains('Sözel') ||
      ders.contains('Edebiyat')) {
    return (
      const Color(0xFFE5533D),
      ['A', Icons.menu_book, 'ğ', Icons.edit, 'ş', Icons.spellcheck],
    );
  }
  if (ders.contains('Matematik') || ders.contains('Sayısal')) {
    return (
      const Color(0xFF3B7DE0),
      ['+', '−', '×', '÷', 'π', '√', '∑', '%'],
    );
  }
  if (ders.contains('Tarih')) {
    return (
      const Color(0xFFB0793A),
      [Icons.castle, Icons.hourglass_empty, Icons.account_balance,
        Icons.history_edu, Icons.shield, Icons.flag],
    );
  }
  if (ders.contains('Vatandaşlık') || ders.contains('Mevzuat')) {
    return (
      const Color(0xFF8A5CD6),
      [Icons.gavel, Icons.balance, Icons.account_balance, Icons.policy,
        Icons.description],
    );
  }
  if (ders.contains('Güncel')) {
    return (
      const Color(0xFF1AA3A3),
      [Icons.newspaper, Icons.public, Icons.trending_up, Icons.campaign,
        Icons.rss_feed],
    );
  }
  if (ders.contains('Fizik')) {
    return (
      const Color(0xFF5B6CE0),
      [Icons.bolt, 'F', Icons.speed, 'm', Icons.rocket_launch, 'v'],
    );
  }
  if (ders.contains('Kimya')) {
    return (
      const Color(0xFFD6477F),
      [Icons.science, 'H₂O', Icons.biotech, Icons.local_fire_department,
        'CO₂'],
    );
  }
  if (ders.contains('Biyoloji')) {
    return (
      const Color(0xFF43A047),
      [Icons.eco, Icons.biotech, Icons.spa, Icons.pets, Icons.science],
    );
  }
  if (ders.contains('Felsefe')) {
    return (
      const Color(0xFF7E57C2),
      [Icons.psychology, Icons.lightbulb, 'Φ', Icons.question_mark],
    );
  }
  if (ders.contains('Din')) {
    return (
      const Color(0xFF00897B),
      [Icons.mosque, Icons.star, Icons.nightlight, Icons.menu_book],
    );
  }
  return (const Color(0xFF78909C), [Icons.bookmark, Icons.star]);
}

// (konum, dönüş açısı, boyut)
const _slotlar = <(Alignment, double, double)>[
  (Alignment(-0.95, -0.8), -0.3, 26.0),
  (Alignment(-0.55, 0.85), 0.25, 22.0),
  (Alignment(0.05, -0.85), 0.2, 28.0),
  (Alignment(0.35, 0.8), -0.2, 24.0),
  (Alignment(0.6, -0.55), -0.25, 30.0),
  (Alignment(0.75, 0.7), 0.3, 26.0),
  (Alignment(0.95, -0.1), 0.15, 22.0),
  (Alignment(-0.25, -0.1), -0.15, 20.0),
];

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({
    super.key,
    required this.sinav,
    this.afisSekilli = true,
  });

  final String sinav;
  final bool afisSekilli;

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _Veri {
  _Veri(this.konular, this.bugun, this.bos);

  final List<Map<String, Object?>> konular;
  final int bugun;
  final int bos;
}

class _AnaSayfaState extends State<AnaSayfa> {
  _Veri? _veri;
  Object? _hata;
  final Set<String> _acik = {};
  bool _bolumlu = false;

  String _gosterilen(String ders) => _bolumlu ? bolumsuzAd(ders) : ders;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final konular = await AppDatabase.instance.konulariGetir(
        sinav: widget.sinav,
      );
      final bugun = await AppDatabase.instance.bugunCozulen(widget.sinav);
      final bos = await AppDatabase.instance.bugunBos(widget.sinav);
      if (!mounted) return;
      setState(() => _veri = _Veri(konular, bugun, bos));
    } catch (e) {
      if (!mounted) return;
      setState(() => _hata = e);
    }
  }

  Future<void> _konuAc(Map<String, Object?> konu) async {
    final kaydedildi = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _SoruEkleSheet(konu: konu),
    );
    if (!mounted) return;
    if (kaydedildi == true) _yukle();
  }

  int _ortalama(List<Map<String, Object?>> konular) {
    if (konular.isEmpty) return 0;
    final toplam = konular.fold<int>(0, (t, k) => t + (k['ilerleme'] as int));
    return (toplam / konular.length).round();
  }

  void _hepsiniAc(Iterable<String> dersler) {
    setState(() {
      _acik
        ..clear()
        ..addAll(dersler);
    });
  }

  void _hepsiniKapat() {
    setState(_acik.clear);
  }

  void _degistir(String ders) {
    setState(() {
      if (_acik.contains(ders)) {
        _acik.remove(ders);
      } else {
        _acik.add(ders);
      }
    });
  }

  Widget _desenOge(Object oge, double boyut) {
    final renk = Colors.white.withValues(alpha: 0.25);
    if (oge is IconData) {
      return Icon(oge, size: boyut, color: renk);
    }
    return Text(
      oge as String,
      style: TextStyle(
        fontSize: boyut,
        fontWeight: FontWeight.bold,
        color: renk,
      ),
    );
  }

  Widget _afis(String ders, bool tamam, bool acik) {
    final stil = _dersStili(ders);
    final renk = stil.$1;
    final desen = stil.$2;

    return Container(
      height: 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [renk, Color.lerp(renk, Colors.black, 0.35)!],
        ),
      ),
      child: Stack(
        children: [
          if (widget.afisSekilli)
            for (var i = 0; i < _slotlar.length; i++)
              Align(
                alignment: _slotlar[i].$1,
                child: Transform.rotate(
                  angle: _slotlar[i].$2,
                  child: _desenOge(
                    desen[i % desen.length],
                    _slotlar[i].$3 * 0.6,
                  ),
                ),
              ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 70),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  _gosterilen(ders),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B1B1B),
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tamam)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  AnimatedRotation(
                    turns: acik ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grupBasligi(
    String grup,
    List<Map<String, Object?>> konular,
    Color renk,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: renk,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              grup,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: renk,
                  ),
            ),
          ),
          Text(
            '%${_ortalama(konular)}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  Widget _konuSatiri(Map<String, Object?> konu, Color renk) {
    return ListTile(
      title: Text(konu['ad'] as String),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            if ((konu['ilerleme'] as int) >= 100)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(Icons.check_circle, size: 20, color: renk),
              ),
            Expanded(
              child: LinearProgressIndicator(
                value: (konu['ilerleme'] as int) / 100,
                color: renk,
              ),
            ),
          ],
        ),
      ),
      trailing: Text('%${konu['ilerleme']}'),
      onTap: () => _konuAc(konu),
    );
  }

  List<Widget> _konuListesi(List<Map<String, Object?>> konular, Color renk) {
    // Konuları grup adına göre topla (ilk görülme sırasıyla).
    final gruplar = <String, List<Map<String, Object?>>>{};
    for (final k in konular) {
      gruplar
          .putIfAbsent(((k['grup'] as String?) ?? ''), () => [])
          .add(k);
    }
    final widgetlar = <Widget>[];
    for (final e in gruplar.entries) {
      if (e.key.isNotEmpty) {
        widgetlar.add(_grupBasligi(e.key, e.value, renk));
      }
      for (final k in e.value) {
        widgetlar.add(_konuSatiri(k, renk));
      }
    }
    return widgetlar;
  }

  Widget _dersKarti(String ders, List<Map<String, Object?>> konular) {
    final renk = _dersStili(ders).$1;
    final ortalama = _ortalama(konular);
    final tamam = konular.every((k) => (k['ilerleme'] as int) >= 100);
    final acik = _acik.contains(ders);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _degistir(ders),
            child: _afis(ders, tamam, acik),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: ortalama / 100,
                    color: renk,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '%$ortalama tamamlandı',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: acik
                ? Column(
                    children: [
                      ..._konuListesi(konular, renk),
                      const SizedBox(height: 8),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hata != null) {
      return Center(child: Text('Hata: $_hata'));
    }
    final veri = _veri;
    if (veri == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final gruplar = <String, List<Map<String, Object?>>>{};
    for (final k in veri.konular) {
      gruplar.putIfAbsent(k['ders'] as String, () => []).add(k);
    }

    final hepsiAcik =
        gruplar.isNotEmpty && gruplar.keys.every(_acik.contains);

    final bolumler =
        <String, List<MapEntry<String, List<Map<String, Object?>>>>>{};
    for (final e in gruplar.entries) {
      bolumler.putIfAbsent(bolumOf(widget.sinav, e.key), () => []).add(e);
    }
    _bolumlu = bolumler.length > 1;

    return ListView(
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.edit_note, size: 36),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Bugün çözülen'),
                      Text(
                        '${veri.bugun} soru',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Boş'),
                    Text(
                      '${veri.bos}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () =>
                  hepsiAcik ? _hepsiniKapat() : _hepsiniAc(gruplar.keys),
              icon: Icon(
                hepsiAcik ? Icons.unfold_less : Icons.unfold_more,
              ),
              label: Text(hepsiAcik ? 'Tümünü kapat' : 'Tümünü aç'),
            ),
          ),
        ),
        for (final b in bolumler.entries) ...[
          if (_bolumlu)
            bolumBasligi(
              context,
              b.key,
              sag: '%${_ortalama([for (final e in b.value) ...e.value])}',
            ),
          for (final entry in b.value) _dersKarti(entry.key, entry.value),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

class _SoruEkleSheet extends StatefulWidget {
  const _SoruEkleSheet({required this.konu});

  final Map<String, Object?> konu;

  @override
  State<_SoruEkleSheet> createState() => _SoruEkleSheetState();
}

class _SoruEkleSheetState extends State<_SoruEkleSheet> {
  final _dogru = TextEditingController();
  final _yanlis = TextEditingController();
  final _bos = TextEditingController();
  late double _ilerleme;

  @override
  void initState() {
    super.initState();
    _ilerleme = (widget.konu['ilerleme'] as int).toDouble();
  }

  @override
  void dispose() {
    _dogru.dispose();
    _yanlis.dispose();
    _bos.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    final dogru = int.tryParse(_dogru.text) ?? 0;
    final yanlis = int.tryParse(_yanlis.text) ?? 0;
    final bos = int.tryParse(_bos.text) ?? 0;
    final konuId = widget.konu['id'] as int;
    final eskiIlerleme = widget.konu['ilerleme'] as int;
    final yeniIlerleme = _ilerleme.round();

    if (dogru + yanlis + bos > 0) {
      await AppDatabase.instance.calismaEkle(
        konuId: konuId,
        dogru: dogru,
        yanlis: yanlis,
        bos: bos,
      );
    }
    if (yeniIlerleme != eskiIlerleme) {
      await AppDatabase.instance.ilerlemeGuncelle(konuId, yeniIlerleme);
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Widget _alan(TextEditingController c, String etiket) {
    return Expanded(
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: etiket,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              widget.konu['ad'] as String,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(widget.konu['ders'] as String),
            const SizedBox(height: 20),
            Row(
              children: [
                _alan(_dogru, 'Doğru'),
                const SizedBox(width: 12),
                _alan(_yanlis, 'Yanlış'),
                const SizedBox(width: 12),
                _alan(_bos, 'Boş'),
              ],
            ),
            const SizedBox(height: 20),
            Text('Konu tamamlanma: %${_ilerleme.round()}'),
            Slider(
              value: _ilerleme,
              min: 0,
              max: 100,
              divisions: 20,
              label: '%${_ilerleme.round()}',
              onChanged: (v) => setState(() => _ilerleme = v),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _kaydet,
                child: const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}