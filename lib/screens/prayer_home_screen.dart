import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../providers/settings_provider.dart';
import '../services/audio_queue_service.dart';
import '../services/prayer_service.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';

class PrayerHomeScreen extends StatefulWidget {
  const PrayerHomeScreen({super.key});

  @override
  State<PrayerHomeScreen> createState() => _PrayerHomeScreenState();
}

class _PrayerHomeScreenState extends State<PrayerHomeScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Lightweight 30s ticker (low battery impact on weak Android devices)
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _prayerName(AppStrings s, String key) {
    switch (key) {
      case 'fajr':
        return s.fajr;
      case 'sunrise':
        return s.sunrise;
      case 'dhuhr':
        return s.dhuhr;
      case 'asr':
        return s.asr;
      case 'maghrib':
        return s.maghrib;
      case 'isha':
        return s.isha;
      default:
        return key;
    }
  }

  String _formatRemaining(Duration d, bool isAr) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    if (isAr) return '$hours س $mins د';
    return '${hours}h ${mins}m';
  }

  String _formatTime(DateTime time, bool isAr) {
    final text = DateFormat('hh:mm a').format(time);
    return isAr ? text.replaceFirst('AM', 'ص').replaceFirst('PM', 'م') : text;
  }

  Future<void> _handleAdhkarPlay(BuildContext context, bool isMorning) async {
    final s = AppStrings.of(context);
    final audio = context.read<AudioQueueService>();
    final played = await audio.playAdhkarAudio(isMorning: isMorning);
    if (!played && context.mounted) {
      final picked = await audio.pickAdhkarAudio(isMorning: isMorning);
      if (picked && context.mounted) {
        await audio.playAdhkarAudio(isMorning: isMorning);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.noAdhkarAudioYet)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final settings = context.watch<SettingsProvider>();
    final audio = context.watch<AudioQueueService>();
    final city = settings.city;
    final prayers = PrayerService.instance.calculateToday(city);
    final next = PrayerService.instance.nextPrayer(city);
    final remaining = next.time.difference(DateTime.now());
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appName),
        actions: [
          IconButton(
            tooltip: s.stopAdhan,
            icon: const Icon(Icons.notifications_off, size: 28),
            onPressed: () async {
              await PrayerService.instance.stopActiveAdhan();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(s.adhanStopped)),
                );
              }
            },
          ),
          IconButton(
            tooltip: s.appearance,
            icon: Icon(
              settings.themeMode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
              size: 28,
            ),
            onPressed: () {
              settings.setThemeMode(
                settings.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
              );
            },
          ),
          IconButton(
            tooltip: s.settings,
            icon: const Icon(Icons.settings, size: 28),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Next Prayer Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              // The dark theme's lighter emerald is too pale behind white text.
              color: AppTheme.primaryEmerald,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.white70, size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        city.label(s.isAr),
                        style: const TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${s.nextPrayer}: ${_prayerName(s, next.key)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                // Wraps on narrow screens and with a large system font.
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _formatTime(next.time, s.isAr),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${s.remainingTime}: ${_formatRemaining(remaining.isNegative ? Duration.zero : remaining, s.isAr)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.offline_bolt, color: Colors.white70, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        s.offlineCalculated,
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Quick Morning & Evening Audio Adhkar
          Text(s.quickAudioTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _AdhkarAudioCard(
                  icon: Icons.wb_sunny_rounded,
                  title: s.morningAdhkar,
                  hasFile: audio.hasAdhkarAudio(isMorning: true),
                  onPlay: () => _handleAdhkarPlay(context, true),
                  onPick: () => audio.pickAdhkarAudio(isMorning: true),
                  pickTooltip: s.pickCustomAdhkarAudio,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AdhkarAudioCard(
                  icon: Icons.nights_stay_rounded,
                  title: s.eveningAdhkar,
                  hasFile: audio.hasAdhkarAudio(isMorning: false),
                  onPlay: () => _handleAdhkarPlay(context, false),
                  onPick: () => audio.pickAdhkarAudio(isMorning: false),
                  pickTooltip: s.pickCustomAdhkarAudio,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Five Daily Prayers List with Adhan toggles
          ...prayers.map((entry) {
            final isNext = entry.key == next.key;
            final enabled = settings.adhanEnabled[entry.key] ?? true;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: isNext ? primary.withOpacity(0.12) : null,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                title: Text(
                  _prayerName(s, entry.key),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: isNext ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatTime(entry.time, s.isAr),
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                    ),
                    if (entry.isFard) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: enabled ? s.adhanEnabled : s.adhanDisabled,
                        icon: Icon(
                          enabled ? Icons.notifications_active : Icons.notifications_off_outlined,
                          color: enabled ? primary : Colors.grey,
                          size: 28,
                        ),
                        onPressed: () => settings.toggleAdhan(entry.key),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _AdhkarAudioCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool hasFile;
  final VoidCallback onPlay;
  final VoidCallback onPick;
  final String pickTooltip;

  const _AdhkarAudioCard({
    required this.icon,
    required this.title,
    required this.hasFile,
    required this.onPlay,
    required this.onPick,
    required this.pickTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPlay,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Icon(icon, size: 34, color: primary),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_circle_fill, color: primary, size: 28),
                  const SizedBox(width: 8),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: pickTooltip,
                    icon: Icon(
                      hasFile ? Icons.check_circle : Icons.folder_open,
                      size: 22,
                    ),
                    onPressed: onPick,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
