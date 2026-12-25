import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../models/adhkar_item.dart';
import '../models/book_models.dart';
import 'storage_service.dart';

/// Offline-first loader for Adhkar, Riyad al-Salihin, and Maqalid al-Samawat wal-Ard.
class BooksService {
  BooksService._();
  static final BooksService instance = BooksService._();

  static const String riyadJsonUrl =
      'https://uthumany.github.io/all-hadith-books/api/riyad-al-salihin.json';

  Future<Map<String, List<AdhkarItem>>> loadAdhkar() async {
    final raw = await rootBundle.loadString('assets/data/adhkar.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return {
      'morning': (map['morning'] as List)
          .map((e) => AdhkarItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      'evening': (map['evening'] as List)
          .map((e) => AdhkarItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    };
  }

  Future<File> _localBookFile(String bookId) async {
    final dir = await StorageService.instance.booksDir;
    return File('${dir.path}/$bookId.json');
  }

  Future<IslamicBook> loadBook(String bookId) async {
    final cached = await _localBookFile(bookId);
    if (await cached.exists()) {
      final raw = await cached.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return IslamicBook.fromJson(bookId, map);
    }

    final assetPath = bookId == 'riyad'
        ? 'assets/data/riyad_al_salihin_starter.json'
        : 'assets/data/maqalid_starter.json';
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return IslamicBook.fromJson(bookId, map);
  }

  /// Downloads the complete Riyad al-Salihin JSON once and caches it locally forever.
  Future<IslamicBook> downloadFullRiyadAlSalihin() async {
    final res = await http
        .get(Uri.parse(riyadJsonUrl))
        .timeout(const Duration(seconds: 45));
    if (res.statusCode != 200) {
      throw Exception('Failed to download Riyad al-Salihin');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    final List<BookChapter> chapters = [];

    if (decoded is List) {
      final entries = <BookEntry>[];
      int n = 1;
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final text = (item['arab'] ?? item['arabic'] ?? item['text'] ?? '').toString();
          if (text.isNotEmpty) {
            entries.add(BookEntry(number: n++, textAr: text));
          }
        }
      }
      // Group into readable chunks of 40 hadiths for fast rendering on weak Android phones
      for (int i = 0; i < entries.length; i += 40) {
        final chunk = entries.sublist(i, (i + 40).clamp(0, entries.length));
        chapters.add(BookChapter(
          id: 'rs_chunk_${i ~/ 40}',
          titleAr: 'الأحاديث ${chunk.first.number} - ${chunk.last.number}',
          titleEn: 'Hadiths ${chunk.first.number} - ${chunk.last.number}',
          items: chunk,
        ));
      }
    } else if (decoded is Map<String, dynamic>) {
      final hadiths = (decoded['hadiths'] ?? decoded['data'] ?? []) as List;
      final entries = <BookEntry>[];
      int n = 1;
      for (final item in hadiths) {
        if (item is Map<String, dynamic>) {
          final text = (item['arab'] ?? item['arabic'] ?? item['text'] ?? '').toString();
          if (text.isNotEmpty) {
            entries.add(BookEntry(number: n++, textAr: text));
          }
        }
      }
      for (int i = 0; i < entries.length; i += 40) {
        final chunk = entries.sublist(i, (i + 40).clamp(0, entries.length));
        chapters.add(BookChapter(
          id: 'rs_chunk_${i ~/ 40}',
          titleAr: 'الأحاديث ${chunk.first.number} - ${chunk.last.number}',
          titleEn: 'Hadiths ${chunk.first.number} - ${chunk.last.number}',
          items: chunk,
        ));
      }
    }

    if (chapters.isEmpty) {
      throw Exception('Empty book format');
    }

    final book = IslamicBook(
      id: 'riyad',
      titleAr: 'رياض الصالحين',
      titleEn: 'Riyad al-Salihin',
      authorAr: 'الإمام يحيى بن شرف النووي',
      authorEn: 'Imam Yahya ibn Sharaf al-Nawawi',
      chapters: chapters,
    );
    final file = await _localBookFile('riyad');
    await file.writeAsString(jsonEncode(book.toJson()));
    return book;
  }

  /// Lets the user import their own .txt or .json copy of a book (e.g. Maqalid al-Samawat wal-Ard)
  /// so it lives inside the app 100% offline.
  Future<IslamicBook?> importBookFromDevice(String bookId, IslamicBook current) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'json'],
    );
    if (result == null || result.files.single.path == null) return null;

    final file = File(result.files.single.path!);
    final raw = await file.readAsString();

    IslamicBook updated;
    if (file.path.toLowerCase().endsWith('.json')) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      updated = IslamicBook.fromJson(bookId, map);
    } else {
      // Split plain text by blank lines into readable chapters of 15 paragraphs
      final paragraphs = raw
          .split(RegExp(r'\n\s*\n'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final chapters = <BookChapter>[];
      for (int i = 0; i < paragraphs.length; i += 15) {
        final slice = paragraphs.sublist(i, (i + 15).clamp(0, paragraphs.length));
        chapters.add(BookChapter(
          id: 'imp_${i ~/ 15}',
          titleAr: 'القسم ${(i ~/ 15) + 1}',
          titleEn: 'Section ${(i ~/ 15) + 1}',
          items: [
            for (int j = 0; j < slice.length; j++)
              BookEntry(number: i + j + 1, textAr: slice[j]),
          ],
        ));
      }
      updated = IslamicBook(
        id: bookId,
        titleAr: current.titleAr,
        titleEn: current.titleEn,
        authorAr: current.authorAr,
        authorEn: current.authorEn,
        chapters: chapters,
      );
    }

    final target = await _localBookFile(bookId);
    await target.writeAsString(jsonEncode(updated.toJson()));
    return updated;
  }
}
