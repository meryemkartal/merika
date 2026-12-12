import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bildirim.dart';

enum Faz { calisma, kisaMola, uzunMola }

String _gunAnahtari(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String sureMetni(int sn) {
  if (sn < 60) return '$sn sn';
  final dk = sn ~/ 60;
  if (dk < 60) return '$dk dk';
  final sa = dk ~/ 60;
  final kalan = dk % 60;
  return kalan == 0 ? '$sa sa' : '$sa sa $kalan dk';
}

class ZamanDeposu extends ChangeNotifier {
  ZamanDeposu._() {
    Bildirim.onDuraklat = () {
      if (calisiyor) _durdur();
    };
    Bildirim.onHazir = _bildirimleriYenile;
  }
  static final ZamanDeposu instance = ZamanDeposu._();

  int calismaDk = 40;
  int kisaMolaDk = 10;
  int uzunMolaDk = 20;
  int uzunMolaAralik = 4;

  bool kronometreModu = false;
  Faz faz = Faz.calisma;
  bool calisiyor = false;
  int tamamlanan = 0;

  int _tur = 0;
  int _kalanSn = 40 * 60;
  DateTime? _bitis;
  Duration _kronBirikmis = Duration.zero;
  DateTime? _kronBaslangic;
  final List<Duration> turlar = [];

  Timer? _zamanlayici;
  DateTime? _sonKontrol;
  DateTime _sonYazma = DateTime.now();
  int _kesirMs = 0;
  final Map<String, int> _sureler = {};

  int get faziSn {
    switch (faz) {
      case Faz.calisma:
        return calismaDk * 60;
      case Faz.kisaMola:
        return kisaMolaDk * 60;
      case Faz.uzunMola:
        return uzunMolaDk * 60;
    }
  }

  int get kalanSn {
    if (calisiyor && !kronometreModu && _bitis != null) {
      final ms = _bitis!.difference(DateTime.now()).inMilliseconds;
      if (ms <= 0) return 0;
      return (ms / 1000).ceil();
    }
    return _kalanSn;
  }

  Duration get gecen {
    if (calisiyor && kronometreModu && _kronBaslangic != null) {
      return _kronBirikmis + DateTime.now().difference(_kronBaslangic!);
    }
    return _kronBirikmis;
  }

  int gunSn(DateTime d) => _sureler[_gunAnahtari(d)] ?? 0;

  Future<void> yukle() async {
    final p = await SharedPreferences.getInstance();
    calismaDk = p.getInt('z_calisma') ?? 40;
    kisaMolaDk = p.getInt('z_kisa') ?? 10;
    uzunMolaDk = p.getInt('z_uzun') ?? 20;
    uzunMolaAralik = p.getInt('z_aralik') ?? 4;
    final m = p.getString('z_sureler');
    if (m != null) {
      try {
        final ham = json.decode(m) as Map<String, dynamic>;
        _sureler
          ..clear()
          ..addAll(ham.map((k, v) => MapEntry(k, (v as num).toInt())));
      } catch (_) {
        _sureler.clear();
      }
    }
    _kalanSn = faziSn;
    await _durumuYukle(p);
    notifyListeners();
    if (Bildirim.hazir) _bildirimleriYenile();
  }

  /// Uygulama kapanıp açıldıktan sonra sayacı kaldığı yerden sürdürür.
  Future<void> _durumuYukle(SharedPreferences p) async {
    final m = p.getString('z_durum');
    if (m == null) return;
    Map<String, dynamic> d;
    try {
      d = json.decode(m) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    kronometreModu = d['kron'] == true;
    final fi = (d['faz'] as num?)?.toInt() ?? 0;
    faz = Faz.values[fi.clamp(0, Faz.values.length - 1)];
    tamamlanan = (d['tam'] as num?)?.toInt() ?? 0;
    _tur = (d['tur'] as num?)?.toInt() ?? 0;
    _kalanSn = (d['kalan'] as num?)?.toInt() ?? faziSn;
    _kronBirikmis = Duration(milliseconds: (d['kronBirikmis'] as num?)?.toInt() ?? 0);
    if (d['calisiyor'] != true) return;

    final son = (d['son'] as num?)?.toInt();
    if (son == null) return;
    final duraklatMs = p.getInt('z_duraklat');
    await p.remove('z_duraklat');

    final simdi = DateTime.now();
    var ref = simdi;
    if (duraklatMs != null) {
      final t = DateTime.fromMillisecondsSinceEpoch(duraklatMs);
      if (t.isBefore(simdi)) ref = t;
    }
    _sonKontrol = DateTime.fromMillisecondsSinceEpoch(son);

    if (kronometreModu) {
      final bas = (d['kronBas'] as num?)?.toInt();
      if (bas == null) return;
      _kronBaslangic = DateTime.fromMillisecondsSinceEpoch(bas);
      calisiyor = true;
      _sureyiIsle(ref);
      if (duraklatMs != null) {
        _kronBirikmis += ref.difference(_kronBaslangic!);
        _kronBaslangic = null;
        calisiyor = false;
        _sonKontrol = null;
      }
    } else {
      final bitisMs = (d['bitis'] as num?)?.toInt();
      if (bitisMs == null) return;
      final bitis = DateTime.fromMillisecondsSinceEpoch(bitisMs);
      _bitis = bitis;
      calisiyor = true;
      _sureyiIsle(ref);
      if (!bitis.isAfter(ref)) {
        // Uygulama kapalıyken süre dolmuş: aşamayı bitmiş say.
        _zamanlayici?.cancel();
        calisiyor = false;
        _bitis = null;
        _sonKontrol = null;
        _fazGecisi();
      } else if (duraklatMs != null) {
        _kalanSn = (bitis.difference(ref).inMilliseconds / 1000).ceil();
        _bitis = null;
        calisiyor = false;
        _sonKontrol = null;
      }
    }

    if (calisiyor) {
      _zamanlayici?.cancel();
      _zamanlayici =
          Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    }
    await _kaydet();
  }

  /// Bildirimi sayacın gerçek durumuyla eşitler.
  void _bildirimleriYenile() {
    if (calisiyor) {
      if (kronometreModu) {
        Bildirim.kronGoster(DateTime.now().subtract(gecen));
      } else if (_bitis != null) {
        Bildirim.pomodoroKur(bitis: _bitis!, calisma: faz == Faz.calisma);
      }
    } else {
      Bildirim.iptal();
    }
  }

  Future<void> _kaydet() async {
    _sonYazma = DateTime.now();
    final p = await SharedPreferences.getInstance();
    await p.setString('z_sureler', json.encode(_sureler));
    await p.setString(
      'z_durum',
      json.encode({
        'kron': kronometreModu,
        'faz': faz.index,
        'tam': tamamlanan,
        'tur': _tur,
        'kalan': _kalanSn,
        'calisiyor': calisiyor,
        'son': _sonKontrol?.millisecondsSinceEpoch,
        'kronBirikmis': _kronBirikmis.inMilliseconds,
        'kronBas': _kronBaslangic?.millisecondsSinceEpoch,
        'bitis': _bitis?.millisecondsSinceEpoch,
      }),
    );
  }

  void _sureyiIsle(DateTime simdi) {
    final son = _sonKontrol;
    if (!calisiyor || son == null) return;
    _sonKontrol = simdi;
    if (!(kronometreModu || faz == Faz.calisma)) return;
    var bitis = simdi;
    if (!kronometreModu && _bitis != null && _bitis!.isBefore(simdi)) {
      bitis = _bitis!;
    }
    final ms = bitis.difference(son).inMilliseconds;
    if (ms <= 0) return;
    _kesirMs += ms;
    final sn = _kesirMs ~/ 1000;
    _kesirMs %= 1000;
    if (sn > 0) {
      final k = _gunAnahtari(simdi);
      _sureler[k] = (_sureler[k] ?? 0) + sn;
    }
  }

  void _tick() {
    final simdi = DateTime.now();
    _sureyiIsle(simdi);
    if (!kronometreModu && _bitis != null && !_bitis!.isAfter(simdi)) {
      final gec = simdi.difference(_bitis!) > const Duration(seconds: 3);
      _fazBitti(uyar: !gec);
      return;
    }
    if (simdi.difference(_sonYazma).inSeconds >= 30) _kaydet();
    notifyListeners();
  }

  Future<void> baslatDurdur() async {
    if (calisiyor) {
      _durdur();
    } else {
      await Bildirim.izinIste();
      _baslat();
    }
  }

  void _baslat() {
    final simdi = DateTime.now();
    if (kronometreModu) {
      _kronBaslangic = simdi;
    } else {
      if (_kalanSn <= 0) _kalanSn = faziSn;
      _bitis = simdi.add(Duration(seconds: _kalanSn));
    }
    _sonKontrol = simdi;
    calisiyor = true;
    _zamanlayici?.cancel();
    _zamanlayici =
        Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    if (kronometreModu) {
      Bildirim.kronGoster(simdi.subtract(_kronBirikmis));
    } else {
      Bildirim.pomodoroKur(bitis: _bitis!, calisma: faz == Faz.calisma);
    }
    _kaydet();
    notifyListeners();
  }

  void _durdur() {
    final simdi = DateTime.now();
    _sureyiIsle(simdi);
    if (kronometreModu) {
      if (_kronBaslangic != null) {
        _kronBirikmis += simdi.difference(_kronBaslangic!);
      }
      _kronBaslangic = null;
    } else {
      _kalanSn = kalanSn;
      _bitis = null;
    }
    calisiyor = false;
    _zamanlayici?.cancel();
    _zamanlayici = null;
    _sonKontrol = null;
    Bildirim.iptal();
    _kaydet();
    notifyListeners();
  }

  void _fazBitti({bool uyar = true}) {
    _zamanlayici?.cancel();
    _zamanlayici = null;
    calisiyor = false;
    _bitis = null;
    _sonKontrol = null;
    Bildirim.devamiKaldir();
    _fazGecisi();
    _kaydet();
    notifyListeners();
    if (uyar) _uyar();
  }

  void _fazGecisi() {
    if (faz == Faz.calisma) {
      tamamlanan++;
      _tur++;
      if (_tur >= uzunMolaAralik) {
        faz = Faz.uzunMola;
        _tur = 0;
      } else {
        faz = Faz.kisaMola;
      }
    } else {
      faz = Faz.calisma;
    }
    _kalanSn = faziSn;
  }

  Future<void> _uyar() async {
    for (var i = 0; i < 4; i++) {
      HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  void fazSec(Faz f) {
    if (calisiyor) _durdur();
    faz = f;
    _kalanSn = faziSn;
    _kaydet();
    notifyListeners();
  }

  void modSec(bool kron) {
    if (calisiyor) _durdur();
    kronometreModu = kron;
    _kaydet();
    notifyListeners();
  }

  void sifirla() {
    if (calisiyor) _durdur();
    if (kronometreModu) {
      _kronBirikmis = Duration.zero;
      turlar.clear();
    } else {
      _kalanSn = faziSn;
    }
    _kaydet();
    notifyListeners();
  }

  void turEkle() {
    final g = gecen;
    if (!kronometreModu || g == Duration.zero) return;
    turlar.insert(0, g);
    notifyListeners();
  }

  Future<void> ayarKaydet(int c, int k, int u, int a) async {
    if (calisiyor) _durdur();
    calismaDk = c;
    kisaMolaDk = k;
    uzunMolaDk = u;
    uzunMolaAralik = a;
    _kalanSn = faziSn;
    final p = await SharedPreferences.getInstance();
    await p.setInt('z_calisma', c);
    await p.setInt('z_kisa', k);
    await p.setInt('z_uzun', u);
    await p.setInt('z_aralik', a);
    notifyListeners();
  }
}

class ZamanlayiciSayfasi extends StatelessWidget {
  const ZamanlayiciSayfasi({super.key});

  String _saat(Duration d) {
    final s = d.inSeconds;
    final sa = s ~/ 3600;
    final dd = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return sa > 0 ? '$sa:$dd:$ss' : '$dd:$ss';
  }

  String _fazAdi(Faz f) {
    switch (f) {
      case Faz.calisma:
        return 'Çalışma';
      case Faz.kisaMola:
        return 'Kısa mola';
      case Faz.uzunMola:
        return 'Uzun mola';
    }
  }

  @override
  Widget build(BuildContext context) {
    final depo = ZamanDeposu.instance;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListenableBuilder(
        listenable: depo,
        builder: (context, _) {
          final tema = Theme.of(context);
          final kron = depo.kronometreModu;
          final kalan = depo.kalanSn;
          final toplam = depo.faziSn;
          final gecen = depo.gecen;
          final deger = kron
              ? (gecen.inMilliseconds % 60000) / 60000
              : (toplam == 0 ? 0.0 : kalan / toplam);
          final metin =
              kron ? _saat(gecen) : _saat(Duration(seconds: kalan));
          final altMetin = kron
              ? (depo.calisiyor ? 'Süre akıyor' : 'Hazır')
              : (depo.faz == Faz.calisma ? 'Odaklan' : 'Mola zamanı');

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Pomodoro')),
                        ButtonSegment(value: true, label: Text('Kronometre')),
                      ],
                      selected: {kron},
                      onSelectionChanged: (s) => depo.modSec(s.first),
                    ),
                  ),
                  if (!kron)
                    IconButton(
                      tooltip: 'Süre ayarları',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const _AyarSheet(),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (!kron)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final f in Faz.values)
                      ChoiceChip(
                        label: Text(_fazAdi(f)),
                        selected: depo.faz == f,
                        onSelected: (_) => depo.fazSec(f),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: deger.clamp(0.0, 1.0),
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          backgroundColor:
                              tema.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            metin,
                            style: const TextStyle(
                              fontSize: 48,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            altMetin,
                            style: tema.textTheme.bodyMedium?.copyWith(
                              color: tema.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Sıfırla',
                    onPressed: depo.sifirla,
                    icon: const Icon(Icons.refresh),
                  ),
                  const SizedBox(width: 16),
                  FilledButton.icon(
                    onPressed: depo.baslatDurdur,
                    icon: Icon(
                      depo.calisiyor ? Icons.pause : Icons.play_arrow,
                    ),
                    label: Text(
                      depo.calisiyor
                          ? 'Duraklat'
                          : (kron && gecen > Duration.zero
                              ? 'Devam'
                              : 'Başlat'),
                    ),
                  ),
                  if (kron) ...[
                    const SizedBox(width: 16),
                    IconButton.filledTonal(
                      tooltip: 'Tur ekle',
                      onPressed: depo.turEkle,
                      icon: const Icon(Icons.flag_outlined),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              if (!kron)
                Center(
                  child: Text(
                    'Biten pomodoro: ${depo.tamamlanan}',
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  'Bugün toplam çalışma: ${sureMetni(depo.gunSn(DateTime.now()))}',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (kron && depo.turlar.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Divider(),
                for (var i = 0; i < depo.turlar.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tur ${depo.turlar.length - i}'),
                        Text(_saat(depo.turlar[i])),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AyarSheet extends StatefulWidget {
  const _AyarSheet();

  @override
  State<_AyarSheet> createState() => _AyarSheetState();
}

class _AyarSheetState extends State<_AyarSheet> {
  late final TextEditingController _c1;
  late final TextEditingController _c2;
  late final TextEditingController _c3;
  late final TextEditingController _c4;
  String? _hata;

  @override
  void initState() {
    super.initState();
    final d = ZamanDeposu.instance;
    _c1 = TextEditingController(text: '${d.calismaDk}');
    _c2 = TextEditingController(text: '${d.kisaMolaDk}');
    _c3 = TextEditingController(text: '${d.uzunMolaDk}');
    _c4 = TextEditingController(text: '${d.uzunMolaAralik}');
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    _c4.dispose();
    super.dispose();
  }

  Widget _alan(TextEditingController c, String etiket, String sonek) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: etiket,
          suffixText: sonek,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  void _kaydet() {
    final c = int.tryParse(_c1.text.trim());
    final k = int.tryParse(_c2.text.trim());
    final u = int.tryParse(_c3.text.trim());
    final a = int.tryParse(_c4.text.trim());
    if (c == null ||
        k == null ||
        u == null ||
        c < 1 ||
        k < 1 ||
        u < 1 ||
        c > 180 ||
        k > 180 ||
        u > 180) {
      setState(() => _hata = 'Süreler 1 ile 180 dakika arasında olmalı.');
      return;
    }
    if (a == null || a < 2 || a > 10) {
      setState(() => _hata = 'Uzun mola aralığı 2 ile 10 tur arasında olmalı.');
      return;
    }
    ZamanDeposu.instance.ayarKaydet(c, k, u, a);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Süreleri sen belirle', style: tema.textTheme.titleMedium),
          const SizedBox(height: 16),
          _alan(_c1, 'Çalışma süresi', 'dk'),
          _alan(_c2, 'Kısa mola', 'dk'),
          _alan(_c3, 'Uzun mola', 'dk'),
          _alan(_c4, 'Uzun mola kaç turda bir', 'tur'),
          if (_hata != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _hata!,
                style: TextStyle(color: tema.colorScheme.error),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _kaydet,
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
    );
  }
}