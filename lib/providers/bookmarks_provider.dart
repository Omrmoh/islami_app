import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BookmarksProvider extends ChangeNotifier {
  int _lastSurah = 1;
  String? _bookmarkedBookEntry;

  int get lastSurah => _lastSurah;
  String? get bookmarkedBookEntry => _bookmarkedBookEntry;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lastSurah = prefs.getInt('last_surah') ?? 1;
    _bookmarkedBookEntry = prefs.getString('bookmarked_book_entry');
    notifyListeners();
  }

  Future<void> saveLastSurah(int surahNumber) async {
    _lastSurah = surahNumber;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_surah', surahNumber);
    notifyListeners();
  }

  Future<void> saveBookBookmark(String key) async {
    _bookmarkedBookEntry = key;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bookmarked_book_entry', key);
    notifyListeners();
  }
}
