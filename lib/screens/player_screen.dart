import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../services/audio_queue_service.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final audio = context.watch<AudioQueueService>();
    final track = audio.currentTrack;
    final primary = Theme.of(context).colorScheme.primary;

    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(s.emptyQueue, textAlign: TextAlign.center)),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.appName)),
      // Scrolls when it is taller than the screen (landscape, large fonts).
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (MediaQuery.sizeOf(context).height > 500) ...[
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.mosque, size: 88, color: primary),
                  ),
                  const SizedBox(height: 28),
                ],
                Text(
                  track.title(s.isAr),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  track.subtitle(s.isAr),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 28),
                // Transport controls keep the tape direction in Arabic too, so the
                // arrows point the way they skip.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    children: [
                      StreamBuilder<Duration>(
                        stream: audio.player.positionStream,
                        builder: (context, posSnap) {
                          final pos = posSnap.data ?? Duration.zero;
                          final dur = audio.player.duration ?? Duration.zero;
                          final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                          final valMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);
                          return Column(
                            children: [
                              Slider(
                                value: valMs,
                                max: maxMs,
                                onChanged: (v) => audio.player.seek(Duration(milliseconds: v.round())),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(_fmt(pos), style: const TextStyle(fontSize: 15)),
                                    Text(_fmt(dur), style: const TextStyle(fontSize: 15)),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            icon: Icon(Icons.shuffle, color: audio.shuffle ? primary : null, size: 30),
                            onPressed: audio.toggleShuffle,
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_previous, size: 46),
                            onPressed: audio.playPrevious,
                          ),
                          IconButton(
                            icon: Icon(
                              audio.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                              size: 76,
                              color: primary,
                            ),
                            onPressed: audio.togglePlayPause,
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next, size: 46),
                            onPressed: audio.playNext,
                          ),
                          IconButton(
                            icon: Icon(
                              audio.repeatOne ? Icons.repeat_one : Icons.repeat,
                              color: audio.repeatOne ? primary : null,
                              size: 30,
                            ),
                            onPressed: audio.toggleRepeatOne,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
