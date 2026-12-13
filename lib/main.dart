import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ana_sayfa.dart';
import 'arka_plan.dart';
import 'database.dart';
import 'defter.dart';
import 'istatistik.dart';
import 'notlar.dart';
import 'sinav_secim.dart';
import 'sticker.dart';
import 'zamanlayici.dart';
import 'bildirim.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

const _temaRenkleri = <(String, Color)>[
  ('Yeşil', Color(0xFF1B8A68)),
  ('Mavi', Color(0xFF1E6FD9)),
  ('Mor', Color(0xFF7B4FD1)),
  ('Pembe', Color(0xFFD6477F)),
  ('Turuncu', Color(0xFFE8771E)),
  ('Kahve', Color(0xFF8D6E63)),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) databaseFactory = databaseFactoryFfiWebNoWebWorker;
  await AppDatabase.instance.database;
  await AppDatabase.instance.mufredatiYukle();
  final prefs = await SharedPreferences.getInstance();
  await StickerDeposu.instance.yukle();
  await ZamanDeposu.instance.yukle();
  if (!kIsWeb) await Bildirim.baslat();
  const gecerli = [
    'KPSS Lisans',
    'KPSS Önlisans',
    'KPSS Ortaöğretim',
    'AGS',
    'YKS TYT',
    'YKS TYT+AYT SAY',
    'YKS TYT+AYT EA',
    'YKS TYT+AYT SÖZ',
    'ALES',
    'ÖABT Sınıf Öğretmenliği',
    'ÖABT Matematik',
    'ÖABT Din Kültürü',
  ];
  final kayitli = prefs.getString('sinav');

  final modIndex = (prefs.getInt('tema_mod') ?? 0)
      .clamp(0, ThemeMode.values.length - 1);
  final renkIndex = (prefs.getInt('tema_renk') ?? 0)
      .clamp(0, _temaRenkleri.length - 1);

  runApp(
    MerikaApp(
      baslangicSinavi: (gecerli.contains(kayitli) || (kayitli != null && (kayitli.startsWith('ÖABT ') || kayitli.startsWith('YKS TYT+YDT ')))) ? kayitli : null,
      baslangicMod: ThemeMode.values[modIndex],
      baslangicRenk: renkIndex,
      baslangicArka: prefs.getBool('arka_sekil') ?? true,
      baslangicAfis: prefs.getBool('afis_sekil') ?? true,
    ),
  );
}

class MerikaApp extends StatefulWidget {
  const MerikaApp({
    super.key,
    required this.baslangicSinavi,
    required this.baslangicMod,
    required this.baslangicRenk,
    required this.baslangicArka,
    required this.baslangicAfis,
  });

  final String? baslangicSinavi;
  final ThemeMode baslangicMod;
  final int baslangicRenk;
  final bool baslangicArka;
  final bool baslangicAfis;

  @override
  State<MerikaApp> createState() => _MerikaAppState();
}

class _MerikaAppState extends State<MerikaApp> {
  String? _sinav;
  late ThemeMode _mod;
  late int _renk;
  late bool _arka;
  late bool _afis;

  @override
  void initState() {
    super.initState();
    _sinav = widget.baslangicSinavi;
    _mod = widget.baslangicMod;
    _renk = widget.baslangicRenk;
    _arka = widget.baslangicArka;
    _afis = widget.baslangicAfis;
  }

