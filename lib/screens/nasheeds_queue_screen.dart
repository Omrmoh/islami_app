import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/audio_track.dart';
import '../services/audio_queue_service.dart';
import '../services/bundled_audio_service.dart';

class NasheedsQueueScreen extends StatefulWidget {
  const NasheedsQueueScreen({super.key});

  @override
  State<NasheedsQueueScreen> createState() => _NasheedsQueueScreenState();
}

class _NasheedsQueueScreenState extends State<NasheedsQueueScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final audio = context.watch<AudioQueueService>();
    final bundled = BundledAudioService.instance.nasheeds;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.nasheedsQueueTitle),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            for (final (icon, label) in [
              (Icons.queue_music, '${s.playQueue} (${audio.queue.length})'),
              (Icons.library_music, '${s.myNasheeds} (${bundled.length + audio.customNasheeds.length})'),
            ])
              Tab(icon: Icon(icon), child: FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    IconButton.outlined(
                      tooltip: s.shuffle,
                      icon: Icon(
                        Icons.shuffle,
                        color: audio.shuffle ? Theme.of(context).colorScheme.primary : null,
                      ),
                      onPressed: audio.toggleShuffle,
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: s.repeat,
                      icon: Icon(
                        audio.repeatOne ? Icons.repeat_one : Icons.repeat,
                        color: audio.repeatOne ? Theme.of(context).colorScheme.primary : null,
                      ),
                      onPressed: audio.toggleRepeatOne,
                    ),
                    const Spacer(),
                    if (audio.queue.isNotEmpty)
                      TextButton.icon(
                        onPressed: audio.clearQueue,
                        icon: const Icon(Icons.delete_sweep),
                        label: Text(s.clearQueue),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: audio.queue.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            s.emptyQueue,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        itemCount: audio.queue.length,
                        onReorder: audio.reorderQueue,
                        itemBuilder: (context, index) {
                          final track = audio.queue[index];
                          final isCurrent = index == audio.currentIndex;
                          return Card(
                            key: ValueKey('${track.id}_$index'),
                            margin: const EdgeInsets.only(bottom: 8),
                            color: isCurrent
                                ? Theme.of(context).colorScheme.primary.withOpacity(0.14)
                                : null,
                            child: ListTile(
                              leading: const Icon(Icons.drag_handle),
                              title: Text(
                                track.title(s.isAr),
                                style: TextStyle(
                                  fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: 17,
                                ),
                              ),
                              subtitle: Text(track.subtitle(s.isAr)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      isCurrent && audio.isPlaying
                                          ? Icons.pause_circle
                                          : Icons.play_circle,
                                      size: 32,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                    onPressed: () {
                                      if (isCurrent) {
                                        audio.togglePlayPause();
                                      } else {
                                        audio.playAtIndex(index);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: s.remove,
                                    icon: const Icon(Icons.close),
                                    onPressed: () => audio.removeFromQueue(index),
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
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await audio.pickAndImportNasheeds();
                    },
                    icon: const Icon(Icons.add_circle_outline, size: 26),
                    label: Text(s.addNasheed),
                  ),
                ),
              ),
              Expanded(
                child: bundled.isEmpty && audio.customNasheeds.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            s.emptyNasheeds,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          if (bundled.isNotEmpty) _sectionTitle(context, s.bundledNasheeds),
                          for (final track in bundled) _nasheedCard(context, s, audio, track),
                          if (audio.customNasheeds.isNotEmpty)
                            _sectionTitle(context, s.myNasheeds),
                          for (final track in audio.customNasheeds)
                            _nasheedCard(context, s, audio, track, removable: true),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _nasheedCard(
    BuildContext context,
    AppStrings s,
    AudioQueueService audio,
    AudioTrack track, {
    bool removable = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.music_note)),
        title: Text(
          track.title(s.isAr),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(track.subtitle(s.isAr)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: s.addToQueue,
              icon: const Icon(Icons.playlist_add, size: 28),
              onPressed: () {
                audio.addToQueue(track);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(s.addedToQueue)),
                );
              },
            ),
            IconButton(
              tooltip: s.play,
              color: Theme.of(context).colorScheme.primary,
              icon: const Icon(Icons.play_circle_fill, size: 32),
              onPressed: () => audio.playTrackNow(track),
            ),
            if (removable)
              IconButton(
                tooltip: s.remove,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => audio.removeCustomNasheed(track.id),
              ),
          ],
        ),
      ),
    );
  }
}
