import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islami/models/book_models.dart';
import 'package:islami/models/prayer_day.dart';
import 'package:islami/services/books_service.dart';
import 'package:islami/services/bundled_audio_service.dart';
import 'package:islami/services/prayer_service.dart';
import 'package:islami/services/quran_data_service.dart';
import 'package:islami/utils/arabic_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('offline content', () {
    test('full Quran text is bundled and matches the surah index', () async {
      final surahs = await QuranDataService.instance.loadSurahMeta();
      expect(surahs.length, 114);
      var total = 0;
      for (final s in surahs) {
        final ayahs = await QuranDataService.instance.loadSurahText(s.number);
        expect(ayahs.length, s.ayahCount, reason: s.nameEn);
        expect(ayahs.every((a) => a.text.trim().isNotEmpty), isTrue);
        // Open tanween must use its Unicode code points, not the look-alikes of one font.
        expect(ayahs.any((a) => a.text.contains(RegExp('[\u0656\u0657\u065E]'))), isFalse);
        total += ayahs.length;
      }
      expect(total, 6236);
    });

    for (final reciter in ReciterId.values) {
      test('all 114 surahs are bundled for ${reciter.nameEn}', () async {
        await BundledAudioService.instance.init();
        final missing = [
          for (var i = 1; i <= 114; i++)
            if (!BundledAudioService.instance.hasSurah(reciter, i)) i,
        ];
        expect(missing, isEmpty);
      });
    }

    test('morning and evening adhkar recordings are bundled', () async {
      final audio = BundledAudioService.instance;
      await audio.init();
      expect(audio.adhkarSource(isMorning: true), isNotNull);
      expect(audio.adhkarSource(isMorning: false), isNotNull);
    });

    test('both books are bundled in full', () async {
      Future<Map<String, dynamic>> load(String name) async =>
          jsonDecode(await rootBundle.loadString('assets/data/$name.json')) as Map<String, dynamic>;
      final riyad = IslamicBook.fromJson('riyad', await load('riyad_al_salihin'));
      expect(riyad.chapters.expand((c) => c.items).length, 1896);
      final maqalid = IslamicBook.fromJson('maqalid', await load('maqalid'));
      expect(maqalid.chapters.length, 12);
      expect(maqalid.chapters.expand((c) => c.items).length, 292);
    });

    test('search ignores diacritics and hamza forms', () {
      expect(normalizeArabic('إِنَّ اللَّهَ'), normalizeArabic('ان الله'));
      expect(normalizeArabic('الْقُرْآنُ'), normalizeArabic('القران'));
      expect(normalizeArabic('٢٨٦'), '286');
    });

    test('written adhkar load', () async {
      final adhkar = await BooksService.instance.loadAdhkar();
      expect(adhkar['morning'], isNotEmpty);
      expect(adhkar['evening'], isNotEmpty);
    });

    test('Saudi cities follow Umm al-Qura: isha is 90 minutes after maghrib', () {
      final makkah = defaultCities.firstWhere((c) => c.id == 'makkah');
      final times = {
        for (final e in PrayerService.instance.calculateFor(makkah, DateTime(2026, 12, 26)))
          e.key: e.time,
      };
      expect(times['isha']!.difference(times['maghrib']!).inMinutes, 90);
    });

    test('a book file without text is rejected', () {
      final empty = IslamicBook.fromJson('riyad', {
        'chapters': [
          {'id': '1', 'titleAr': 'باب', 'items': []},
        ],
      });
      expect(empty.chapters, isEmpty);
    });

    test('prayer times are in order for every city', () {
      for (final city in defaultCities) {
        final times = PrayerService.instance.calculateFor(city, DateTime(2026, 12, 26));
        for (var i = 1; i < times.length; i++) {
          expect(times[i].time.isAfter(times[i - 1].time), isTrue, reason: city.id);
        }
      }
    });
  });
}
