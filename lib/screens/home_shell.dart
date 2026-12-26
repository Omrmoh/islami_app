import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../services/audio_queue_service.dart';
import '../services/prayer_service.dart';
import '../theme/app_theme.dart';
import 'books_library_screen.dart';
import 'nasheeds_queue_screen.dart';
import 'player_screen.dart';
import 'prayer_home_screen.dart';
import 'quran_audio_screen.dart';
import 'quran_reader_screen.dart';

/// Main 5-tab navigation shell with elderly-friendly large icons and a persistent mini-player.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await PrayerService.instance.requestPermission();
      } catch (e) {
        debugPrint('Notification permission request failed: $e');
      }
    });
  }

  static const List<Widget> _pages = [
    PrayerHomeScreen(),
    QuranAudioScreen(),
    QuranReaderScreen(),
    BooksLibraryScreen(),
    NasheedsQueueScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final audio = context.watch<AudioQueueService>();
    final track = audio.currentTrack;

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (track != null)
            Material(
              color: AppTheme.primaryEmerald,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PlayerScreen()),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.graphic_eq, color: Colors.white, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              track.title(s.isAr),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              track.subtitle(s.isAr),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          audio.isPlaying ? Icons.pause_circle : Icons.play_circle,
                          color: Colors.white,
                          size: 38,
                        ),
                        onPressed: audio.togglePlayPause,
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next, color: Colors.white, size: 30),
                        onPressed: audio.playNext,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          BottomNavigationBar(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            iconSize: 28,
            items: [
              BottomNavigationBarItem(icon: const Icon(Icons.access_time_filled), label: s.navPrayer),
              BottomNavigationBarItem(icon: const Icon(Icons.headphones), label: s.navListen),
              BottomNavigationBarItem(icon: const Icon(Icons.menu_book), label: s.navMushaf),
              BottomNavigationBarItem(icon: const Icon(Icons.auto_stories), label: s.navBooks),
              BottomNavigationBarItem(icon: const Icon(Icons.queue_music), label: s.navQueue),
            ],
          ),
        ],
      ),
    );
  }
}
