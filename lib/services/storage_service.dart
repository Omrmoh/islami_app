import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Manages local offline directories for cached Quran text, audio, books, and custom nasheeds.
class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  Directory? _baseDir;

  Future<Directory> get baseDir async {
    _baseDir ??= await getApplicationDocumentsDirectory();
    return _baseDir!;
  }

  Future<Directory> subdir(String name) async {
    final root = await baseDir;
    final dir = Directory('${root.path}/$name');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> get quranAudioDir => subdir('quran_audio');
  Future<Directory> get quranTextDir => subdir('quran_text');
  Future<Directory> get nasheedsDir => subdir('custom_nasheeds');
  Future<Directory> get booksDir => subdir('books');
  Future<Directory> get adhkarAudioDir => subdir('adhkar_audio');

  Future<int> countAudioCacheFiles() async {
    final dir = await quranAudioDir;
    if (!await dir.exists()) return 0;
    int count = 0;
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File && entity.path.endsWith('.mp3')) {
        count++;
      }
    }
    return count;
  }

  Future<void> clearAudioCache() async {
    final dir = await quranAudioDir;
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
