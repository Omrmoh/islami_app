import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/surah.dart';
import '../providers/bookmarks_provider.dart';
import '../providers/settings_provider.dart';
import '../services/quran_data_service.dart';
import '../utils/arabic_search.dart';

class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({super.key});

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  List<SurahMeta> _surahs = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await QuranDataService.instance.loadSurahMeta();
    if (mounted) setState(() => _surahs = list);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final lastSurah = context.watch<BookmarksProvider>().lastSurah;
    final query = normalizeArabic(_query).toLowerCase();
    final filtered = _surahs
        .where((surah) =>
            normalizeArabic('سورة ${surah.nameAr}').contains(query) ||
            surah.nameEn.toLowerCase().contains(query) ||
            surah.number.toString() == query)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(s.mushafTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              decoration: InputDecoration(
                hintText: s.searchSurah,
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                filled: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final surah = filtered[index];
                final isBookmarked = surah.number == lastSurah;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      radius: 22,
                      child: Text('${surah.number}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    title: Text(
                      s.isAr ? 'سورة ${surah.nameAr}' : surah.nameEn,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${surah.ayahCount} ${s.ayahsLabel}'),
                    trailing: Icon(
                      isBookmarked ? Icons.bookmark : Icons.chevron_right,
                      color: isBookmarked ? Theme.of(context).colorScheme.primary : null,
                      size: 28,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SurahReadingPage(surah: surah),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class SurahReadingPage extends StatefulWidget {
  final SurahMeta surah;
  const SurahReadingPage({super.key, required this.surah});

  @override
  State<SurahReadingPage> createState() => _SurahReadingPageState();
}

class _SurahReadingPageState extends State<SurahReadingPage> {
  List<String>? _paragraphs;

  @override
  void initState() {
    super.initState();
    _loadText();
  }

  Future<void> _loadText() async {
    final ayahs = await QuranDataService.instance.loadSurahText(widget.surah.number);
    if (mounted) setState(() => _paragraphs = _split(ayahs));
  }

  /// One paragraph per quarter-hizb (its first ayah starts with ۞), so a long surah
  /// is laid out as it scrolls into view instead of freezing the screen on open.
  List<String> _split(List<Ayah> ayahs) {
    final paragraphs = <List<String>>[];
    for (final a in ayahs) {
      if (paragraphs.isEmpty || a.text.startsWith('۞')) paragraphs.add([]);
      paragraphs.last.add('${a.text} ﴿${a.numberInSurah}﴾');
    }
    return [for (final p in paragraphs) p.join('  ')];
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final settings = context.watch<SettingsProvider>();
    final bookmarks = context.watch<BookmarksProvider>();
    final isMarked = bookmarks.lastSurah == widget.surah.number;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.isAr ? 'سورة ${widget.surah.nameAr}' : widget.surah.nameEn),
        actions: [
          IconButton(
            tooltip: s.bookmark,
            icon: Icon(isMarked ? Icons.bookmark : Icons.bookmark_border, size: 28),
            onPressed: () {
              bookmarks.saveLastSurah(widget.surah.number);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(s.bookmarked)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.text_increase, size: 26),
            onPressed: () => settings.setFontScale(settings.fontScale + 0.1),
          ),
          IconButton(
            icon: const Icon(Icons.text_decrease, size: 26),
            onPressed: () => settings.setFontScale(settings.fontScale - 0.1),
          ),
        ],
      ),
      body: _paragraphs == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (widget.surah.number != 1 && widget.surah.number != 9)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Text(
                        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 30 * settings.fontScale,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  for (final paragraph in _paragraphs!)
                    Text(
                      paragraph,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.justify,
                      style: TextStyle(
                        fontFamily: 'AmiriQuran',
                        fontSize: 26 * settings.fontScale,
                        height: 2.4,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
