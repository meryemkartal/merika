import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'bolum.dart';
import 'database.dart';
import 'zamanlayici.dart';

enum _Donem { gunluk, haftalik, aylik }

const _gunler = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const _gunlerTam = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];
const _aylar = [
  'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
  'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
];
const _aylarTam = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

String _saatKisa(int sn) =>
    sn == 0 ? '' : '${(sn / 3600).toStringAsFixed(1).replaceAll('.', ',')} sa';

class _Toplam {
  int cozulen = 0;
  int dogru = 0;
  int yanlis = 0;
  int bos = 0;
}

class _Sonuc {
  _Sonuc(
    this.etiketler,
    this.tamEtiketler,
    this.degerler,
    this.saniyeler,
    this.toplam,
    this.dersler,
    this.genelIlerleme,
  );

  final List<String> etiketler;
  final List<String> tamEtiketler;
  final List<int> degerler;
  final List<int> saniyeler;
  final _Toplam toplam;
  final Map<String, _Toplam> dersler;
  final int genelIlerleme;
}

class IstatistikSayfasi extends StatefulWidget {
  const IstatistikSayfasi({super.key, required this.sinav});

  final String sinav;

  @override
  State<IstatistikSayfasi> createState() => _IstatistikSayfasiState();
}

class _IstatistikSayfasiState extends State<IstatistikSayfasi> {
  final PageController _pc = PageController();
  _Donem _donem = _Donem.gunluk;
  bool _kayiyor = false;
  final Map<_Donem, _Sonuc> _sonuclar = {};
  Object? _hata;

