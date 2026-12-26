/// Reduces Arabic text to bare letters so a search typed without diacritics
/// (or with a different hamza form) still matches fully vocalised text. Digits typed
/// on an Arabic keyboard become ASCII ones.
String normalizeArabic(String text) => text
    .replaceAll(RegExp('[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
    .replaceAll(RegExp('[\u0622\u0623\u0625\u0671]'), '\u0627')
    .replaceAll('\u0624', '\u0648')
    .replaceAll(RegExp('[\u0626\u0649]'), '\u064A')
    .replaceAll('\u0629', '\u0647')
    .replaceAllMapped(
      RegExp('[\u0660-\u0669]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30),
    )
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
