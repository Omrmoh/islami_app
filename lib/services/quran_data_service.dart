import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/surah.dart';
import 'storage_service.dart';

enum ReciterId { husary, dosari }

/// Offline-first service for:
/// 1) 114 Surah metadata (bundled in assets/data/quran_meta.json)
/// 2) Written Quran Uthmani text (cached locally after first fetch)
/// 3) Audio Quran URLs resolved dynamically from mp3quran API v4 + MP3 downloader
///
/// NOTE: Configure your preferred API base URLs in SharedPreferences or
/// replace the placeholders below (see README.md for the verified endpoints).
class QuranDataService {
  QuranDataService._();
  static final QuranDataService instance = QuranDataService._();

  static const String mp3QuranApiBaseKey = 'mp3quran_api_base';
  static const String quranTextApiBaseKey = 'quran_text_api_base';

  /// Default API bases (leave empty until configured, or set your own mirror):
  static const String defaultMp3QuranApiBase = 'https://api.mp3quran.net/v4';
  static const String defaultQuranTextApiBase = 'https://api.alquran.cloud/v1';

  final Dio _dio = Dio();
  List<SurahMeta>? _cachedMeta;

  Future<List<SurahMeta>> loadSurahMeta() async {
    if (_cachedMeta != null) return _cachedMeta!;
    final raw = await rootBundle.loadString('assets/data/quran_meta.json');
    final list = jsonDecode(raw) as List;
    _cachedMeta = list.map((e) => SurahMeta.fromJson(e as Map<String, dynamic>)).toList();
    return _cachedMeta!;
  }

  Future<String> _getMp3ApiBase() async {
    final prefs = await SharedPreferences.getInstance();
    final base = prefs.getString(mp3QuranApiBaseKey) ?? defaultMp3QuranApiBase;
    if (base.isEmpty) {
      throw Exception('Audio API base URL is not configured yet. See README.md.');
    }
    return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  }

  Future<String> _getQuranTextApiBase() async {
    final prefs = await SharedPreferences.getInstance();
    final base = prefs.getString(quranTextApiBaseKey) ?? defaultQuranTextApiBase;
    if (base.isEmpty) {
      throw Exception('Quran text API base URL is not configured yet. See README.md.');
    }
    return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  }

  /// Resolves the live CDN base server URL for Al-Husary or Yasser Al-Dosari
  /// from mp3quran API v4 (no API key needed) and caches it permanently offline.
  Future<String> getReciterServerUrl(ReciterId reciter) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'reciter_server_${reciter.name}';
    final cached = prefs.getString(cacheKey);
    if (cached != null && cached.isNotEmpty) return cached;

    final apiBase = await _getMp3ApiBase();
    final query = reciter == ReciterId.husary ? 'hussary' : 'dosari';
    final uri = Uri.parse('$apiBase/reciters?q=$query&locale=en');
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final reciters = (data['reciters'] ?? data['data'] ?? []) as List;
      for (final r in reciters) {
        final recitations = (r['recitations'] ?? r['moshaf'] ?? []) as List;
        if (recitations.isNotEmpty) {
          final first = recitations.first as Map<String, dynamic>;
          final server = (first['server'] ?? first['cdn_url'] ?? first['base_url'] ?? '').toString();
          if (server.startsWith('http')) {
            final normalized = server.endsWith('/') ? server : '$server/';
            await prefs.setString(cacheKey, normalized);
            return normalized;
          }
        }
      }
    }

    throw Exception('Could not resolve audio server URL. Please connect to the internet once.');
  }

  Future<String> getLocalAudioPath(ReciterId reciter, int surahNumber) async {
    final dir = await StorageService.instance.quranAudioDir;
    final reciterDir = Directory('${dir.path}/${reciter.name}');
    if (!await reciterDir.exists()) {
      await reciterDir.create(recursive: true);
    }
    final padded = surahNumber.toString().padLeft(3, '0');
    return '${reciterDir.path}/$padded.mp3';
  }

  Future<bool> isSurahDownloaded(ReciterId reciter, int surahNumber) async {
    final path = await getLocalAudioPath(reciter, surahNumber);
    final file = File(path);
    return await file.exists() && await file.length() > 10000;
  }

  Future<String> getSurahAudioSource(ReciterId reciter, int surahNumber) async {
    final localPath = await getLocalAudioPath(reciter, surahNumber);
    final file = File(localPath);
    if (await file.exists() && await file.length() > 10000) {
      return localPath;
    }
    final server = await getReciterServerUrl(reciter);
    final padded = surahNumber.toString().padLeft(3, '0');
    return '$server$padded.mp3';
  }

  Future<String> downloadSurahAudio({
    required ReciterId reciter,
    required int surahNumber,
    void Function(double progress)? onProgress,
  }) async {
    final localPath = await getLocalAudioPath(reciter, surahNumber);
    final server = await getReciterServerUrl(reciter);
    final padded = surahNumber.toString().padLeft(3, '0');
    final url = '$server$padded.mp3';

    await _dio.download(
      url,
      localPath,
      onReceiveProgress: (received, total) {
        if (total > 0 && onProgress != null) {
          onProgress(received / total);
        }
      },
    );
    return localPath;
  }

  // ---------- Written Quran (Offline-first Cache) ----------

  Future<File> _surahTextFile(int surahNumber) async {
    final dir = await StorageService.instance.quranTextDir;
    return File('${dir.path}/surah_$surahNumber.json');
  }

  Future<List<Ayah>?> loadCachedSurahText(int surahNumber) async {
    final file = await _surahTextFile(surahNumber);
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List;
      return list.map((e) => Ayah.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<Ayah>> fetchAndCacheSurahText(int surahNumber) async {
    final cached = await loadCachedSurahText(surahNumber);
    if (cached != null && cached.isNotEmpty) return cached;

    final apiBase = await _getQuranTextApiBase();
    final uri = Uri.parse('$apiBase/surah/$surahNumber/quran-uthmani');
    final res = await http.get(uri).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('Failed to download surah $surahNumber');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final ayahsJson = (data['data']['ayahs'] as List);
    final ayahs = ayahsJson
        .map((e) => Ayah(
              numberInSurah: e['numberInSurah'] as int,
              text: e['text'] as String,
            ))
        .toList();

    final file = await _surahTextFile(surahNumber);
    await file.writeAsString(jsonEncode(ayahs.map((e) => e.toJson()).toList()));
    return ayahs;
  }

  /// Downloads all 114 surahs in one shot so the written Quran works 100% offline forever.
  Future<void> downloadFullQuranText({void Function(double progress)? onProgress}) async {
    final apiBase = await _getQuranTextApiBase();
    final uri = Uri.parse('$apiBase/quran/quran-uthmani');
    final res = await http.get(uri).timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) {
      throw Exception('Failed to download full Quran');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final surahs = data['data']['surahs'] as List;
    for (int i = 0; i < surahs.length; i++) {
      final s = surahs[i] as Map<String, dynamic>;
      final number = s['number'] as int;
      final ayahs = (s['ayahs'] as List)
          .map((e) => Ayah(
                numberInSurah: e['numberInSurah'] as int,
                text: e['text'] as String,
              ))
          .toList();
      final file = await _surahTextFile(number);
      await file.writeAsString(jsonEncode(ayahs.map((e) => e.toJson()).toList()));
      if (onProgress != null) onProgress((i + 1) / surahs.length);
    }
  }
}
