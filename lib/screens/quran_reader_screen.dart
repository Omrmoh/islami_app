import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/surah.dart';
import '../providers/bookmarks_provider.dart';
import '../providers/settings_provider.dart';
import '../services/quran_data_service.dart';

class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({super.key});

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  List<SurahMeta> _surahs = [];
  String _query = '';
  bool _downloadingAll = false;
  double _downloadProgress = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await QuranDataService.instance.loadSurahMeta();
    if (mounted) setState(() => _surahs = list);
  }

  Future<void> _downloadAll() async {
    setState(() {
      _downloadingAll = true;
      _downloadProgress = 0.01;
    });
    try {
      await QuranDataService.instance.downloadFullQuranText(
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).downloaded)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).internetNeededFirstTime)),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final lastSurah = context.watch<BookmarksProvider>().lastSurah;
    final filtered = _surahs.where((surah) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return surah.nameAr.contains(q) ||
          surah.nameEn.toLowerCase().contains(q) ||
          surah.number.toString() == q;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(s.mushafTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: _downloadingAll
                ? LinearProgressIndicator(value: _downloadProgress, minHeight: 8)
                : OutlinedButton.icon(
                    onPressed: _downloadAll,
                    icon: const Icon(Icons.download_for_offline),
                    label: Text(s.downloadAllMushaf),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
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
  List<Ayah>? _ayahs;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadText();
  }

  Future<void> _loadText() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final cached = await QuranDataService.instance.loadCachedSurahText(widget.surah.number);
    if (cached != null && cached.isNotEmpty) {
      if (mounted) {
        setState(() {
          _ayahs = cached;
          _loading = false;
        });
      }
      return;
    }
    try {
      final fetched = await QuranDataService.instance.fetchAndCacheSurahText(widget.surah.number);
      if (mounted) {
        setState(() {
          _ayahs = fetched;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'offline';
          _loading = false;
        });
      }
    }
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off, size: 64),
                      const SizedBox(height: 16),
                      Text(
                        s.surahNotCachedYet,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _loadText,
                        icon: const Icon(Icons.download),
                        label: Text(s.loadFullSurah),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (widget.surah.number != 1 && widget.surah.number != 9)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Text(
                          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26 * settings.fontScale,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        _ayahs!
                            .map((a) => '${a.text} ﴿${a.numberInSurah}﴾')
                            .join('  '),
                        textAlign: TextAlign.justify,
                        style: TextStyle(
                          fontSize: 24 * settings.fontScale,
                          height: 2.0,
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
