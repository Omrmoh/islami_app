import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/adhkar_item.dart';
import '../services/audio_queue_service.dart';
import '../services/books_service.dart';
import 'book_reader_screen.dart';

class BooksLibraryScreen extends StatelessWidget {
  const BooksLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: Text(s.booksTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _BookCard(
            icon: Icons.menu_book_rounded,
            title: s.riyadBook,
            subtitle: s.riyadAuthor,
            color: primary,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const BookReaderScreen(bookId: 'riyad'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _BookCard(
            icon: Icons.auto_stories_rounded,
            title: s.maqalidBook,
            subtitle: s.maqalidSubtitle,
            color: const Color(0xFFB8862D),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const BookReaderScreen(bookId: 'maqalid'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _BookCard(
            icon: Icons.shield_moon_rounded,
            title: s.ruqyahBook,
            subtitle: s.ruqyahSubtitle,
            color: const Color(0xFF0F6B50),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const BookReaderScreen(bookId: 'ruqyah'),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            s.isAr ? 'أذكار الصباح والمساء' : 'Morning & Evening Adhkar',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          _BookCard(
            icon: Icons.wb_sunny_rounded,
            title: s.morningAdhkar,
            subtitle: s.isAr ? 'قراءة مع عداد تسبيح + صوت' : 'Readable with counter + audio',
            color: const Color(0xFFC87D20),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AdhkarListScreen(isMorning: true),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _BookCard(
            icon: Icons.nights_stay_rounded,
            title: s.eveningAdhkar,
            subtitle: s.isAr ? 'قراءة مع عداد تسبيح + صوت' : 'Readable with counter + audio',
            color: const Color(0xFF3A5A8C),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AdhkarListScreen(isMorning: false),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _BookCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color, size: 30),
        ),
        title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle, style: const TextStyle(fontSize: 15)),
        ),
        trailing: const Icon(Icons.chevron_right, size: 30),
        onTap: onTap,
      ),
    );
  }
}

class AdhkarListScreen extends StatefulWidget {
  final bool isMorning;
  const AdhkarListScreen({super.key, required this.isMorning});

  @override
  State<AdhkarListScreen> createState() => _AdhkarListScreenState();
}

class _AdhkarListScreenState extends State<AdhkarListScreen> {
  List<AdhkarItem> _items = [];
  final Map<String, int> _remaining = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final map = await BooksService.instance.loadAdhkar();
    final list = widget.isMorning ? map['morning']! : map['evening']!;
    if (mounted) {
      setState(() {
        _items = list;
        for (final item in list) {
          _remaining[item.id] = item.count;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final audio = context.read<AudioQueueService>();
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isMorning ? s.morningAdhkar : s.eveningAdhkar),
        actions: [
          IconButton(
            tooltip: s.play,
            icon: const Icon(Icons.play_circle_fill, size: 30),
            onPressed: () async {
              final ok = await audio.playAdhkarAudio(isMorning: widget.isMorning);
              if (!ok && mounted) {
                final picked = await audio.pickAdhkarAudio(isMorning: widget.isMorning);
                if (picked && mounted) {
                  await audio.playAdhkarAudio(isMorning: widget.isMorning);
                } else if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(s.noAdhkarAudioYet)),
                  );
                }
              }
            },
          ),
          IconButton(
            tooltip: s.tasbihReset,
            icon: const Icon(Icons.refresh, size: 28),
            onPressed: () => setState(() {
              for (final item in _items) {
                _remaining[item.id] = item.count;
              }
            }),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _items.length,
          itemBuilder: (context, index) {
            final item = _items[index];
            final left = _remaining[item.id] ?? item.count;
            final done = left == 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: done ? primary.withOpacity(0.10) : null,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (left > 0) setState(() => _remaining[item.id] = left - 1);
                },
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          item.textAr,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.85),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.isAr ? item.benefitAr : item.benefitEn,
                        style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            color: done ? primary : primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            done ? '✓ ${s.dhikrDone}' : '$left / ${item.count}',
                            style: TextStyle(
                              color: done ? Theme.of(context).colorScheme.onPrimary : primary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
