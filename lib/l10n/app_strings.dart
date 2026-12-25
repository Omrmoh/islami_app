import 'package:flutter/material.dart';

/// Lightweight zero-codegen AR/EN localization helper optimized for weak Android devices.
class AppStrings {
  final String languageCode;
  const AppStrings(this.languageCode);

  bool get isAr => languageCode == 'ar';
  TextDirection get direction => isAr ? TextDirection.rtl : TextDirection.ltr;

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings(code == 'en' ? 'en' : 'ar');
  }

  String get appName => isAr ? 'إسلامي' : 'Islami';

  // Navigation tabs
  String get navPrayer => isAr ? 'الصلاة' : 'Prayer';
  String get navListen => isAr ? 'استماع' : 'Listen';
  String get navMushaf => isAr ? 'المصحف' : 'Quran';
  String get navBooks => isAr ? 'الكتب' : 'Books';
  String get navQueue => isAr ? 'أناشيدي' : 'Queue';

  // Prayer Screen
  String get nextPrayer => isAr ? 'الصلاة القادمة' : 'Next Prayer';
  String get remainingTime => isAr ? 'المتبقي' : 'Remaining';
  String get fajr => isAr ? 'الفجر' : 'Fajr';
  String get sunrise => isAr ? 'الشروق' : 'Sunrise';
  String get dhuhr => isAr ? 'الظهر' : 'Dhuhr';
  String get asr => isAr ? 'العصر' : 'Asr';
  String get maghrib => isAr ? 'المغرب' : 'Maghrib';
  String get isha => isAr ? 'العشاء' : 'Isha';
  String get adhanEnabled => isAr ? 'الأذان مفعّل' : 'Adhan On';
  String get adhanDisabled => isAr ? 'الأذان متوقف' : 'Adhan Off';
  String get quickAudioTitle => isAr ? 'أذكار اليوم الصوتية' : 'Daily Audio Adhkar';
  String get morningAdhkar => isAr ? 'أذكار الصباح' : 'Morning Adhkar';
  String get eveningAdhkar => isAr ? 'أذكار المساء' : 'Evening Adhkar';
  String get offlineCalculated =>
      isAr ? 'توقيت محسوب بدون إنترنت' : 'Calculated offline (no internet)';

  // Quran Audio Screen
  String get quranAudioTitle => isAr ? 'القرآن الكريم مسموع' : 'Quran Audio';
  String get reciterHusary => isAr ? 'الشيخ محمود خليل الحصري' : 'Mahmoud Khalil Al-Husary';
  String get reciterHusaryShort => isAr ? 'الحصري' : 'Al-Husary';
  String get reciterDosari => isAr ? 'الشيخ ياسر الدوسري' : 'Yasser Al-Dosari';
  String get reciterDosariShort => isAr ? 'ياسر الدوسري' : 'Yasser Al-Dosari';
  String get searchSurah => isAr ? 'ابحث باسم السورة أو رقمها...' : 'Search surah name or number...';
  String get play => isAr ? 'تشغيل' : 'Play';
  String get pause => isAr ? 'إيقاف' : 'Pause';
  String get addToQueue => isAr ? 'أضف للقائمة' : 'Add to Queue';
  String get addedToQueue => isAr ? 'تمت الإضافة لقائمة التشغيل' : 'Added to queue';
  String get downloadOffline => isAr ? 'تحميل بدون نت' : 'Save Offline';
  String get downloaded => isAr ? 'محمّل بدون نت' : 'Saved Offline';
  String get downloading => isAr ? 'جاري التحميل...' : 'Downloading...';
  String get ayahsLabel => isAr ? 'آية' : 'ayahs';
  String get meccan => isAr ? 'مكية' : 'Meccan';
  String get medinan => isAr ? 'مدنية' : 'Medinan';
  String get internetNeededFirstTime => isAr
      ? 'الإنترنت مطلوب مرة واحدة فقط لتحميل السورة أو الاستماع المباشر.'
      : 'Internet is only needed once to download or stream a surah.';

  // Written Quran Screen
  String get mushafTitle => isAr ? 'المصحف الشريف' : 'Written Quran';
  String get fontSize => isAr ? 'حجم الخط' : 'Font Size';
  String get bookmark => isAr ? 'حفظ علامة' : 'Bookmark';
  String get bookmarked => isAr ? 'تم حفظ العلامة' : 'Bookmarked';
  String get loadFullSurah => isAr ? 'تحميل نص السورة (مرة واحدة)' : 'Download Surah Text (Once)';
  String get downloadAllMushaf => isAr ? 'تحميل المصحف كاملاً بدون نت' : 'Download Full Quran Offline';
  String get surahNotCachedYet => isAr
      ? 'هذه السورة غير محفوظة بعد على جهازك. اضغط لتحميلها مرة واحدة وتبقى متاحة بدون إنترنت دائماً.'
      : 'This surah is not cached yet. Tap below to download it once for permanent offline reading.';

  // Books & Adhkar Library
  String get booksTitle => isAr ? 'الكتب والأذكار' : 'Books & Adhkar';
  String get riyadBook => isAr ? 'رياض الصالحين' : 'Riyad al-Salihin';
  String get riyadAuthor => isAr ? 'الإمام النووي' : 'Imam Al-Nawawi';
  String get maqalidBook => isAr ? 'مقاليد السماوات والأرض' : 'Maqalid al-Samawat wal-Ard';
  String get maqalidSubtitle => isAr ? 'أدعية وأذكار • يدعم الاستيراد' : 'Supplications • Import supported';
  String get downloadFullBook => isAr ? 'تحميل الكتاب الكامل (بدون نت)' : 'Download Full Book (Offline)';
  String get importBookFile => isAr ? 'استيراد نسخة الكتاب (.txt / .json)' : 'Import Book Copy (.txt / .json)';
  String get tasbihReset => isAr ? 'تصفير' : 'Reset';
  String get dhikrDone => isAr ? 'تم بحمد الله' : 'Completed';
  String get searchInBook => isAr ? 'ابحث في الكتاب...' : 'Search in book...';
  String get pickCustomAdhkarAudio => isAr ? 'تغيير الملف الصوتي' : 'Set Audio File';
  String get noAdhkarAudioYet => isAr
      ? 'اضغط "تغيير الملف الصوتي" لاختيار ملف الأذكار من هاتفك ليعمل بدون إنترنت.'
      : 'Tap "Set Audio File" to pick your local Adhkar audio file for offline playback.';

  // Nasheeds & Queue Screen
  String get nasheedsQueueTitle => isAr ? 'أناشيدي وقائمة التشغيل' : 'My Nasheeds & Queue';
  String get myNasheeds => isAr ? 'أناشيدي المحفوظة' : 'My Custom Audio';
  String get playQueue => isAr ? 'قائمة التشغيل' : 'Play Queue';
  String get addNasheed => isAr ? 'إضافة مقطع صوتي من الهاتف' : 'Add Audio File from Device';
  String get playAll => isAr ? 'تشغيل الكل' : 'Play All';
  String get clearQueue => isAr ? 'مسح القائمة' : 'Clear Queue';
  String get emptyQueue => isAr
      ? 'قائمة التشغيل فارغة.\nأضف سوراً أو أذكاراً أو أناشيدك الخاصة.'
      : 'Your queue is empty.\nAdd Quran surahs, Adhkar, or your own nasheeds.';
  String get emptyNasheeds => isAr
      ? 'لم تضف أي أناشيد بعد.\nاضغط الزر بالأسفل لاختيار ملفات صوتية (MP3, M4A, WAV) من جهازك.'
      : 'No custom audio yet.\nTap below to pick audio files (MP3, M4A, WAV) from your device.';
  String get shuffle => isAr ? 'عشوائي' : 'Shuffle';
  String get repeat => isAr ? 'تكرار' : 'Repeat';
  String get dragToReorder => isAr ? 'اسحب لإعادة الترتيب' : 'Drag to reorder';
  String get remove => isAr ? 'حذف' : 'Remove';

  // Settings
  String get settings => isAr ? 'الإعدادات' : 'Settings';
  String get language => isAr ? 'اللغة' : 'Language';
  String get appearance => isAr ? 'المظهر' : 'Appearance';
  String get lightMode => isAr ? 'الوضع الفاتح' : 'Light Mode';
  String get darkMode => isAr ? 'الوضع الداكن' : 'Dark Mode';
  String get systemMode => isAr ? 'تلقائي حسب الجهاز' : 'System Default';
  String get cityForPrayer => isAr ? 'المدينة لحساب المواقيت' : 'City for Prayer Times';
  String get offlineStorage => isAr ? 'الذاكرة والملفات المحفوظة' : 'Offline Storage & Cache';
  String get clearAudioCache => isAr ? 'مسح الصوتيات المحمّلة' : 'Clear Downloaded Audio';
  String get savedFilesCount => isAr ? 'ملفات محمّلة بدون نت' : 'Offline downloaded files';
  String get performanceNote => isAr
      ? 'تم تحسين التطبيق لاستهلاك أقل طاقة وذاكرة للعمل بسلاسة على الأجهزة الضعيفة.'
      : 'Optimized for low battery, low RAM, and smooth use on older Android devices.';
  String get cancel => isAr ? 'إلغاء' : 'Cancel';
  String get close => isAr ? 'إغلاق' : 'Close';
  String get save => isAr ? 'حفظ' : 'Save';
}
