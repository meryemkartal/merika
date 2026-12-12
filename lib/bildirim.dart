import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const String _portAdi = 'merika_zamanlayici';
const int _devamId = 1;
const int _bitisId = 2;

/// Bildirimdeki "Duraklat" butonuna basılınca ayrı bir isolate'te çalışır.
@pragma('vm:entry-point')
Future<void> bildirimArkaPlan(NotificationResponse yanit) async {
  if (yanit.actionId != 'duraklat') return;
  try {
    await FlutterLocalNotificationsPlugin().cancel(id: _bitisId);
  } catch (_) {}
  final port = IsolateNameServer.lookupPortByName(_portAdi);
  if (port != null) {
    port.send('duraklat');
  } else {
    // Uygulama kapalı: isteği kaydet, uygulama açılınca işlenir.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('z_duraklat', DateTime.now().millisecondsSinceEpoch);
      await FlutterLocalNotificationsPlugin().cancel(id: _devamId);
    } catch (_) {}
  }
}

class Bildirim {
  static final FlutterLocalNotificationsPlugin _p =
      FlutterLocalNotificationsPlugin();
  static bool _hazir = false;

  /// ZamanDeposu burayı doldurur: butona basılınca sayaç durur.
  static void Function()? onDuraklat;

  /// Bildirim sistemi hazır olunca çağrılır (sayaç bildirimini yeniler).
  static void Function()? onHazir;
  static bool get hazir => _hazir;

  static Future<void> baslat() async {
    try {
      tzdata.initializeTimeZones();

      final port = ReceivePort();
      IsolateNameServer.removePortNameMapping(_portAdi);
      IsolateNameServer.registerPortWithName(port.sendPort, _portAdi);
      port.listen((mesaj) {
        if (mesaj == 'duraklat') onDuraklat?.call();
      });

      await _p.initialize(
        settings: InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_bildirim'),
        ),
        onDidReceiveBackgroundNotificationResponse: bildirimArkaPlan,
      );
      _hazir = true;
      onHazir?.call();
    } catch (_) {}
  }

  static Future<void> izinIste() async {
    if (!_hazir) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('z_izin_soruldu') == true) return;
      await prefs.setBool('z_izin_soruldu', true);
      final a = _p.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await a?.requestNotificationsPermission();
    } catch (_) {}
  }

  static AndroidNotificationDetails _devamDetay({
    required bool gerisayim,
    required int when,
    int? timeoutMs,
  }) {
    return AndroidNotificationDetails(
      'zamanlayici_devam',
      'Çalışan zamanlayıcı',
      channelDescription: 'Zamanlayıcı çalışırken süreyi gösterir',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
      showWhen: true,
      usesChronometer: true,
      chronometerCountDown: gerisayim,
      when: when,
      timeoutAfter: timeoutMs,
      actions: [AndroidNotificationAction('duraklat', 'Duraklat')],
    );
  }

  static Future<void> pomodoroKur({
    required DateTime bitis,
    required bool calisma,
  }) async {
    if (!_hazir) return;
    final kalanMs = bitis.difference(DateTime.now()).inMilliseconds;
    if (kalanMs <= 0) return;
    try {
      await _p.show(
        id: _devamId,
        title: calisma ? 'Çalışma zamanı' : 'Mola zamanı',
        body: 'Pomodoro devam ediyor',
        notificationDetails: NotificationDetails(
          android: _devamDetay(
            gerisayim: true,
            when: bitis.millisecondsSinceEpoch,
            timeoutMs: kalanMs,
          ),
        ),
      );
    } catch (_) {}
    await _bitisKur(bitis, calisma);
  }

  static Future<void> kronGoster(DateTime efektifBaslangic) async {
    if (!_hazir) return;
    try {
      await _p.show(
        id: _devamId,
        title: 'Kronometre',
        body: 'Süre akıyor',
        notificationDetails: NotificationDetails(
          android: _devamDetay(
            gerisayim: false,
            when: efektifBaslangic.millisecondsSinceEpoch,
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> _bitisKur(DateTime bitis, bool calisma) async {
    final zaman = tz.TZDateTime.from(bitis, tz.UTC);
    final detay = NotificationDetails(
      android: AndroidNotificationDetails(
        'zamanlayici_bitis',
        'Süre bitti uyarısı',
        channelDescription: 'Süre dolunca bildirim ve titreşim',
        importance: Importance.high,
        priority: Priority.high,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 600, 250, 600, 250, 600]),
        playSound: true,
        category: AndroidNotificationCategory.alarm,
      ),
    );
    final baslik = calisma ? 'Çalışma süresi bitti' : 'Mola bitti';
    final govde = calisma ? 'Mola zamanı.' : 'Yeni tura başlayabilirsin.';
    try {
      await _p.zonedSchedule(
        id: _bitisId,
        scheduledDate: zaman,
        notificationDetails: detay,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        title: baslik,
        body: govde,
      );
    } catch (_) {
      try {
        await _p.zonedSchedule(
          id: _bitisId,
          scheduledDate: zaman,
          notificationDetails: detay,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: baslik,
          body: govde,
        );
      } catch (_) {}
    }
  }

  static Future<void> devamiKaldir() async {
    if (!_hazir) return;
    try {
      await _p.cancel(id: _devamId);
    } catch (_) {}
  }

  static Future<void> iptal() async {
    if (!_hazir) return;
    try {
      await _p.cancel(id: _devamId);
      await _p.cancel(id: _bitisId);
    } catch (_) {}
  }
}