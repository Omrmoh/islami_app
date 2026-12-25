class PrayerEntry {
  final String key; // fajr, sunrise, dhuhr, asr, maghrib, isha
  final DateTime time;
  final bool isFard;

  const PrayerEntry({
    required this.key,
    required this.time,
    required this.isFard,
  });
}

class CityPreset {
  final String id;
  final String nameAr;
  final String nameEn;
  final double lat;
  final double lng;

  const CityPreset({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.lat,
    required this.lng,
  });

  String label(bool isAr) => isAr ? nameAr : nameEn;
}

const List<CityPreset> defaultCities = [
  CityPreset(id: 'cairo', nameAr: 'القاهرة، مصر', nameEn: 'Cairo, Egypt', lat: 30.0444, lng: 31.2357),
  CityPreset(id: 'alex', nameAr: 'الإسكندرية، مصر', nameEn: 'Alexandria, Egypt', lat: 31.2001, lng: 29.9187),
  CityPreset(id: 'giza', nameAr: 'الجيزة، مصر', nameEn: 'Giza, Egypt', lat: 30.0131, lng: 31.2089),
  CityPreset(id: 'mansoura', nameAr: 'المنصورة، مصر', nameEn: 'Mansoura, Egypt', lat: 31.0409, lng: 31.3785),
  CityPreset(id: 'aswan', nameAr: 'أسوان، مصر', nameEn: 'Aswan, Egypt', lat: 24.0889, lng: 32.8998),
  CityPreset(id: 'makkah', nameAr: 'مكة المكرمة', nameEn: 'Makkah', lat: 21.3891, lng: 39.8579),
  CityPreset(id: 'madinah', nameAr: 'المدينة المنورة', nameEn: 'Madinah', lat: 24.5247, lng: 39.5692),
  CityPreset(id: 'riyadh', nameAr: 'الرياض', nameEn: 'Riyadh', lat: 24.7136, lng: 46.6753),
  CityPreset(id: 'dubai', nameAr: 'دبي', nameEn: 'Dubai', lat: 25.2048, lng: 55.2708),
  CityPreset(id: 'london', nameAr: 'لندن', nameEn: 'London', lat: 51.5074, lng: -0.1278),
];
