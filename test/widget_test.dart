import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islami/l10n/app_strings.dart';
import 'package:islami/models/book_models.dart';
import 'package:islami/models/prayer_day.dart';
import 'package:islami/providers/bookmarks_provider.dart';
import 'package:islami/providers/settings_provider.dart';
import 'package:islami/screens/quran_reader_screen.dart';
import 'package:islami/services/books_service.dart';
import 'package:islami/services/bundled_audio_service.dart';
import 'package:islami/services/prayer_service.dart';
import 'package:islami/services/quran_data_service.dart';
import 'package:islami/utils/arabic_search.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  group('reading place', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<BookmarksProvider> reopen() async {
      final places = BookmarksProvider();
      await places.load();
      return places;
    }

    test('every surah keeps its own place, also after a restart', () async {
      final places = await reopen();
      expect(places.lastRead, isNull);
      await places.saveLastRead((surah: 2, ayah: 120));
      await places.saveLastRead((surah: 18, ayah: 10));
      final saved = await reopen();
      expect(saved.lastRead, (surah: 18, ayah: 10));
      expect(saved.ayahIn(2), 120);
    });

    test('a finished surah starts over and hands over to the next one', () async {
      final places = await reopen();
      await places.saveLastRead((surah: 18, ayah: 100));
      await places.finishSurah(18);
      final saved = await reopen();
      expect(saved.ayahIn(18), 1);
      expect(saved.lastRead, (surah: 19, ayah: 1));
    });

    test('a bookmark stays until another one is saved', () async {
      final places = await reopen();
      await places.saveBookmark((surah: 2, ayah: 45));
      await places.saveLastRead((surah: 2, ayah: 60));
      expect((await reopen()).bookmark, (surah: 2, ayah: 45));
    });

    testWidgets('the Mushaf opens on the saved ayah and follows scrolling', (tester) async {
      final surah = await tester.runAsync(() async {
        // Only read the assets here: inside the test's fake clock they never arrive.
        await QuranDataService.instance.loadSurahText(2);
        return (await QuranDataService.instance.loadSurahMeta())[1];
      });
      final places = BookmarksProvider();
      Future<void> open(int ayah) async {
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider.value(value: places),
          ],
          child: MaterialApp(
            home: SurahReadingPage(key: UniqueKey(), surah: surah!, startAyah: ayah),
          ),
        ));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<int> markedAyah() async {
        await tester.tap(find.byTooltip(const AppStrings('en').bookmark));
        await tester.pump();
        return places.bookmark!.ayah;
      }

      for (final ayah in [1, 3, 120, 150, 255, 282]) {
        await open(ayah);
        expect(await markedAyah(), ayah);
      }

      await open(150);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2500));
      await tester.pump(const Duration(seconds: 1));
      expect(places.lastRead!.surah, 2);
      expect(places.lastRead!.ayah, greaterThan(150));
      final forward = places.lastRead!.ayah;
      await open(forward);
      expect(await markedAyah(), forward);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
      await tester.pump(const Duration(seconds: 1));
      expect(places.lastRead!.ayah, lessThan(150));

      // Reaching the end hands over to the next surah.
      await open(282);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
      await tester.pump(const Duration(seconds: 1));
      expect(places.lastRead, (surah: 3, ayah: 1));
      expect(places.ayahIn(2), 1);

      // Larger text keeps the same ayah on top.
      await open(200);
      await tester.tap(find.byIcon(Icons.text_increase));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(await markedAyah(), 200);
    });
  });

  group('swiping the Mushaf', () {
    testWidgets('turns to the next and previous surah', (tester) async {
      SharedPreferences.setMockInitialValues({});
      // Warm the caches so the reading page loads synchronously under the fake clock.
      final metas = (await tester.runAsync(() async {
        for (final n in [1, 2, 3]) {
          await QuranDataService.instance.loadSurahText(n);
        }
        return QuranDataService.instance.loadSurahMeta();
      }))!;
      final places = BookmarksProvider();

      Future<void> open(int index) async {
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider.value(value: places),
          ],
          child: MaterialApp(
            home: SurahReadingPage(key: UniqueKey(), surah: metas[index]),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      String titleOf(int index) => metas[index].nameEn; // en by default in tests

      await open(1); // surah 2
      expect(find.text(titleOf(1)), findsOneWidget);

      // Swipe left -> the next surah.
      await tester.fling(find.byType(CustomScrollView), const Offset(-500, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text(titleOf(2)), findsOneWidget);

      // Swipe right -> the previous surah.
      await tester.fling(find.byType(CustomScrollView), const Offset(500, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text(titleOf(1)), findsOneWidget);

      // The first surah does not page back past itself.
      await open(0); // surah 1
      await tester.fling(find.byType(CustomScrollView), const Offset(500, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text(titleOf(0)), findsOneWidget);
    });
  });
}
