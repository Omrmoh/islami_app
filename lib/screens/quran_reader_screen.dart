import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
    final bookmarks = context.watch<BookmarksProvider>();
    final bookmark = bookmarks.bookmark;
    final lastRead = bookmarks.lastRead;
    final query = normalizeArabic(_query).toLowerCase();
    final filtered = _surahs
        .where((surah) =>
            normalizeArabic('سورة ${surah.nameAr}').contains(query) ||
            surah.nameEn.toLowerCase().contains(query) ||
            surah.number.toString() == query)
        .toList();

    final cards = [
      if (_surahs.isNotEmpty && query.isEmpty) ...[
        if (lastRead != null)
          _placeCard(s, Icons.play_lesson, s.continueReading, lastRead),
        if (bookmark != null && bookmark != lastRead)
          _placeCard(s, Icons.bookmark, s.savedBookmark, bookmark),
      ],
    ];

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
              itemCount: cards.length + filtered.length,
              itemBuilder: (context, index) {
                if (index < cards.length) return cards[index];
                final surah = filtered[index - cards.length];
                final isBookmarked = surah.number == bookmark?.surah;
                final stoppedAt = bookmarks.ayahIn(surah.number);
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
                    subtitle: Text(
                      '${surah.ayahCount} ${s.ayahsLabel}'
                      '${stoppedAt > 1 ? ' • ${s.stoppedAt(stoppedAt)}' : ''}',
                    ),
                    trailing: Icon(
                      isBookmarked ? Icons.bookmark : Icons.chevron_right,
                      color: isBookmarked ? Theme.of(context).colorScheme.primary : null,
                      size: 28,
                    ),
                    onTap: () => _openSurah(surah, stoppedAt),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openSurah(SurahMeta surah, int ayah) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SurahReadingPage(surah: surah, startAyah: ayah)),
      );

  Widget _placeCard(AppStrings s, IconData icon, String title, MushafPlace place) {
    final surah = _surahs[place.surah - 1];
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Color.alphaBlend(primary.withOpacity(0.12), Theme.of(context).colorScheme.surface),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, size: 34, color: primary),
        title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        subtitle: Text(
          s.surahAndAyah(s.isAr ? 'سورة ${surah.nameAr}' : surah.nameEn, place.ayah),
          style: const TextStyle(fontSize: 16),
        ),
        trailing: const Icon(Icons.chevron_right, size: 28),
        onTap: () => _openSurah(surah, place.ayah),
      ),
    );
  }
}

class SurahReadingPage extends StatefulWidget {
  final SurahMeta surah;

  /// The ayah shown on the first line.
  final int startAyah;
  const SurahReadingPage({super.key, required this.surah, this.startAyah = 1});

  @override
  State<SurahReadingPage> createState() => _SurahReadingPageState();
}

/// One quarter-hizb of the surah: its ayahs joined in one text.
class _Paragraph {
  final int firstAyah;
  final List<Ayah> ayahs;
  final GlobalKey key = GlobalKey();

  /// Where each ayah starts in [text].
  final List<int> starts = [];
  late final String text = _join();

  _Paragraph(this.ayahs) : firstAyah = ayahs.first.numberInSurah;

  int get lastAyah => ayahs.last.numberInSurah;

  String _join() {
    final buffer = StringBuffer();
    for (final a in ayahs) {
      if (buffer.isNotEmpty) buffer.write('  ');
      starts.add(buffer.length);
      buffer.write('${a.text} ﴿${a.numberInSurah}﴾');
    }
    return buffer.toString();
  }

  /// The laid out text, or null while the paragraph is off screen.
  RenderParagraph? get render {
    final object = key.currentContext?.findRenderObject();
    return object is RenderParagraph && object.hasSize ? object : null;
  }
}

class _SurahReadingPageState extends State<SurahReadingPage> {
  static const double _lineHeight = 2.4;

  final _scroll = ScrollController();
  final _viewKey = GlobalKey();
  static const _centerKey = ValueKey('anchor');
  List<_Paragraph>? _paragraphs;

