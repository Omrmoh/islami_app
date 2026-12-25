import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/audio_track.dart';
import '../models/surah.dart';
import '../services/audio_queue_service.dart';
import '../services/quran_data_service.dart';

class QuranAudioScreen extends StatefulWidget {
  const QuranAudioScreen({super.key});

  @override
  State<QuranAudioScreen> createState() => _QuranAudioScreenState();
}

class _QuranAudioScreenState extends State<QuranAudioScreen> {
  ReciterId _reciter = ReciterId.husary;
  List<SurahMeta> _surahs = [];
  String _query = '';
  final Set<int> _downloaded = {};
  final Map<int, double> _progress = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await QuranDataService.instance.loadSurahMeta();
    final saved = <int>{};
    for (final s in list) {
      if (await QuranDataService.instance.isSurahDownloaded(_reciter, s.number)) {
        saved.add(s.number);
      }
    }
    if (mounted) {
      setState(() {
        _surahs = list;
        _downloaded
          ..clear()
          ..addAll(saved);
      });
    }
  }

  Future<void> _switchReciter(ReciterId next) async {
    if (_reciter == next) return;
    setState(() {
      _reciter = next;
      _downloaded.clear();
    });
    await _load();
  }

  AudioTrack _toTrack(SurahMeta surah, String source, bool isLocal, AppStrings s) {
    final reciterAr =
        _reciter == ReciterId.husary ? 'الشيخ محمود خليل الحصري' : 'الشيخ ياسر الدوسري';
    final reciterEn =
        _reciter == ReciterId.husary ? 'Mahmoud Khalil Al-Husary' : 'Yasser Al-Dosari';
    return AudioTrack(
      id: 'quran_${_reciter.name}_${surah.number}',
      titleAr: 'سورة ${surah.nameAr}',
      titleEn: 'Surah ${surah.nameEn}',
      subtitleAr: reciterAr,
      subtitleEn: reciterEn,
      type: AudioTrackType.quran,
      source: source,
      isLocalFile: isLocal,
    );
  }

  Future<void> _playSurah(SurahMeta surah) async {
    final s = AppStrings.of(context);
    try {
      final source = await QuranDataService.instance.getSurahAudioSource(_reciter, surah.number);
      final isLocal = !source.startsWith('http');
      if (!mounted) return;
      await context.read<AudioQueueService>().playTrackNow(_toTrack(surah, source, isLocal, s));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.internetNeededFirstTime)),
        );
      }
    }
  }

  Future<void> _queueSurah(SurahMeta surah) async {
    final s = AppStrings.of(context);
    try {
      final source = await QuranDataService.instance.getSurahAudioSource(_reciter, surah.number);
      final isLocal = !source.startsWith('http');
      if (!mounted) return;
      await context.read<AudioQueueService>().addToQueue(_toTrack(surah, source, isLocal, s));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.addedToQueue)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.internetNeededFirstTime)),
        );
      }
    }
  }

  Future<void> _downloadSurah(SurahMeta surah) async {
    setState(() => _progress[surah.number] = 0.01);
    try {
      await QuranDataService.instance.downloadSurahAudio(
        reciter: _reciter,
        surahNumber: surah.number,
        onProgress: (p) {
          if (mounted) setState(() => _progress[surah.number] = p);
        },
      );
      if (mounted) {
        setState(() {
          _progress.remove(surah.number);
          _downloaded.add(surah.number);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _progress.remove(surah.number));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).internetNeededFirstTime)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final filtered = _surahs.where((surah) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return surah.nameAr.contains(q) ||
          surah.nameEn.toLowerCase().contains(q) ||
          surah.number.toString() == q;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(s.quranAudioTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: _ReciterButton(
                    label: s.reciterHusaryShort,
                    selected: _reciter == ReciterId.husary,
                    onTap: () => _switchReciter(ReciterId.husary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ReciterButton(
                    label: s.reciterDosariShort,
                    selected: _reciter == ReciterId.dosari,
                    onTap: () => _switchReciter(ReciterId.dosari),
                  ),
                ),
              ],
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final surah = filtered[index];
                final isSaved = _downloaded.contains(surah.number);
                final prog = _progress[surah.number];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: CircleAvatar(
                      radius: 22,
                      child: Text(
                        '${surah.number}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    title: Text(
                      s.isAr ? 'سورة ${surah.nameAr}' : surah.nameEn,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${surah.ayahCount} ${s.ayahsLabel} • ${surah.revelationType == "Meccan" ? s.meccan : s.medinan}${isSaved ? " • ✓ ${s.downloaded}" : ""}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (prog != null)
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(value: prog, strokeWidth: 3),
                          )
                        else if (!isSaved)
                          IconButton(
                            tooltip: s.downloadOffline,
                            icon: const Icon(Icons.download_for_offline_outlined, size: 28),
                            onPressed: () => _downloadSurah(surah),
                          ),
                        IconButton(
                          tooltip: s.addToQueue,
                          icon: const Icon(Icons.playlist_add, size: 28),
                          onPressed: () => _queueSurah(surah),
                        ),
                        IconButton(
                          tooltip: s.play,
                          icon: Icon(
                            Icons.play_circle_fill,
                            size: 34,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          onPressed: () => _playSurah(surah),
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

class _ReciterButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ReciterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: selected ? primary : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary, width: 1.6),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : primary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
