import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef MushafPlace = ({int surah, int ayah});

/// Where the reader stopped in the Mushaf. Every surah keeps its own place, so opening
/// a short surah never loses the place in a long one.
class BookmarksProvider extends ChangeNotifier {
  final Map<int, int> _stoppedAt = {};
  int? _lastSurah;
  MushafPlace? _bookmark;

  /// The place saved automatically in the surah read most recently.
  MushafPlace? get lastRead =>
      _lastSurah == null ? null : (surah: _lastSurah!, ayah: ayahIn(_lastSurah!));

  /// The place the reader marked by hand; only another mark replaces it.
  MushafPlace? get bookmark => _bookmark;

  int ayahIn(int surah) => _stoppedAt[surah] ?? 1;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lastSurah = prefs.getInt('mushaf_last_read');
    final places = jsonDecode(prefs.getString('mushaf_places') ?? '{}') as Map<String, dynamic>;
    _stoppedAt
      ..clear()
      ..addAll({for (final e in places.entries) int.parse(e.key): e.value as int});
    final marked = prefs.getInt('last_surah');
    _bookmark = marked == null ? null : (surah: marked, ayah: prefs.getInt('last_ayah') ?? 1);
    notifyListeners();
  }

  Future<void> saveBookmark(MushafPlace place) async {
    _bookmark = place;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_surah', place.surah);
    await prefs.setInt('last_ayah', place.ayah);
  }

  Future<void> saveLastRead(MushafPlace place) async {
    if (lastRead == place) return;
    _stoppedAt[place.surah] = place.ayah;
    _lastSurah = place.surah;
    await _saveLastRead();
  }

  /// The surah was read to its end: next time it opens from the start, and reading
  /// continues with the surah after it.
  Future<void> finishSurah(int surah) async {
    _stoppedAt.remove(surah);
    _lastSurah = surah < 114 ? surah + 1 : null;
    await _saveLastRead();
  }

  Future<void> _saveLastRead() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'mushaf_places',
      jsonEncode({for (final e in _stoppedAt.entries) '${e.key}': e.value}),
    );
    if (_lastSurah == null) {
      await prefs.remove('mushaf_last_read');
    } else {
      await prefs.setInt('mushaf_last_read', _lastSurah!);
    }
  }
}
