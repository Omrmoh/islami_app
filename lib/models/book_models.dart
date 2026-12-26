class BookEntry {
  final int number;
  final String? titleAr;
  final String textAr;

  const BookEntry({required this.number, required this.textAr, this.titleAr});

  factory BookEntry.fromJson(Map<String, dynamic> json) => BookEntry(
        number: (json['number'] ?? 0) as int,
        titleAr: json['titleAr'] as String?,
        textAr: (json['textAr'] ?? json['arab'] ?? json['arabic'] ?? '') as String,
      );

  Map<String, dynamic> toJson() => {
        'number': number,
        if (titleAr != null) 'titleAr': titleAr,
        'textAr': textAr,
      };
}

class BookChapter {
  final String id;
  final String titleAr;
  final String titleEn;
  final List<BookEntry> items;

  const BookChapter({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.items,
  });

  String title(bool isAr) => isAr ? titleAr : (titleEn.isEmpty ? titleAr : titleEn);

  factory BookChapter.fromJson(Map<String, dynamic> json) => BookChapter(
        id: (json['id'] ?? '').toString(),
        titleAr: (json['titleAr'] ?? json['title'] ?? '').toString(),
        titleEn: (json['titleEn'] ?? '').toString(),
        items: ((json['items'] ?? []) as List)
            .map((e) => BookEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'titleAr': titleAr,
        'titleEn': titleEn,
        'items': items.map((e) => e.toJson()).toList(),
      };
}

class IslamicBook {
  final String id;
  final String titleAr;
  final String titleEn;
  final String authorAr;
  final String authorEn;
  final String? noteAr;
  final String? noteEn;
  final List<BookChapter> chapters;

  const IslamicBook({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.authorAr,
    required this.authorEn,
    this.noteAr,
    this.noteEn,
    required this.chapters,
  });

  factory IslamicBook.fromJson(String id, Map<String, dynamic> json) => IslamicBook(
        id: id,
        titleAr: (json['titleAr'] ?? '').toString(),
        titleEn: (json['titleEn'] ?? '').toString(),
        authorAr: (json['authorAr'] ?? '').toString(),
        authorEn: (json['authorEn'] ?? '').toString(),
        noteAr: json['noteAr'] as String?,
        noteEn: json['noteEn'] as String?,
        chapters: ((json['chapters'] ?? []) as List)
            .map((e) => BookChapter.fromJson(e as Map<String, dynamic>))
            .where((c) => c.items.isNotEmpty)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'titleAr': titleAr,
        'titleEn': titleEn,
        'authorAr': authorAr,
        'authorEn': authorEn,
        if (noteAr != null) 'noteAr': noteAr,
        if (noteEn != null) 'noteEn': noteEn,
        'chapters': chapters.map((e) => e.toJson()).toList(),
      };
}
