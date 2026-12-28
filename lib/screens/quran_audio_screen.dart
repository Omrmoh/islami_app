import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/surah.dart';
import '../services/audio_queue_service.dart';
import '../services/bundled_audio_service.dart';
import '../services/quran_data_service.dart';
import '../utils/arabic_search.dart';

class QuranAudioScreen extends StatefulWidget {
  const QuranAudioScreen({super.key});

  @override
  State<QuranAudioScreen> createState() => _QuranAudioScreenState();
}

class _QuranAudioScreenState extends State<QuranAudioScreen> {
  ReciterId _reciter = BundledAudioService.instance.reciters.first;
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

  Future<void> _playSurah(SurahMeta surah) => context
      .read<AudioQueueService>()
      .playTrackNow(BundledAudioService.instance.surahTrack(_reciter, surah));

  Future<void> _queueSurah(SurahMeta surah) async {
    await context
        .read<AudioQueueService>()
        .addToQueue(BundledAudioService.instance.surahTrack(_reciter, surah));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.of(context).addedToQueue)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final bundle = BundledAudioService.instance;
    final query = normalizeArabic(_query).toLowerCase();
    final filtered = _surahs
        .where((surah) =>
            normalizeArabic('سورة ${surah.nameAr}').contains(query) ||
            surah.nameEn.toLowerCase().contains(query) ||
            surah.number.toString() == query)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(s.quranAudioTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.record_voice_over),
                      const SizedBox(width: 8),
                      Text(
                        s.chooseReciter,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 94,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final r in bundle.reciters)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 10),
                          child: _ReciterChoice(
                            name: r.fullName(s.isAr),
                            subtitle: '${bundle.surahCount(r)} ${s.surahsReady}',
                            selected: r == _reciter,
                            onTap: () => setState(() => _reciter = r),
                          ),
                        ),
                    ],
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
                final available = bundle.hasSurah(_reciter, surah.number);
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
                      '${surah.ayahCount} ${s.ayahsLabel} • ${surah.revelationType == "Meccan" ? s.meccan : s.medinan}${available ? "" : " • ${s.notBundledYet}"}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: s.addToQueue,
                          icon: const Icon(Icons.playlist_add, size: 28),
                          onPressed: available ? () => _queueSurah(surah) : null,
                        ),
                        IconButton(
                          tooltip: s.play,
                          color: Theme.of(context).colorScheme.primary,
                          icon: const Icon(Icons.play_circle_fill, size: 34),
                          onPressed: available ? () => _playSurah(surah) : null,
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


class _ReciterChoice extends StatelessWidget {
  final String name;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ReciterChoice({
    required this.name,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: 190,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.primary.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? scheme.primary : scheme.primary.withOpacity(0.30),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  selected ? Icons.check_circle : Icons.account_circle,
                  color: selected ? scheme.onPrimary : scheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: selected ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: selected
                    ? scheme.onPrimary.withOpacity(0.9)
                    : scheme.onSurface.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