  /// The scroll view is laid out from this paragraph in both directions, so opening
  /// ayah 280 does not lay out the 279 before it.
  int _anchor = 0;
  bool _placed = false;
  bool _userScrolled = false;
  List<SurahMeta> _allSurahs = const [];

  @override
  void initState() {
    super.initState();
    _loadText();
    QuranDataService.instance.loadSurahMeta().then((m) {
      if (mounted) _allSurahs = m;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadText() async {
    final ayahs = await QuranDataService.instance.loadSurahText(widget.surah.number);
    if (!mounted) return;
    _paragraphs = _split(ayahs);
    final start = widget.startAyah.clamp(1, ayahs.length);
    _goTo(start);
    if (start > 1) {
      final s = AppStrings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.stoppedAt(start)),
          // Without this a snack bar with a button stays until it is tapped.
          persist: false,
          action: SnackBarAction(label: s.fromTheStart, onPressed: () => _goTo(1)),
        ),
      );
    }
  }

  /// One paragraph per quarter-hizb (its first ayah starts with ۞), so a long surah
  /// is laid out as it scrolls into view instead of freezing the screen on open.
  List<_Paragraph> _split(List<Ayah> ayahs) {
    final groups = <List<Ayah>>[];
    for (final a in ayahs) {
      if (groups.isEmpty || a.text.startsWith('۞')) groups.add([]);
      groups.last.add(a);
    }
    return [for (final g in groups) _Paragraph(g)];
  }

