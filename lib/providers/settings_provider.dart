import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/prayer_day.dart';
import '../services/prayer_service.dart';

class SettingsProvider extends ChangeNotifier {
  Locale _locale = const Locale('ar');
  ThemeMode _themeMode = ThemeMode.light;
  double _fontScale = 1.1; // Slightly larger default for elderly comfort
  String _cityId = 'cairo';
  Map<String, bool> _adhanEnabled = {
    'fajr': true,
    'dhuhr': true,
    'asr': true,
    'maghrib': true,
    'isha': true,
  };

  Locale get locale => _locale;
  bool get isAr => _locale.languageCode == 'ar';
  ThemeMode get themeMode => _themeMode;
  double get fontScale => _fontScale;
  String get cityId => _cityId;
  Map<String, bool> get adhanEnabled => _adhanEnabled;

  CityPreset get city => defaultCities.firstWhere(
        (c) => c.id == _cityId,
        orElse: () => defaultCities.first,
      );

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('lang') ?? 'ar';
    _locale = Locale(lang);
    final themeIndex = prefs.getInt('theme_mode') ?? ThemeMode.light.index;
    _themeMode = ThemeMode.values[themeIndex.clamp(0, 2)];
    _fontScale = prefs.getDouble('font_scale') ?? 1.1;
    _cityId = prefs.getString('city_id') ?? 'cairo';

    for (final key in _adhanEnabled.keys) {
      _adhanEnabled[key] = prefs.getBool('adhan_$key') ?? true;
    }
    notifyListeners();
    // Must not hold back the first frame.
    unawaited(_rescheduleAdhan());
  }

  Future<void> setLanguage(String code) async {
    _locale = Locale(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', code);
    notifyListeners();
    await _rescheduleAdhan();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
    notifyListeners();
  }

  Future<void> setFontScale(double scale) async {
    _fontScale = scale.clamp(0.95, 1.5);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_scale', _fontScale);
    notifyListeners();
  }

  Future<void> setCity(String cityId) async {
    _cityId = cityId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('city_id', cityId);
    notifyListeners();
    await _rescheduleAdhan();
  }

  Future<void> toggleAdhan(String prayerKey) async {
    final next = !(_adhanEnabled[prayerKey] ?? true);
    _adhanEnabled[prayerKey] = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_$prayerKey', next);
    notifyListeners();
    await _rescheduleAdhan();
  }

  Future<void> _rescheduleAdhan() async {
    try {
      await PrayerService.instance.scheduleDailyAdhan(
        city: city,
        enabledPrayers: _adhanEnabled,
        isAr: isAr,
      );
    } catch (_) {
      // Safe fallback on simulators/devices before notification permission granted
    }
  }
}
