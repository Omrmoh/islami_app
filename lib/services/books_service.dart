import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import '../models/adhkar_item.dart';
import '../models/book_models.dart';
import 'storage_service.dart';

/// Fully bundled loader for Adhkar, Riyad al-Salihin, and Maqalid al-Samawat wal-Ard.
class BooksService {
  BooksService._();
  static final BooksService instance = BooksService._();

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
      try {
        final map = jsonDecode(await cached.readAsString()) as Map<String, dynamic>;
        final book = IslamicBook.fromJson(bookId, map);
        if (book.chapters.isNotEmpty) return book;
      } catch (_) {
        // A damaged copy must not lock the user out of the bundled book.
      }
    }

    const assetByBook = {
      'riyad': 'assets/data/riyad_al_salihin.json',
      'maqalid': 'assets/data/maqalid.json',
      'ruqyah': 'assets/data/ruqyah.json',
    };
    final assetPath = assetByBook[bookId] ?? 'assets/data/maqalid.json';
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return IslamicBook.fromJson(bookId, map);
  }

  Future<bool> hasImportedCopy(String bookId) async => (await _localBookFile(bookId)).exists();

  /// Drops the imported copy, which brings the bundled book back.
  Future<IslamicBook> restoreBundledBook(String bookId) async {
    final copy = await _localBookFile(bookId);
    if (await copy.exists()) await copy.delete();
    return loadBook(bookId);
  }

  /// Lets the user import their own .txt or .json copy of a book (e.g. Maqalid al-Samawat wal-Ard)
  /// so it lives inside the app 100% offline. Throws when the file holds no readable text.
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
      updated = IslamicBook.fromJson(bookId, {...current.toJson(), 'chapters': const [], ...map});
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

    if (updated.chapters.isEmpty) throw const FormatException('No text in the imported book');
    final target = await _localBookFile(bookId);
    await target.writeAsString(jsonEncode(updated.toJson()));
    return updated;
  }
}
