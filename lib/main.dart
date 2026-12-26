import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import 'providers/bookmarks_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_shell.dart';
import 'services/audio_queue_service.dart';
import 'services/bundled_audio_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Runs playback in a foreground service, otherwise the system kills the app and
  // the recitation stops soon after the screen is locked. Must precede AudioPlayer().
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.islami.app.islami.audio',
    androidNotificationChannelName: 'تشغيل الصوت',
    androidNotificationIcon: 'drawable/ic_notification',
    androidNotificationOngoing: true,
  );

  final settings = SettingsProvider();
  final bookmarks = BookmarksProvider();
  final audioQueue = AudioQueueService();

  // The queue checks saved tracks against the bundled files, so index them first.
  await BundledAudioService.instance.init();
  await Future.wait([
    settings.load(),
    bookmarks.load(),
    audioQueue.init(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: bookmarks),
        ChangeNotifierProvider.value(value: audioQueue),
      ],
      child: const IslamiApp(),
    ),
  );
}

class IslamiApp extends StatelessWidget {
  const IslamiApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'إسلامي Islami',
      locale: settings.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: settings.themeMode,
      theme: AppTheme.light(fontScale: settings.fontScale),
      darkTheme: AppTheme.dark(fontScale: settings.fontScale),
      // The phone's navigation buttons follow the app's theme, not the system one.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            systemNavigationBarColor: dark ? AppTheme.darkSurface : AppTheme.lightSurface,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        );
      },
      home: const HomeShell(),
    );
  }
}