  Future<void> _sinavSec(String sinav) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sinav', sinav);
    setState(() => _sinav = sinav);
  }

  Future<void> _sinaviDegistir() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sinav');
    setState(() => _sinav = null);
  }

  Future<void> _modSec(ThemeMode mod) async {
    setState(() => _mod = mod);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tema_mod', mod.index);
  }

  Future<void> _renkSec(int renk) async {
    setState(() => _renk = renk);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tema_renk', renk);
  }

  Future<void> _arkaSec(bool deger) async {
    setState(() => _arka = deger);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('arka_sekil', deger);
  }

  Future<void> _afisSec(bool deger) async {
    setState(() => _afis = deger);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('afis_sekil', deger);
  }

  @override
  Widget build(BuildContext context) {
    final tohum = _temaRenkleri[_renk].$2;
    return MaterialApp(
      title: 'Merika',
      debugShowCheckedModeBanner: false,
      themeMode: _mod,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: tohum,
          dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: tohum,
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
        ),
        useMaterial3: true,
      ),
      home: _sinav == null
          ? SinavSecimSayfasi(onSec: _sinavSec)
          : HomeShell(
              key: ValueKey(_sinav),
              sinav: _sinav!,
              onSinaviDegistir: _sinaviDegistir,
              temaMod: _mod,
              temaRenk: _renk,
              onTemaMod: _modSec,
              onTemaRenk: _renkSec,
              arkaSekil: _arka,
              afisSekil: _afis,
              onArkaSekil: _arkaSec,
              onAfisSekil: _afisSec,
            ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.sinav,
    required this.onSinaviDegistir,
    required this.temaMod,
    required this.temaRenk,
    required this.onTemaMod,
    required this.onTemaRenk,
    required this.arkaSekil,
    required this.afisSekil,
    required this.onArkaSekil,
    required this.onAfisSekil,
  });

  final String sinav;
  final VoidCallback onSinaviDegistir;
  final ThemeMode temaMod;
  final int temaRenk;
  final ValueChanged<ThemeMode> onTemaMod;
  final ValueChanged<int> onTemaRenk;
  final bool arkaSekil;
  final bool afisSekil;
  final ValueChanged<bool> onArkaSekil;
  final ValueChanged<bool> onAfisSekil;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  final _titles = const ['Ana Sayfa', 'Soru Defteri', 'İstatistik', 'Zamanlayıcı'];

  void _temaAc() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _TemaSheet(
        mod: widget.temaMod,
        renk: widget.temaRenk,
        arka: widget.arkaSekil,
        afis: widget.afisSekil,
        onMod: widget.onTemaMod,
        onRenk: widget.onTemaRenk,
        onArka: widget.onArkaSekil,
        onAfis: widget.onAfisSekil,
      ),
    );
  }

  void _notlariAc() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotlarimSayfasi()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      AnaSayfa(sinav: widget.sinav, afisSekilli: widget.afisSekil),
      DefterSayfasi(sinav: widget.sinav),
      IstatistikSayfasi(sinav: widget.sinav),
      const ZamanlayiciSayfasi(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_titles[_index]),
            Text(
              widget.sinav,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _notlariAc,
            icon: const Icon(Icons.sticky_note_2_outlined),
            tooltip: 'Notlarım',
          ),
          IconButton(
            onPressed: _temaAc,
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Tema',
          ),
          IconButton(
            onPressed: widget.onSinaviDegistir,
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Sınavı değiştir',
          ),
        ],
      ),
      body: Stack(
        children: [
          if (widget.arkaSekil)
            const Positioned.fill(child: ArkaPlanSekilleri()),
          pages[_index],
          const Positioned.fill(child: StickerKatmani()),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Defter',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'İstatistik',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Zamanlayıcı',
          ),
        ],
      ),
    );
  }
}

class _TemaSheet extends StatefulWidget {
  const _TemaSheet({
    required this.mod,
    required this.renk,
    required this.arka,
    required this.afis,
    required this.onMod,
    required this.onRenk,
    required this.onArka,
    required this.onAfis,
  });

  final ThemeMode mod;
  final int renk;
  final bool arka;
  final bool afis;
  final ValueChanged<ThemeMode> onMod;
  final ValueChanged<int> onRenk;
  final ValueChanged<bool> onArka;
  final ValueChanged<bool> onAfis;

  @override
  State<_TemaSheet> createState() => _TemaSheetState();
}

class _TemaSheetState extends State<_TemaSheet> {
  late ThemeMode _mod;
  late int _renk;
  late bool _arka;
  late bool _afis;

  @override
  void initState() {
    super.initState();
    _mod = widget.mod;
    _renk = widget.renk;
    _arka = widget.arka;
    _afis = widget.afis;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Görünüm', style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('Sistem'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Açık'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Koyu'),
                  ),
                ],
                selected: {_mod},
                onSelectionChanged: (s) {
                  setState(() => _mod = s.first);
                  widget.onMod(s.first);
                },
              ),
            ),
            const SizedBox(height: 24),
            Text('Renk', style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                for (var i = 0; i < _temaRenkleri.length; i++)
                  GestureDetector(
                    onTap: () {
                      setState(() => _renk = i);
                      widget.onRenk(i);
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: _temaRenkleri[i].$2,
                          child: _renk == i
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _temaRenkleri[i].$1,
                          style: tema.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Arka plan şekilleri'),
              subtitle: const Text('Tüm sayfalarda silik şekiller'),
              value: _arka,
              onChanged: (v) {
                setState(() => _arka = v);
                widget.onArka(v);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ders afişi şekilleri'),
              subtitle: const Text('Ders adının olduğu kartlarda'),
              value: _afis,
              onChanged: (v) {
                setState(() => _afis = v);
                widget.onAfis(v);
              },
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.emoji_emotions_outlined),
              title: const Text("Sticker'lar"),
              subtitle: const Text('Kenarlara küçük çıkartmalar ekle'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final nav = Navigator.of(context);
                nav.pop();
                showModalBottomSheet<void>(
                  context: nav.context,
                  isScrollControlled: true,
                  builder: (_) => const StickerSheet(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}