  /// Shows [ayah] on the first line. Ayah 1 shows the very top, basmala included.
  void _goTo(int ayah) {
    if (!mounted) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      // New keys, because a paragraph may move to the other side of the anchor.
      _paragraphs = [for (final p in _paragraphs!) _Paragraph(p.ayahs)];
      _anchor = _paragraphs!.indexWhere((p) => p.lastAyah >= ayah);
      _placed = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final paragraph = _paragraphs![_anchor];
      final render = paragraph.render;
      if (render != null && _scroll.hasClients && ayah > paragraph.firstAyah) {
        final start = paragraph.starts[ayah - paragraph.firstAyah];
        final boxes = render.getBoxesForSelection(
          TextSelection(
            baseOffset: start,
            extentOffset: math.min(start + 8, paragraph.text.length),
          ),
          boxHeightStyle: ui.BoxHeightStyle.max,
        );
        if (boxes.isNotEmpty) {
          final offset = RenderAbstractViewport.of(render)
              .getOffsetToReveal(render, 0, rect: boxes.first.toRect())
              .offset;
          _scroll.jumpTo(math.min(offset, _scroll.position.maxScrollExtent));
        }
      }
      setState(() => _placed = true);
    });
  }

  /// The first ayah that begins on the top visible line, or the one running through it.
  int _topAyah() {
    final view = _viewKey.currentContext?.findRenderObject();
    if (_paragraphs == null || view == null) return widget.startAyah;
    for (final p in _paragraphs!) {
      final render = p.render;
      if (render == null) continue;
      final top = render.localToGlobal(Offset.zero, ancestor: view).dy;
      final halfLine = render.textScaler.scale(_fontSize) * _lineHeight / 2;
      if (top + render.size.height <= halfLine) continue;
      final y = math.max(0.0, -top) + halfLine;
      final lineStart = render.getPositionForOffset(Offset(render.size.width, y)).offset;
      final lineEnd = render.getPositionForOffset(Offset(0, y)).offset;
      final begins = p.starts.indexWhere((s) => s >= lineStart && s <= lineEnd);
      final index = begins >= 0 ? begins : p.starts.lastIndexWhere((s) => s <= lineStart);
      return p.firstAyah + math.max(0, index);
    }
    return widget.startAyah;
  }

  double get _fontSize => 26 * context.read<SettingsProvider>().fontScale;

  bool _onScroll(ScrollNotification n) {
    if (n is UserScrollNotification && n.direction != ScrollDirection.idle) {
      _userScrolled = true;
    } else if (n is ScrollEndNotification) {
      // The text only moves to its final position in the next frame.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _savePlace())
        ..ensureVisualUpdate();
    }
    return false;
  }

  void _savePlace() {
    if (!mounted || !_placed || !_userScrolled) return;
    _userScrolled = false;
    final bookmarks = context.read<BookmarksProvider>();
    if (_scroll.position.extentAfter < 4) {
      bookmarks.finishSurah(widget.surah.number);
    } else {
      bookmarks.saveLastRead((surah: widget.surah.number, ayah: _topAyah()));
    }
  }

  Future<void> _resizeText(double change) async {
    final settings = context.read<SettingsProvider>();
    final ayah = _topAyah();
    await settings.setFontScale(settings.fontScale + change);
    _goTo(ayah);
  }

  /// Swiping left opens the next surah, swiping right the previous one, so the
  /// reader turns pages without going back to the list. delta is +1 or -1.
  void _goToAdjacentSurah(int delta) {
    final target = widget.surah.number + delta;
    if (target < 1 || target > 114 || _allSurahs.length < target) return;
    _savePlace();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => SurahReadingPage(surah: _allSurahs[target - 1]),
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: Duration.zero,
        transitionsBuilder: (_, anim, __, child) => SlideTransition(
          // The new surah slides in from the side the finger moved towards.
          position: anim.drive(
            Tween(begin: Offset(delta.toDouble(), 0), end: Offset.zero)
                .chain(CurveTween(curve: Curves.easeOut)),
          ),
          child: child,
        ),
      ),
    );
  }

  void _onHorizontalSwipe(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -250) {
      _goToAdjacentSurah(1); // swiped left -> next surah
    } else if (v > 250) {
      _goToAdjacentSurah(-1); // swiped right -> previous surah
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    context.watch<SettingsProvider>();
    final bookmarks = context.watch<BookmarksProvider>();
    final isMarked = bookmarks.bookmark?.surah == widget.surah.number;

    return PopScope(
      // Leaving while the page is still gliding.
      onPopInvokedWithResult: (_, __) => _savePlace(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.isAr ? 'سورة ${widget.surah.nameAr}' : widget.surah.nameEn),
          actions: [
            IconButton(
              tooltip: s.bookmark,
              icon: Icon(isMarked ? Icons.bookmark : Icons.bookmark_border, size: 28),
              onPressed: () {
                final ayah = _topAyah();
                bookmarks.saveBookmark((surah: widget.surah.number, ayah: ayah));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(s.bookmarkedAt(ayah))),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.text_increase, size: 26),
              onPressed: () => _resizeText(0.1),
            ),
            IconButton(
              icon: const Icon(Icons.text_decrease, size: 26),
              onPressed: () => _resizeText(-0.1),
            ),
          ],
        ),
        body: _paragraphs == null
            ? const Center(child: CircularProgressIndicator())
            : GestureDetector(
                // Horizontal drags turn the surah; vertical ones still scroll.
                onHorizontalDragEnd: _onHorizontalSwipe,
                child: SafeArea(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    // Hidden for the one frame before the right line is in place.
                    child: Opacity(opacity: _placed ? 1 : 0, child: _text(_paragraphs!)),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _text(List<_Paragraph> paragraphs) {
    final hasBasmala = widget.surah.number != 1 && widget.surah.number != 9;
    return CustomScrollView(
      key: _viewKey,
      controller: _scroll,
      center: _centerKey,
      slivers: [
        if (_anchor > 0)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            // Grows upwards: item 0 is the paragraph right above the anchor.
            sliver: SliverList.list(
              children: [
                for (int i = _anchor - 1; i >= 0; i--) _paragraph(paragraphs[i]),
                if (hasBasmala) _basmala(),
              ],
            ),
          ),
        SliverPadding(
          key: _centerKey,
          padding: EdgeInsets.fromLTRB(20, _anchor == 0 ? 20 : 0, 20, 20),
          sliver: SliverList.list(
            children: [
              if (_anchor == 0 && hasBasmala) _basmala(),
              for (int i = _anchor; i < paragraphs.length; i++) _paragraph(paragraphs[i]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _basmala() => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Text(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'AmiriQuran',
            fontSize: _fontSize * 30 / 26,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

  Widget _paragraph(_Paragraph p) => Text(
        p.text,
        key: p.key,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: _fontSize, height: _lineHeight),
      );
}
