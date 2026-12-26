enum AudioTrackType {
  quran,
  adhkarMorning,
  adhkarEvening,
  customNasheed,
  bundledNasheed,
}

class AudioTrack {
  final String id;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final AudioTrackType type;
  /// Either a bundled asset (asset:...) or a local file path.
  final String source;
  final bool isLocalFile;

  const AudioTrack({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.type,
    required this.source,
    this.isLocalFile = false,
  });

  String title(bool isAr) => isAr ? titleAr : titleEn;
  String subtitle(bool isAr) => isAr ? subtitleAr : subtitleEn;

  AudioTrack withSource(String source) => AudioTrack(
        id: id,
        titleAr: titleAr,
        titleEn: titleEn,
        subtitleAr: subtitleAr,
        subtitleEn: subtitleEn,
        type: type,
        source: source,
        isLocalFile: isLocalFile,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'titleAr': titleAr,
        'titleEn': titleEn,
        'subtitleAr': subtitleAr,
        'subtitleEn': subtitleEn,
        'type': type.name,
        'source': source,
        'isLocalFile': isLocalFile,
      };

  factory AudioTrack.fromJson(Map<String, dynamic> json) => AudioTrack(
        id: json['id'] as String,
        titleAr: json['titleAr'] as String,
        titleEn: json['titleEn'] as String,
        subtitleAr: json['subtitleAr'] as String,
        subtitleEn: json['subtitleEn'] as String,
        type: AudioTrackType.values.firstWhere(
          (e) => e.name == json['type'],
          orElse: () => AudioTrackType.customNasheed,
        ),
        source: json['source'] as String,
        isLocalFile: (json['isLocalFile'] as bool?) ?? false,
      );
}