  @override
  void initState() {
    super.initState();
    _hepsiniYukle();
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _hepsiniYukle() async {
    try {
      final yeni = <_Donem, _Sonuc>{};
      for (final d in _Donem.values) {
        yeni[d] = await _hesapla(d);
      }
      if (!mounted) return;
      setState(() {
        _sonuclar
          ..clear()
          ..addAll(yeni);
        _hata = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _hata = e);
    }
  }

  Future<_Sonuc> _hesapla(_Donem donem) async {
    final now = DateTime.now();
    final bugun = DateTime.utc(now.year, now.month, now.day);
    final etiketler = <String>[];
    final tamEtiketler = <String>[];
    late DateTime baslangic;
    late int Function(DateTime) indeks;

    switch (donem) {
      case _Donem.gunluk:
        baslangic = bugun.subtract(const Duration(days: 6));
        for (var i = 0; i < 7; i++) {
          final d = baslangic.add(Duration(days: i));
          etiketler.add(_gunler[d.weekday - 1]);
          tamEtiketler.add(_gunlerTam[d.weekday - 1]);
        }
        indeks = (d) => d.difference(baslangic).inDays;
      case _Donem.haftalik:
        final pazartesi = bugun.subtract(Duration(days: bugun.weekday - 1));
        baslangic = pazartesi.subtract(const Duration(days: 49));
        for (var i = 0; i < 8; i++) {
          final d = baslangic.add(Duration(days: 7 * i));
          etiketler.add('${d.day}.${d.month}');
          tamEtiketler.add('${d.day} ${_aylarTam[d.month - 1]} haftası');
        }
        indeks = (d) => d.difference(baslangic).inDays ~/ 7;
      case _Donem.aylik:
        baslangic = DateTime.utc(bugun.year, bugun.month - 5, 1);
        for (var i = 0; i < 6; i++) {
          final d = DateTime.utc(baslangic.year, baslangic.month + i, 1);
          etiketler.add(_aylar[d.month - 1]);
          tamEtiketler.add(_aylarTam[d.month - 1]);
        }
        indeks = (d) =>
            (d.year * 12 + d.month) - (baslangic.year * 12 + baslangic.month);
    }

    final satirlar = await AppDatabase.instance.calismalariGetir(
      sinav: widget.sinav,
      baslangic: _iso(baslangic),
    );
    final konular = await AppDatabase.instance.konulariGetir(
      sinav: widget.sinav,
    );

    final degerler = List<int>.filled(etiketler.length, 0);
    final toplam = _Toplam();
    final dersler = <String, _Toplam>{};

    for (final s in satirlar) {
      final tarih = DateTime.parse('${s['tarih']}T00:00:00Z');
      final i = indeks(tarih);
      if (i < 0 || i >= degerler.length) continue;

      final c = ((s['cozulen'] as num?) ?? 0).toInt();
      final d = ((s['dogru'] as num?) ?? 0).toInt();
      final y = ((s['yanlis'] as num?) ?? 0).toInt();
      final b = ((s['bos'] as num?) ?? 0).toInt();

      degerler[i] += c;
      toplam.cozulen += c;
      toplam.dogru += d;
      toplam.yanlis += y;
      toplam.bos += b;

      final ders = dersler.putIfAbsent(s['ders'] as String, _Toplam.new);
      ders.cozulen += c;
      ders.dogru += d;
      ders.yanlis += y;
      ders.bos += b;
    }

    final saniyeler = List<int>.filled(etiketler.length, 0);
    for (
      var d = baslangic;
      !d.isAfter(bugun);
      d = d.add(const Duration(days: 1))
    ) {
      final i = indeks(d);
      if (i < 0 || i >= saniyeler.length) continue;
      saniyeler[i] += ZamanDeposu.instance.gunSn(d);
    }

    final genel = konular.isEmpty
        ? 0
        : (konular.fold<int>(0, (t, k) => t + (k['ilerleme'] as int)) /
                konular.length)
            .round();

    return _Sonuc(
      etiketler,
      tamEtiketler,
      degerler,
      saniyeler,
      toplam,
      dersler,
      genel,
    );
  }

  Future<void> _donemSec(_Donem d) async {
    setState(() => _donem = d);
    _kayiyor = true;
    await _pc.animateToPage(
      d.index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    _kayiyor = false;
  }

  String _baslik(_Donem d) => switch (d) {
        _Donem.gunluk => 'Son 7 gün',
        _Donem.haftalik => 'Son 8 hafta',
        _Donem.aylik => 'Son 6 ay',
      };

  String _birim(_Donem d) => switch (d) {
        _Donem.gunluk => 'gün',
        _Donem.haftalik => 'hafta',
        _Donem.aylik => 'ay',
      };

  Widget _ozet(String baslik, String deger) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(baslik),
              const SizedBox(height: 4),
              Text(
                deger,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gosterge(Widget isaret, String metin) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        isaret,
        const SizedBox(width: 6),
        Text(metin, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }

  Widget _dersSatiri(String ders, _Toplam t) {
    final denenen = t.dogru + t.yanlis + t.bos;
    final oran = denenen == 0 ? 0.0 : t.dogru / denenen;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(ders),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          LinearProgressIndicator(value: oran),
          const SizedBox(height: 4),
          Text('${t.dogru} doğru · ${t.yanlis} yanlış · ${t.bos} boş'),
        ],
      ),
      trailing: Text('${t.cozulen} soru'),
    );
  }

  List<Widget> _dersBolumlu(List<MapEntry<String, _Toplam>> liste) {
    final bolumler = <String, List<MapEntry<String, _Toplam>>>{};
    for (final e in liste) {
      bolumler.putIfAbsent(bolumOf(widget.sinav, e.key), () => []).add(e);
    }
    final bolumlu = bolumler.length > 1;
    return [
      for (final b in bolumler.entries) ...[
        if (bolumlu)
          bolumBasligi(
            context,
            b.key,
            sag: '${b.value.fold<int>(0, (t, e) => t + e.value.cozulen)} soru',
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
          ),
        for (final e in b.value)
          _dersSatiri(bolumlu ? bolumsuzAd(e.key) : e.key, e.value),
      ],
    ];
  }

  Widget _sayfa(_Donem donem) {
    final sonuc = _sonuclar[donem]!;
    final tema = Theme.of(context);
    final t = sonuc.toplam;
    final denenen = t.dogru + t.yanlis + t.bos;
    final basari = denenen == 0 ? 0 : (t.dogru * 100 / denenen).round();
    final n = sonuc.degerler.length;
    final maxDeger = sonuc.degerler.fold<int>(0, (a, b) => a > b ? a : b);
    final maxSn = sonuc.saniyeler.fold<int>(0, (a, b) => a > b ? a : b);
    final toplamSn = sonuc.saniyeler.fold<int>(0, (a, b) => a + b);
    final dersListe = sonuc.dersler.entries.toList()
      ..sort((a, b) => b.value.cozulen.compareTo(a.value.cozulen));
    final baslik = _baslik(donem);

    var enIyi = -1;
    var enOran = 0.0;
    for (var i = 0; i < n; i++) {
      final sn = sonuc.saniyeler[i];
      if (sn < 600 || sonuc.degerler[i] == 0) continue;
      final oran = sonuc.degerler[i] / (sn / 3600);
      if (oran > enOran) {
        enOran = oran;
        enIyi = i;
      }
    }

    final soruRenk = tema.colorScheme.primary;
    final sureRenk = tema.colorScheme.tertiary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Row(
          children: [
            _ozet('Çözülen', '${t.cozulen}'),
            _ozet('Başarı', '%$basari'),
          ],
        ),
        Row(
          children: [
            _ozet('Doğru', '${t.dogru}'),
            _ozet('Yanlış', '${t.yanlis}'),
            _ozet('Boş', '${t.bos}'),
          ],
        ),
        Row(
          children: [
            _ozet('Çalışma süresi', sureMetni(toplamSn)),
            _ozet(
              'Saatte ortalama',
              toplamSn < 60
                  ? '-'
                  : '${(t.cozulen / (toplamSn / 3600)).round()} soru',
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(baslik, style: tema.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  children: [
                    _gosterge(
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: soruRenk,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      'Çözülen soru',
                    ),
                    _gosterge(
                      Container(
                        width: 14,
                        height: 3,
                        decoration: BoxDecoration(
                          color: sureRenk,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      'Çalışma süresi',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 250,
                  child: Stack(
                    children: [
                      BarChart(
                        BarChartData(
                          maxY: math.max(10.0, maxDeger * 1.2),
                          alignment: BarChartAlignment.spaceAround,
                          gridData: FlGridData(show: false),
                          barTouchData: BarTouchData(
                            enabled: false,
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (_) => Colors.transparent,
                              tooltipPadding: EdgeInsets.zero,
                              tooltipMargin: 4,
                              getTooltipItem:
                                  (group, groupIndex, rod, rodIndex) {
                                return BarTooltipItem(
                                  rod.toY.toInt().toString(),
                                  TextStyle(
                                    color: tema.colorScheme.onSurface,
                                    fontWeight: FontWeight.bold,
                                  ),
                                );
                              },
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 44,
                                getTitlesWidget: (value, meta) {
                                  final i = value.toInt();
                                  if (i < 0 || i >= sonuc.etiketler.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          sonuc.etiketler[i],
                                          style: tema.textTheme.labelSmall,
                                        ),
                                        Text(
                                          _saatKisa(sonuc.saniyeler[i]),
                                          style: tema.textTheme.labelSmall
                                              ?.copyWith(color: sureRenk),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < n; i++)
                              BarChartGroupData(
                                x: i,
                                showingTooltipIndicators:
                                    sonuc.degerler[i] > 0 ? [0] : [],
                                barRods: [
                                  BarChartRodData(
                                    toY: sonuc.degerler[i].toDouble(),
                                    width: 18,
                                    color: soruRenk,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      IgnorePointer(
                        child: LineChart(
                          LineChartData(
                            minX: -0.5,
                            maxX: n - 0.5,
                            minY: 0,
                            maxY: math.max(1.0, maxSn / 3600 * 1.2),
                            gridData: FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            lineTouchData: LineTouchData(enabled: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              topTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 44,
                                  getTitlesWidget: (value, meta) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (var i = 0; i < n; i++)
                                    FlSpot(
                                      i.toDouble(),
                                      sonuc.saniyeler[i] / 3600,
                                    ),
                                ],
                                isCurved: false,
                                color: sureRenk,
                                barWidth: 3,
                                dotData: FlDotData(show: true),
                                belowBarData: BarAreaData(show: false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.bolt_outlined),
            title: Text(
              enIyi >= 0 ? sonuc.tamEtiketler[enIyi] : '-',
              style: tema.textTheme.titleMedium,
            ),
            subtitle: Text(
              enIyi >= 0
                  ? 'En verimli ${_birim(donem)} · ${enOran.round()} soru/saat'
                  : 'En verimli ${_birim(donem)} · henüz yeterli veri yok',
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.checklist),
            title: const Text('Genel konu tamamlanma'),
            trailing: Text(
              '%${sonuc.genelIlerleme}',
              style: tema.textTheme.titleLarge,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Ders bazlı ($baslik)', style: tema.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (dersListe.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Bu dönemde kayıt yok'),
          )
        else
          ..._dersBolumlu(dersListe),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hata != null) {
      return Center(child: Text('Hata: $_hata'));
    }
    if (_sonuclar.length < _Donem.values.length) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<_Donem>(
              segments: const [
                ButtonSegment(value: _Donem.gunluk, label: Text('Günlük')),
                ButtonSegment(value: _Donem.haftalik, label: Text('Haftalık')),
                ButtonSegment(value: _Donem.aylik, label: Text('Aylık')),
              ],
              selected: {_donem},
              onSelectionChanged: (s) => _donemSec(s.first),
            ),
          ),
        ),
        Expanded(
          child: PageView(
            controller: _pc,
            onPageChanged: (i) {
              if (_kayiyor) return;
              setState(() => _donem = _Donem.values[i]);
            },
            children: [
              for (final d in _Donem.values) _sayfa(d),
            ],
          ),
        ),
      ],
    );
  }
}