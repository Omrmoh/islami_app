import 'package:adhan/adhan.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/prayer_day.dart';

/// Offline astronomical prayer times calculation (zero internet required)
/// + local Adhan notification scheduler for the 5 daily prayers.
class PrayerService {
  PrayerService._();
  static final PrayerService instance = PrayerService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  int _scheduleRun = 0;

  Future<void> initNotifications() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('ic_notification');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _notifications.initialize(settings);
    _initialized = true;
  }

  /// Android 13+ shows no notification at all until the user grants this.
  Future<void> requestPermission() async {
    await initNotifications();
    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Stops an adhan that is sounding right now by dismissing the shown
  /// notification. Leaves the prayers still scheduled ahead untouched.
  Future<void> stopActiveAdhan() async {
    await initNotifications();
    final android = _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final active = await android?.getActiveNotifications() ?? const [];
    for (final n in active) {
      final nid = n.id;
      if (nid != null) await _notifications.cancel(nid);
    }
  }

  List<PrayerEntry> calculateToday(CityPreset city) => calculateFor(city, DateTime.now());

  List<PrayerEntry> calculateFor(CityPreset city, DateTime day) {
    final coords = Coordinates(city.lat, city.lng);
    final params = _methodFor(city).getParameters();
    params.madhab = Madhab.shafi;

    final date = DateComponents(day.year, day.month, day.day);
    final pt = PrayerTimes(coords, date, params);

    return [
      PrayerEntry(key: 'fajr', time: pt.fajr.toLocal(), isFard: true),
      PrayerEntry(key: 'sunrise', time: pt.sunrise.toLocal(), isFard: false),
      PrayerEntry(key: 'dhuhr', time: pt.dhuhr.toLocal(), isFard: true),
      PrayerEntry(key: 'asr', time: pt.asr.toLocal(), isFard: true),
      PrayerEntry(key: 'maghrib', time: pt.maghrib.toLocal(), isFard: true),
      PrayerEntry(key: 'isha', time: pt.isha.toLocal(), isFard: true),
    ];
  }

  /// Each country announces its prayers by its own calculation authority.
  CalculationMethod _methodFor(CityPreset city) => switch (city.id) {
        'makkah' || 'madinah' || 'riyadh' => CalculationMethod.umm_al_qura,
        'dubai' => CalculationMethod.dubai,
        'london' => CalculationMethod.muslim_world_league,
        _ => CalculationMethod.egyptian,
      };

  PrayerEntry nextPrayer(CityPreset city) {
    final now = DateTime.now();
    final today = calculateToday(city).where((e) => e.isFard).toList();
    for (final entry in today) {
      if (entry.time.isAfter(now)) return entry;
    }
    return calculateFor(city, DateTime(now.year, now.month, now.day + 1)).first;
  }

  /// Days scheduled ahead with their own times; refreshed on every app start.
  /// 12 days x 5 prayers stays below the iOS limit of 64 pending notifications.
  static const int _daysAhead = 12;

  /// Delivered adhan notifications clear themselves after this long so they
  /// don't pile up in the shade (the sound has long finished by then).
  static const Duration _notificationTimeout = Duration(minutes: 30);

  Future<void> scheduleDailyAdhan({
    required CityPreset city,
    required Map<String, bool> enabledPrayers,
    required bool isAr,
  }) async {
    final run = ++_scheduleRun;
    await initNotifications();
    await _notifications.cancelAll();

    final android = _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    // Android never changes the sound of an existing channel, so the old one is replaced.
    await android?.deleteNotificationChannel('islami_adhan_channel');
    // Inexact alarms can arrive several minutes late while the phone is asleep.
    final canBeExact = await android?.canScheduleExactNotifications() ?? false;

    final now = DateTime.now();
    final entries = [
      for (int d = 0; d < _daysAhead; d++)
        ...calculateFor(city, DateTime(now.year, now.month, now.day + d)).where((e) => e.isFard),
    ];
    int id = 100;

    for (final entry in entries) {
      // A newer request (city or toggle change) replaced this one.
      if (run != _scheduleRun) return;
      if (enabledPrayers[entry.key] == false) continue;
      final scheduled = entry.time;
      if (!scheduled.isAfter(now)) continue;

      final name = _prayerLabel(entry.key, isAr);
      final title = isAr ? 'حان وقت صلاة $name' : 'Time for $name Prayer';
      final body = isAr ? 'حي على الصلاة • حي على الفلاح' : 'Allahu Akbar • Come to prayer';

      final androidDetails = AndroidNotificationDetails(
        'islami_adhan_makkah',
        'الأذان',
        channelDescription: 'Adhan at prayer times',
        importance: Importance.max,
        priority: Priority.high,
        // android/app/src/main/res/raw/adhan.mp3, stops when the notification is dismissed
        sound: const RawResourceAndroidNotificationSound('adhan'),
        // Auto-clear the notification after a while so they don't accumulate.
        timeoutAfter: _notificationTimeout.inMilliseconds,
        // A one-tap "Stop adhan" button right on the notification.
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            'stop_adhan',
            isAr ? 'إيقاف الأذان' : 'Stop adhan',
            cancelNotification: true,
          ),
        ],
      );
      // ios/Runner/adhan.caf. iOS plays at most 30 seconds, so it holds the opening takbirs.
      const iosDetails = DarwinNotificationDetails(presentSound: true, sound: 'adhan.caf');

      final tzTime = tz.TZDateTime.from(scheduled, tz.local);
      await _notifications.zonedSchedule(
        id++,
        title,
        body,
        tzTime,
        NotificationDetails(android: androidDetails, iOS: iosDetails),
        androidScheduleMode: canBeExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  String _prayerLabel(String key, bool isAr) {
    switch (key) {
      case 'fajr':
        return isAr ? 'الفجر' : 'Fajr';
      case 'dhuhr':
        return isAr ? 'الظهر' : 'Dhuhr';
      case 'asr':
        return isAr ? 'العصر' : 'Asr';
      case 'maghrib':
        return isAr ? 'المغرب' : 'Maghrib';
      case 'isha':
        return isAr ? 'العشاء' : 'Isha';
      default:
        return key;
    }
  }
}
