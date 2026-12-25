import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/book_models.dart';
import '../providers/settings_provider.dart';
import '../services/books_service.dart';

class BookReaderScreen extends StatefulWidget {
  final String bookId; // "riyad" or "maqalid"
  const BookReaderScreen({super.key, required this.bookId});

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  IslamicBook? _book;
  int _selectedChapter = 0;
  String _search = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await BooksService.instance.loadBook(widget.bookId);
    if (mounted) {
      setState(() {
        _book = loaded;
        _selectedChapter = 0;
      });
    }
  }

  Future<void> _downloadFullRiyad() async {
    setState(() => _busy = true);
    try {
      final full = await BooksService.instance.downloadFullRiyadAlSalihin();
      if (mounted) {
        setState(() {
          _book = full;
          _selectedChapter = 0;
        });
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
      if (mounted) setState(() => _busy = false);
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
          _selectedChapter = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
    final items = chapter.items.where((e) {
      if (_search.trim().isEmpty) return true;
      return e.textAr.contains(_search.trim());
    }).toList();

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
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.bookId == 'riyad')
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _downloadFullRiyad,
                    icon: const Icon(Icons.download_for_offline),
                    label: Text(s.downloadFullBook),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _importLocalBook,
                  icon: const Icon(Icons.file_open),
                  label: Text(s.importBookFile),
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
            child: ListView.builder(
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
                          '#${entry.number}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w800,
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
        ],
      ),
    );
  }
}
