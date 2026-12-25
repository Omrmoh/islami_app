class AdhkarItem {
  final String id;
  final String textAr;
  final String textEn;
  final int count;
  final String benefitAr;
  final String benefitEn;

  const AdhkarItem({
    required this.id,
    required this.textAr,
    required this.textEn,
    required this.count,
    required this.benefitAr,
    required this.benefitEn,
  });

  factory AdhkarItem.fromJson(Map<String, dynamic> json) => AdhkarItem(
        id: json['id'] as String,
        textAr: json['textAr'] as String,
        textEn: json['textEn'] as String,
        count: json['count'] as int,
        benefitAr: json['benefitAr'] as String,
        benefitEn: json['benefitEn'] as String,
      );
}
