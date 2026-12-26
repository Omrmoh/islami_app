import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/audio_track.dart';
import '../models/surah.dart';

enum ReciterId {
  maher('الشيخ ماهر المعيقلي', 'Maher Al-Muaiqly'),
  dosari('الشيخ ياسر الدوسري', 'Yasser Al-Dosari'),
  husary('الشيخ محمود خليل الحصري', 'Mahmoud Khalil Al-Husary');

  const ReciterId(this.nameAr, this.nameEn);
  final String nameAr;
  final String nameEn;

  String fullName(bool isAr) => isAr ? nameAr : nameEn;
}

/// Index of every audio file shipped inside the app. Nothing here touches the network.
class BundledAudioService {
  BundledAudioService._();
  static final BundledAudioService instance = BundledAudioService._();

  static const String root = 'assets/audio';

  Set<String> _assets = {};
  List<AudioTrack> _nasheeds = [];

  List<AudioTrack> get nasheeds => List.unmodifiable(_nasheeds);
  int get fileCount => _assets.length;

  Future<void> init() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    _assets = manifest
        .listAssets()
        .where((a) => a.startsWith('$root/') && a.endsWith('.m4a'))
        .toSet();

    final raw = await rootBundle.loadString('$root/nasheeds/nasheeds.json');
    _nasheeds = [
      for (final e in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
        if (_assets.contains('$root/nasheeds/${e['file']}'))
          AudioTrack(
            id: 'bundled_nasheed_${e['file']}',
            titleAr: e['titleAr'] as String,
            titleEn: e['titleEn'] as String,
            subtitleAr: e['artistAr'] as String,
            subtitleEn: e['artistEn'] as String,
            type: AudioTrackType.bundledNasheed,
            source: 'asset:$root/nasheeds/${e['file']}',
          ),
    ];
  }

  bool has(String source) => _assets.contains(source.replaceFirst('asset:', ''));

  static String surahAsset(ReciterId reciter, int surah) =>
      '$root/quran/${reciter.name}/${surah.toString().padLeft(3, '0')}.m4a';

  bool hasSurah(ReciterId reciter, int surah) => _assets.contains(surahAsset(reciter, surah));

  /// The light version of the app ships fewer reciters than the full one.
  List<ReciterId> get reciters =>
      [for (final r in ReciterId.values) if (surahCount(r) > 0) r];

  int surahCount(ReciterId reciter) =>
      _assets.where((a) => a.startsWith('$root/quran/${reciter.name}/')).length;

  AudioTrack surahTrack(ReciterId reciter, SurahMeta surah) => AudioTrack(
        id: 'quran_${reciter.name}_${surah.number}',
        titleAr: 'سورة ${surah.nameAr}',
        titleEn: 'Surah ${surah.nameEn}',
        subtitleAr: reciter.nameAr,
        subtitleEn: reciter.nameEn,
        type: AudioTrackType.quran,
        source: 'asset:${surahAsset(reciter, surah.number)}',
      );

  /// Asset source of the bundled adhkar recording, or null when it is not shipped.
  String? adhkarSource({required bool isMorning}) {
    final path = '$root/adhkar/${isMorning ? 'morning' : 'evening'}.m4a';
    return _assets.contains(path) ? 'asset:$path' : null;
  }
}
