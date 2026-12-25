class SurahMeta {
  final int number;
  final String nameAr;
  final String nameEn;
  final int ayahCount;
  final String revelationType; // "Meccan" | "Medinan"

  const SurahMeta({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required this.ayahCount,
    required this.revelationType,
  });

  factory SurahMeta.fromJson(Map<String, dynamic> json) => SurahMeta(
        number: json['number'] as int,
        nameAr: json['nameAr'] as String,
        nameEn: json['nameEn'] as String,
        ayahCount: json['ayahCount'] as int,
        revelationType: json['revelationType'] as String,
      );

  String paddedNumber() => number.toString().padLeft(3, '0');
}

class Ayah {
  final int numberInSurah;
  final String text;

  const Ayah({
    required this.numberInSurah,
    required this.text,
  });

  factory Ayah.fromJson(Map<String, dynamic> json) => Ayah(
        numberInSurah: (json['numberInSurah'] ?? json['number'] ?? 1) as int,
        text: (json['text'] ?? '') as String,
      );

  Map<String, dynamic> toJson() => {
        'numberInSurah': numberInSurah,
        'text': text,
      };
}
