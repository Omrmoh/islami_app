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

  Future<void> initNotifications() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _notifications.initialize(settings);
    _initialized = true;
  }

  List<PrayerEntry> calculateToday(CityPreset city) {
    final coords = Coordinates(city.lat, city.lng);
    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;

    final now = DateTime.now();
    final date = DateComponents(now.year, now.month, now.day);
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

  PrayerEntry nextPrayer(CityPreset city) {
    final now = DateTime.now();
    final today = calculateToday(city).where((e) => e.isFard).toList();
    for (final entry in today) {
      if (entry.time.isAfter(now)) return entry;
    }
    // Wrap to tomorrow's Fajr
    final tomorrow = now.add(const Duration(days: 1));
    final coords = Coordinates(city.lat, city.lng);
    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;
    final pt = PrayerTimes(
      coords,
      DateComponents(tomorrow.year, tomorrow.month, tomorrow.day),
      params,
    );
    return PrayerEntry(key: 'fajr', time: pt.fajr.toLocal(), isFard: true);
  }

  Future<void> scheduleDailyAdhan({
    required CityPreset city,
    required Map<String, bool> enabledPrayers,
    required bool isAr,
  }) async {
    await initNotifications();
    await _notifications.cancelAll();

    final entries = calculateToday(city).where((e) => e.isFard).toList();
    final now = DateTime.now();
    int id = 100;

    for (final entry in entries) {
      if (enabledPrayers[entry.key] == false) continue;
      DateTime scheduled = entry.time;
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      final name = _prayerLabel(entry.key, isAr);
      final title = isAr ? 'حان وقت صلاة $name' : 'Time for $name Prayer';
      final body = isAr ? 'حي على الصلاة • حي على الفلاح' : 'Allahu Akbar • Come to prayer';

      const androidDetails = AndroidNotificationDetails(
        'islami_adhan_channel',
        'Adhan Notifications',
        channelDescription: 'Local offline prayer time notifications',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        // To use a custom adhan.mp3, drop it in android/app/src/main/res/raw/adhan.mp3
        // and uncomment: sound: RawResourceAndroidNotificationSound('adhan'),
      );
      const iosDetails = DarwinNotificationDetails(presentSound: true);

      final tzTime = tz.TZDateTime.from(scheduled, tz.local);
      await _notifications.zonedSchedule(
        id++,
        title,
        body,
        tzTime,
        const NotificationDetails(android: androidDetails, iOS: iosDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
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
