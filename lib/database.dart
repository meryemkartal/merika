import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  static const _yksOnek = 'YKS TYT+AYT ';
  static const _ydtOnek = 'YKS TYT+YDT ';

  /// Seçilen sınavın veritabanındaki grup adlarını verir.
  /// Örn. 'YKS TYT+AYT SAY' -> ['YKS TYT', 'YKS AYT SAY'].
  static List<String> sinavGruplari(String sinav) {
    if (sinav.startsWith(_yksOnek)) {
      return ['YKS TYT', 'YKS AYT ${sinav.substring(_yksOnek.length)}'];
    }
    if (sinav.startsWith(_ydtOnek)) {
      return ['YKS TYT', 'YKS YDT ${sinav.substring(_ydtOnek.length)}'];
    }
    if (sinav.startsWith('ÖABT ')) {
      return ['AGS', sinav]; // ÖABT adayı AGS konularını da görür
    }
    return [sinav];
  }

  static String _yer(int n) => List.filled(n, '?').join(',');

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = kIsWeb ? 'merika.db' : join(await getDatabasesPath(), 'merika.db');
    return openDatabase(
      path,
      version: 7,
      onCreate: (db, version) => _tablolariOlustur(db),
      onUpgrade: (db, eskiVersiyon, yeniVersiyon) async {
        // Veri silinmez. Şema değişikliği gerektiğinde version'ı artırıp
        // buraya adım adım ekle.
        if (eskiVersiyon < 4) {
          await db.execute(
            'ALTER TABLE konular ADD COLUMN sira INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (eskiVersiyon < 5) {
          await db.execute(
            "ALTER TABLE konular ADD COLUMN grup TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            'ALTER TABLE calisma_kayitlari '
            'ADD COLUMN bos INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (eskiVersiyon < 6) {
          await _hizliNotTablosu(db); // sayfa sütunu zaten içinde
        } else if (eskiVersiyon < 7) {
          await db.execute(
            "ALTER TABLE hizli_notlar ADD COLUMN sayfa TEXT NOT NULL DEFAULT 'duz'",
          );
        }
      },
    );
  }

  Future<void> _hizliNotTablosu(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS hizli_notlar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tur TEXT NOT NULL,
        baslik TEXT NOT NULL DEFAULT '',
        icerik TEXT NOT NULL DEFAULT '',
        sayfa TEXT NOT NULL DEFAULT 'duz',
        olusturma TEXT NOT NULL,
        guncelleme TEXT NOT NULL
      )
    ''');
  }

  Future<void> _tablolariOlustur(Database db) async {
    await _hizliNotTablosu(db);
    await db.execute('''
      CREATE TABLE konular (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sinav TEXT NOT NULL,
        ders TEXT NOT NULL,
        ad TEXT NOT NULL,
        sira INTEGER NOT NULL DEFAULT 0,
        grup TEXT NOT NULL DEFAULT '',
        ilerleme INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE calisma_kayitlari (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tarih TEXT NOT NULL,
        konu_id INTEGER NOT NULL,
        cozulen INTEGER NOT NULL,
        dogru INTEGER NOT NULL,
        yanlis INTEGER NOT NULL,
        bos INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (konu_id) REFERENCES konular (id)
      )
    ''');
    await db.execute('''
      CREATE TABLE soru_notlari (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tarih TEXT NOT NULL,
        konu_id INTEGER NOT NULL,
        foto_yolu TEXT NOT NULL,
        aciklama TEXT,
        cozuldu INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (konu_id) REFERENCES konular (id)
      )
    ''');
  }

  /// Müfredat dosyalarını veritabanıyla eşitler. Veri kaybetmez:
  /// - JSON'da olup veritabanında olmayan konuları ekler,
  /// - olanların sırasını günceller,
  /// - "eski" ile belirtilen adları yeni konuya taşır (ilerleme ve kayıtlar korunur),
  /// - hiçbir kaydı/ilerlemesi olmayan artık konuları siler.
  Future<void> mufredatiYukle() async {
    final db = await database;

    final mevcut = await db.query(
      'konular',
      columns: ['id', 'sinav', 'ders', 'ad', 'sira', 'ilerleme', 'grup'],
    );
    final idler = <String, int>{};
    final satirlar = <int, Map<String, int>>{};
    final grupBilgi = <int, String>{};
    for (final k in mevcut) {
      final id = k['id'] as int;
      idler['${k['sinav']}|${k['ders']}|${k['ad']}'] = id;
      satirlar[id] = {
        'sira': k['sira'] as int,
        'ilerleme': k['ilerleme'] as int,
      };
      grupBilgi[id] = (k['grup'] as String?) ?? '';
    }

    final kayitli = <int>{};
    for (final tablo in const ['calisma_kayitlari', 'soru_notlari']) {
      final r = await db.rawQuery('SELECT DISTINCT konu_id AS k FROM $tablo');
      for (final s in r) {
        kayitli.add(s['k'] as int);
      }
    }

    final siraSayaci = <String, int>{};
    final islenenSinavlar = <String>{};
    final kullanilan = <int>{};

    await db.transaction((txn) async {
      for (final dosya in const [
        'assets/mufredat.json',
        'assets/mufredat_yks.json',
      ]) {
        final metin = await rootBundle.loadString(dosya);
        final List gruplar = json.decode(metin) as List;

        for (final g in gruplar) {
          for (final sinavDeger in g['sinavlar'] as List) {
            final sinav = sinavDeger as String;
            islenenSinavlar.add(sinav);
            for (final d in g['dersler'] as List) {
              final ders = d['ders'] as String;
              for (final konuDeger in d['konular'] as List) {
                late final String konu;
                var eski = <String>[];
                var grup = '';
                if (konuDeger is String) {
                  konu = konuDeger;
                } else {
                  final m = konuDeger as Map;
                  konu = m['ad'] as String;
                  eski = ((m['eski'] as List?) ?? const []).cast<String>();
                  grup = (m['grup'] as String?) ?? '';
                }
                final sira = (siraSayaci[sinav] ?? 0) + 1;
                siraSayaci[sinav] = sira;

                final anahtar = '$sinav|$ders|$konu';
                int? bulunan = idler[anahtar];

                final birlesen = <int>[];
                for (final e in eski) {
                  final eAnahtar =
                      '$sinav|${e.contains('|') ? e : '$ders|$e'}';
                  final eid = idler[eAnahtar];
                  if (eid != null && eid != bulunan && !birlesen.contains(eid)) {
                    birlesen.add(eid);
                  }
                }

                late final int id;
                if (bulunan == null) {
                  if (birlesen.isNotEmpty) {
                    id = birlesen.removeAt(0);
                    await txn.update(
                      'konular',
                      {'ders': ders, 'ad': konu, 'sira': sira, 'grup': grup},
                      where: 'id = ?',
                      whereArgs: [id],
                    );
                    idler.removeWhere((_, v) => v == id);
                    idler[anahtar] = id;
                    satirlar[id]!['sira'] = sira;
                    grupBilgi[id] = grup;
                  } else {
                    id = await txn.insert('konular', {
                      'sinav': sinav,
                      'ders': ders,
                      'ad': konu,
                      'sira': sira,
                      'grup': grup,
                      'ilerleme': 0,
                    });
                    idler[anahtar] = id;
                    satirlar[id] = {'sira': sira, 'ilerleme': 0};
                    grupBilgi[id] = grup;
                  }
                } else {
                  id = bulunan;
                  if (satirlar[id]!['sira'] != sira || grupBilgi[id] != grup) {
                    await txn.update(
                      'konular',
                      {'sira': sira, 'grup': grup},
                      where: 'id = ?',
                      whereArgs: [id],
                    );
                    satirlar[id]!['sira'] = sira;
                    grupBilgi[id] = grup;
                  }
                }

                for (final b in birlesen) {
                  await txn.update(
                    'calisma_kayitlari',
                    {'konu_id': id},
                    where: 'konu_id = ?',
                    whereArgs: [b],
                  );
                  await txn.update(
                    'soru_notlari',
                    {'konu_id': id},
                    where: 'konu_id = ?',
                    whereArgs: [b],
                  );
                  final bi = satirlar[b]!['ilerleme']!;
                  if (bi > satirlar[id]!['ilerleme']!) {
                    satirlar[id]!['ilerleme'] = bi;
                    await txn.update(
                      'konular',
                      {'ilerleme': bi},
                      where: 'id = ?',
                      whereArgs: [id],
                    );
                  }
                  await txn.delete('konular', where: 'id = ?', whereArgs: [b]);
                  idler.removeWhere((_, v) => v == b);
                  satirlar.remove(b);
                }
                kullanilan.add(id);
              }
            }
          }
        }
      }

      // Artık konular: kaydı ve ilerlemesi yoksa sil.
      for (final k in mevcut) {
        final id = k['id'] as int;
        final satir = satirlar[id];
        if (satir == null) continue;
        if (!islenenSinavlar.contains(k['sinav'])) continue;
        if (kullanilan.contains(id) || kayitli.contains(id)) continue;
        if (satir['ilerleme'] != 0) continue;
        await txn.delete('konular', where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  Future<List<Map<String, Object?>>> konulariGetir({
    required String sinav,
  }) async {
    final db = await database;
    final gruplar = sinavGruplari(sinav);
    final satirlar = await db.query(
      'konular',
      where: 'sinav IN (${_yer(gruplar.length)})',
      whereArgs: gruplar,
    );
    final sirali = [...satirlar];
    sirali.sort((a, b) {
      final g = gruplar
          .indexOf(a['sinav'] as String)
          .compareTo(gruplar.indexOf(b['sinav'] as String));
      if (g != 0) return g;
      final s = (a['sira'] as int).compareTo(b['sira'] as int);
      if (s != 0) return s;
      return (a['id'] as int).compareTo(b['id'] as int);
    });
    return sirali;
  }

  Future<void> calismaEkle({
    required int konuId,
    required int dogru,
    required int yanlis,
    int bos = 0,
  }) async {
    final db = await database;
    final bugun = DateTime.now().toIso8601String().substring(0, 10);
    await db.insert('calisma_kayitlari', {
      'tarih': bugun,
      'konu_id': konuId,
      'cozulen': dogru + yanlis + bos,
      'dogru': dogru,
      'yanlis': yanlis,
      'bos': bos,
    });
  }

  Future<void> ilerlemeGuncelle(int konuId, int ilerleme) async {
    final db = await database;
    await db.update(
      'konular',
      {'ilerleme': ilerleme},
      where: 'id = ?',
      whereArgs: [konuId],
    );
  }

  Future<int> bugunCozulen(String sinav) async {
    final db = await database;
    final gruplar = sinavGruplari(sinav);
    final bugun = DateTime.now().toIso8601String().substring(0, 10);
    final sonuc = await db.rawQuery(
      'SELECT SUM(c.cozulen) AS toplam FROM calisma_kayitlari c '
      'JOIN konular k ON k.id = c.konu_id '
      'WHERE c.tarih = ? AND k.sinav IN (${_yer(gruplar.length)})',
      [bugun, ...gruplar],
    );
    return (sonuc.first['toplam'] as int?) ?? 0;
  }

  Future<int> bugunBos(String sinav) async {
    final db = await database;
    final gruplar = sinavGruplari(sinav);
    final bugun = DateTime.now().toIso8601String().substring(0, 10);
    final sonuc = await db.rawQuery(
      'SELECT SUM(c.bos) AS toplam FROM calisma_kayitlari c '
      'JOIN konular k ON k.id = c.konu_id '
      'WHERE c.tarih = ? AND k.sinav IN (${_yer(gruplar.length)})',
      [bugun, ...gruplar],
    );
    return (sonuc.first['toplam'] as int?) ?? 0;
  }

  // ---- Notlarım (hızlı notlar: yazılı / kalemli) ----

  Future<List<Map<String, Object?>>> hizliNotlariGetir() async {
    final db = await database;
    return db.query('hizli_notlar', orderBy: 'guncelleme DESC, id DESC');
  }

  Future<int> hizliNotEkle(String tur) async {
    final db = await database;
    final simdi = DateTime.now().toIso8601String();
    return db.insert('hizli_notlar', {
      'tur': tur,
      'baslik': '',
      'icerik': '',
      'olusturma': simdi,
      'guncelleme': simdi,
    });
  }

  Future<void> hizliNotGuncelle(
    int id,
    String baslik,
    String icerik, {
    String? sayfa,
  }) async {
    final db = await database;
    await db.update(
      'hizli_notlar',
      {
        'baslik': baslik,
        'icerik': icerik,
        'guncelleme': DateTime.now().toIso8601String(),
        'sayfa': ?sayfa,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> hizliNotSil(int id) async {
    final db = await database;
    await db.delete('hizli_notlar', where: 'id = ?', whereArgs: [id]);
  }

  /// Hiçbir şey yazılmadan bırakılan boş notları temizler.
  Future<void> hizliBosTemizle() async {
    final db = await database;
    await db.delete(
      'hizli_notlar',
      where: "TRIM(baslik) = '' AND (TRIM(icerik) = '' OR icerik = ?)",
      whereArgs: ['{"s":[]}'],
    );
  }

  Future<void> notEkle({
    required int konuId,
    required String fotoYolu,
    String aciklama = '',
  }) async {
    final db = await database;
    await db.insert('soru_notlari', {
      'tarih': DateTime.now().toIso8601String().substring(0, 10),
      'konu_id': konuId,
      'foto_yolu': fotoYolu,
      'aciklama': aciklama,
      'cozuldu': 0,
    });
  }

  Future<List<Map<String, Object?>>> notlariGetir({
    required String sinav,
  }) async {
    final db = await database;
    final gruplar = sinavGruplari(sinav);
    return db.rawQuery(
      '''
      SELECT n.id, n.tarih, n.foto_yolu, n.aciklama, n.cozuldu,
             k.ad AS konu_ad, k.ders AS ders
      FROM soru_notlari n
      JOIN konular k ON k.id = n.konu_id
      WHERE k.sinav IN (${_yer(gruplar.length)})
      ORDER BY n.tarih DESC, n.id DESC
      ''',
      gruplar,
    );
  }

  Future<void> notCozuldu(int id, bool cozuldu) async {
    final db = await database;
    await db.update(
      'soru_notlari',
      {'cozuldu': cozuldu ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> notSil(int id) async {
    final db = await database;
    await db.delete('soru_notlari', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> calismalariGetir({
    required String sinav,
    required String baslangic,
  }) async {
    final db = await database;
    final gruplar = sinavGruplari(sinav);
    return db.rawQuery(
      '''
      SELECT c.tarih AS tarih, k.ders AS ders,
             SUM(c.cozulen) AS cozulen,
             SUM(c.dogru) AS dogru,
             SUM(c.yanlis) AS yanlis,
             SUM(c.bos) AS bos
      FROM calisma_kayitlari c
      JOIN konular k ON k.id = c.konu_id
      WHERE k.sinav IN (${_yer(gruplar.length)}) AND c.tarih >= ?
      GROUP BY c.tarih, k.ders
      ORDER BY c.tarih
      ''',
      [...gruplar, baslangic],
    );
  }
}