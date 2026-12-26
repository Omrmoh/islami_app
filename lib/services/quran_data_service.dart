import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/surah.dart';

/// Surah metadata and the full Uthmani text, both bundled with the app.
class QuranDataService {
  QuranDataService._();
  static final QuranDataService instance = QuranDataService._();

  List<SurahMeta>? _meta;
  Map<String, dynamic>? _text;

  Future<List<SurahMeta>> loadSurahMeta() async {
    if (_meta != null) return _meta!;
    final raw = await rootBundle.loadString('assets/data/quran_meta.json');
    return _meta = (jsonDecode(raw) as List)
        .map((e) => SurahMeta.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Ayah>> loadSurahText(int surahNumber) async {
    _text ??= jsonDecode(
      await rootBundle.loadString('assets/data/quran_text.json', cache: false),
    ) as Map<String, dynamic>;
    final verses = (_text!['$surahNumber'] as List).cast<String>();
    return [
      for (int i = 0; i < verses.length; i++) Ayah(numberInSurah: i + 1, text: verses[i]),
    ];
  }
}
