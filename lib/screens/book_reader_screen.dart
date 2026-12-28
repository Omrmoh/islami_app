import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/book_models.dart';
import '../providers/settings_provider.dart';
import '../services/books_service.dart';
import '../utils/arabic_search.dart';

class BookReaderScreen extends StatefulWidget {
  final String bookId; // "riyad" or "maqalid"
  const BookReaderScreen({super.key, required this.bookId});

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  IslamicBook? _book;
  /// Every entry with its normalised text, built on the first search.
  List<(BookEntry, String)>? _searchIndex;
  int _selectedChapter = 0;
  String _search = '';
  bool _busy = false;
  bool _imported = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await BooksService.instance.loadBook(widget.bookId);
    final imported = await BooksService.instance.hasImportedCopy(widget.bookId);
    if (mounted) {
      setState(() {
        _book = loaded;
        _imported = imported;
        _selectedChapter = 0;
      });
    }
  }

  Future<void> _importLocalBook() async {
    if (_book == null) return;
    setState(() => _busy = true);
    try {
      final updated = await BooksService.instance.importBookFromDevice(widget.bookId, _book!);
      if (updated != null && mounted) {
        setState(() {
          _book = updated;
          _imported = true;
          _searchIndex = null;
          _selectedChapter = 0;
        });
      }
    } catch (e) {
      debugPrint('Book import failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).importFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBundled() async {
    final book = await BooksService.instance.restoreBundledBook(widget.bookId);
    if (!mounted) return;
    setState(() {
      _book = book;
      _imported = false;
      _searchIndex = null;
      _selectedChapter = 0;
    });
  }

  /// Swiping left opens the next chapter, right the previous one, so the book
  /// turns pages without reopening the chapter list. delta is +1 or -1.
  void _turnChapter(int delta) {
    final book = _book;
    // No paging while a search is filtering results across the whole book.
    if (book == null || _search.trim().isNotEmpty) return;
    final next = _selectedChapter + delta;
    if (next < 0 || next >= book.chapters.length) return;
    setState(() => _selectedChapter = next);
  }

  void _onHorizontalSwipe(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -250) {
      _turnChapter(1); // swiped left -> next chapter
    } else if (v > 250) {
      _turnChapter(-1); // swiped right -> previous chapter
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final settings = context.watch<SettingsProvider>();

    if (_book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final book = _book!;
    final chapter = book.chapters[_selectedChapter.clamp(0, book.chapters.length - 1)];
    final query = normalizeArabic(_search);
    // A search covers the whole book, not only the open chapter.
    final items = query.isEmpty
        ? chapter.items
        : [
            for (final (entry, text) in _searchIndex ??= [
              for (final c in book.chapters)
                for (final e in c.items) (e, normalizeArabic('${e.titleAr ?? ''} ${e.textAr}')),
            ])
              if (text.contains(query)) entry,
          ];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.isAr ? book.titleAr : book.titleEn),
        actions: [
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
      body: SafeArea(
        child: Column(
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _importLocalBook,
                    icon: const Icon(Icons.file_open),
                    label: Text(s.importBookFile),
                  ),
                  if (_imported)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _restoreBundled,
                      icon: const Icon(Icons.restore),
                      label: Text(s.restoreBook),
                    ),
                ],
              ),
            ),
            if (book.noteAr != null && book.noteAr!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    s.isAr ? book.noteAr! : (book.noteEn ?? book.noteAr!),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: DropdownButtonFormField<int>(
                value: _selectedChapter.clamp(0, book.chapters.length - 1),
                isExpanded: true,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                items: [
                  for (int i = 0; i < book.chapters.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        book.chapters[i].title(s.isAr),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedChapter = v);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                decoration: InputDecoration(
                  hintText: s.searchInBook,
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            Expanded(
              child: GestureDetector(
                // Horizontal drags turn the chapter; vertical ones still scroll.
                onHorizontalDragEnd: _onHorizontalSwipe,
                behavior: HitTestBehavior.opaque,
                child: ListView.builder(
                // A new chapter or search starts from the top.
                key: ValueKey('$_selectedChapter|$query'),
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, idx) {
                  final entry = items[idx];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            entry.titleAr ?? '#${entry.number}',
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: entry.titleAr == null ? null : 17 * settings.fontScale,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Text(
                              entry.textAr,
                              style: TextStyle(
                                fontSize: 20 * settings.fontScale,
                                height: 1.85,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
