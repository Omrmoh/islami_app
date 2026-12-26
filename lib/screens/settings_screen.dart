import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/prayer_day.dart';
import '../providers/settings_provider.dart';
import '../services/bundled_audio_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _cachedFiles = 0;

  @override
  void initState() {
    super.initState();
    _refreshCacheCount();
  }

  Future<void> _refreshCacheCount() async {
    final c = await StorageService.instance.countAudioCacheFiles();
    if (mounted) setState(() => _cachedFiles = c);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.language, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('العربية'),
                            selected: settings.isAr,
                            onSelected: (_) => settings.setLanguage('ar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('English'),
                            selected: !settings.isAr,
                            onSelected: (_) => settings.setLanguage('en'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.appearance, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(s.lightMode),
                          selected: settings.themeMode == ThemeMode.light,
                          onSelected: (_) => settings.setThemeMode(ThemeMode.light),
                        ),
                        ChoiceChip(
                          label: Text(s.darkMode),
                          selected: settings.themeMode == ThemeMode.dark,
                          onSelected: (_) => settings.setThemeMode(ThemeMode.dark),
                        ),
                        ChoiceChip(
                          label: Text(s.systemMode),
                          selected: settings.themeMode == ThemeMode.system,
                          onSelected: (_) => settings.setThemeMode(ThemeMode.system),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.fontSize}: ${(settings.fontScale * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Slider(
                      value: settings.fontScale,
                      min: 0.95,
                      max: 1.5,
                      divisions: 11,
                      onChanged: settings.setFontScale,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.cityForPrayer, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: settings.cityId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: defaultCities
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.label(s.isAr)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) settings.setCity(v);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: Text(s.offlineStorage, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${BundledAudioService.instance.fileCount} ${s.bundledFilesCount}'),
                trailing: _cachedFiles == 0 ? null : OutlinedButton(
                  onPressed: () async {
                    await StorageService.instance.clearAudioCache();
                    await _refreshCacheCount();
                  },
                  child: Text(s.clearAudioCache),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                s.performanceNote,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
