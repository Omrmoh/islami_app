import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_track.dart';
import 'bundled_audio_service.dart';
import 'storage_service.dart';

/// Unified, low-memory audio engine with Queue management.
/// Plays bundled Quran surahs, Morning/Evening Adhkar and nasheeds,
/// plus user-imported custom Nasheeds seamlessly in ONE queue.
class AudioQueueService extends ChangeNotifier {
  final AudioPlayer player = AudioPlayer();

  List<AudioTrack> _queue = [];
  List<AudioTrack> _customNasheeds = [];
  int _currentIndex = -1;
  bool _shuffle = false;
  bool _repeatOne = false;
  String? _morningAdhkarPath;
  String? _eveningAdhkarPath;

  /// What the player holds: tracks already played, the current one, and the next one
  /// lined up behind it. Entries are the same instances as in [_queue].
  ///
  /// With the next track ready, playback never "completes" between two tracks. If it
  /// did, Android would end the foreground service and freeze the app a minute later,
  /// so the queue would stop whenever the screen is off.
  final List<AudioTrack> _loaded = [];
  bool _ready = false;
  int _loadCount = 0;

  List<AudioTrack> get queue => List.unmodifiable(_queue);
  List<AudioTrack> get customNasheeds => List.unmodifiable(_customNasheeds);
  int get currentIndex => _currentIndex;
  AudioTrack? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length) ? _queue[_currentIndex] : null;
  bool get shuffle => _shuffle;
  bool get repeatOne => _repeatOne;
  bool get isPlaying => player.playing;
  String? get morningAdhkarPath => _morningAdhkarPath;
  String? get eveningAdhkarPath => _eveningAdhkarPath;

  /// iOS moves the app's documents folder on every update, so an absolute path saved
  /// earlier may be stale. Looks the file up again by name in its current folder.
  static String _relocate(String path, Directory dir) {
    if (File(path).existsSync()) return path;
    final moved = '${dir.path}/${path.split('/').last}';
    return File(moved).existsSync() ? moved : path;
  }

  Future<void> init() async {
    final nasheedsDir = await StorageService.instance.nasheedsDir;
    final adhkarDir = await StorageService.instance.adhkarAudioDir;
    AudioTrack relocated(AudioTrack t) => switch (t.type) {
          AudioTrackType.customNasheed => t.withSource(_relocate(t.source, nasheedsDir)),
          AudioTrackType.adhkarMorning ||
          AudioTrackType.adhkarEvening when !t.source.startsWith('asset:') =>
            t.withSource(_relocate(t.source, adhkarDir)),
          _ => t,
        };

    final prefs = await SharedPreferences.getInstance();
    final nasheedsJson = prefs.getString('custom_nasheeds');
    if (nasheedsJson != null) {
      final list = jsonDecode(nasheedsJson) as List;
      _customNasheeds = list
          .map((e) => relocated(AudioTrack.fromJson(e as Map<String, dynamic>)))
          .where((t) => File(t.source).existsSync())
          .toList();
    }
    final queueJson = prefs.getString('saved_queue');
    if (queueJson != null) {
      final list = jsonDecode(queueJson) as List;
      // Drops streams saved by older versions and files that no longer exist.
      _queue = list
          .map((e) => relocated(AudioTrack.fromJson(e as Map<String, dynamic>)))
          .where(_isPlayable)
          .toList();
    }
    final morning = prefs.getString('morning_adhkar_path');
    final evening = prefs.getString('evening_adhkar_path');
    _morningAdhkarPath = morning == null ? null : _relocate(morning, adhkarDir);
    _eveningAdhkarPath = evening == null ? null : _relocate(evening, adhkarDir);

    player.playerStateStream.listen((_) => notifyListeners());
    // The player moved on by itself, or from the lock screen buttons.
    player.currentIndexStream.listen((i) {
      if (!_ready || i == null || i >= _loaded.length) return;
      final at = _indexInQueue(_loaded[i]);
      if (at < 0) {
        // Went back to a track that has since been removed from the queue.
        unawaited(playAtIndex(_currentIndex));
        return;
      }
      _currentIndex = at;
      notifyListeners();
      unawaited(_lineUpNext());
    });
    // Only reached when the next track could not be lined up.
    player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) playNext();
    });
    notifyListeners();
  }

  bool _isPlayable(AudioTrack track) => track.source.startsWith('asset:')
      ? BundledAudioService.instance.has(track.source)
      : !track.source.startsWith('http') && File(track.source).existsSync();

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'custom_nasheeds',
      jsonEncode(_customNasheeds.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'saved_queue',
      jsonEncode(_queue.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> playTrackNow(AudioTrack track) async {
    final entry = track.withSource(track.source);
    final existingIdx = _queue.indexWhere((t) => t.id == track.id);
    if (existingIdx >= 0) {
      _queue[existingIdx] = entry;
      _currentIndex = existingIdx;
    } else {
      _queue.insert(0, entry);
      _currentIndex = 0;
    }
    await _persist();
    await _loadAndPlay(entry);
  }

  Future<void> addToQueue(AudioTrack track) async {
    // A copy, so the same track added twice stays two separate entries.
    _queue.add(track.withSource(track.source));
    unawaited(_lineUpNext());
    await _persist();
    notifyListeners();
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    await _loadAndPlay(_queue[index]);
  }

  int _indexInQueue(AudioTrack track) => _queue.indexWhere((t) => identical(t, track));

  Future<bool> _isArabic() async =>
      (await SharedPreferences.getInstance()).getString('lang') != 'en';

  AudioSource _sourceFor(AudioTrack track, bool isAr) {
    // Shown in the media notification and on the lock screen.
    final tag = MediaItem(
      id: track.id,
      title: track.title(isAr),
      artist: track.subtitle(isAr),
    );
    if (!track.source.startsWith('asset:')) return AudioSource.file(track.source, tag: tag);
    final asset = track.source.replaceFirst('asset:', '');
    // On Android read straight from the APK. AudioSource.asset() would load the whole
    // surah in RAM and leave a second copy of it in the cache folder.
    return Platform.isAndroid
        ? AudioSource.uri(Uri.parse('file:///android_asset/flutter_assets/$asset'), tag: tag)
        : AudioSource.asset(asset, tag: tag);
  }

  Future<void> _loadAndPlay(AudioTrack track) async {
    final load = ++_loadCount;
    _ready = false;
    final isAr = await _isArabic();
    if (load != _loadCount) return;
    _loaded
      ..clear()
      ..add(track);
    try {
      await player.setAudioSource(_sourceFor(track, isAr));
      if (load != _loadCount) return;
      _ready = true;
      // play() only completes when playback stops, so it must not be awaited.
      unawaited(player.play());
      await _lineUpNext();
    } on PlayerInterruptedException {
      // Another track was chosen while this one was loading.
    } catch (e) {
      debugPrint('Audio playback error: $e');
      if (load == _loadCount) _loaded.clear();
    }
    notifyListeners();
  }

  /// Puts the track that follows the current one right behind it in the player.
  /// Called again after every change to the queue.
  Future<void> _lineUpNext({bool pickAgain = false}) async {
    final isAr = await _isArabic();
    final i = player.currentIndex;
    if (!_ready || i == null || i >= _loaded.length || _queue.isEmpty) return;
    try {
      if (i + 1 < _loaded.length) {
        final linedUp = _indexInQueue(_loaded[i + 1]);
        if (!pickAgain && (_shuffle ? linedUp >= 0 : linedUp == _nextIndex())) return;
        final end = _loaded.length;
        _loaded.removeRange(i + 1, end);
        unawaited(player.removeAudioSourceRange(i + 1, end));
      }
      final next = _queue[_nextIndex()];
      _loaded.add(next);
      await player.addAudioSource(_sourceFor(next, isAr));
    } catch (e) {
      debugPrint('Could not line up the next track: $e');
    }
  }

  Future<void> _unload() async {
    _loadCount++;
    _ready = false;
    _loaded.clear();
    await player.stop();
    await player.clearAudioSources();
  }

  Future<void> togglePlayPause() async {
    if (player.playing) {
      await player.pause();
    } else if (currentTrack != null && _loaded.isNotEmpty) {
      unawaited(player.play());
    } else if (currentTrack != null) {
      await _loadAndPlay(currentTrack!);
    } else if (_queue.isNotEmpty) {
      await playAtIndex(0);
    }
    notifyListeners();
  }

  int _nextIndex() {
    final step = _shuffle && _queue.length > 1
        ? 1 + DateTime.now().millisecond % (_queue.length - 1)
        : 1;
    return (_currentIndex + step) % _queue.length;
  }

  Future<void> playNext() async {
    if (_queue.isEmpty) return;
    await playAtIndex(_nextIndex());
  }

  Future<void> playPrevious() async {
    if (_queue.isEmpty) return;
    if (player.position.inSeconds > 4) {
      await player.seek(Duration.zero);
      return;
    }
    _currentIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    await _loadAndPlay(_queue[_currentIndex]);
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    unawaited(_lineUpNext(pickAgain: true));
    notifyListeners();
  }

  void toggleRepeatOne() {
    _repeatOne = !_repeatOne;
    unawaited(player.setLoopMode(_repeatOne ? LoopMode.one : LoopMode.off));
    notifyListeners();
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);

    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex += 1;
    }
    unawaited(_lineUpNext());
    await _persist();
    notifyListeners();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _queue.removeAt(index);
    if (_queue.isEmpty) {
      _currentIndex = -1;
      await _unload();
    } else if (index < _currentIndex) {
      _currentIndex -= 1;
    } else if (index == _currentIndex) {
      // The playing track was removed: continue with the one that took its place.
      _currentIndex = _currentIndex.clamp(0, _queue.length - 1);
      if (player.playing) {
        await _loadAndPlay(_queue[_currentIndex]);
      } else {
        await _unload();
      }
    }
    unawaited(_lineUpNext());
    await _persist();
    notifyListeners();
  }

  Future<void> clearQueue() async {
    _queue.clear();
    _currentIndex = -1;
    await _unload();
    await _persist();
    notifyListeners();
  }

  // ---------- Custom Nasheeds Import ----------

  /// On iOS FileType.audio opens the Apple Music library, not the Files app, and
  /// needs a media library permission. Picking by extension opens Files instead.
  Future<FilePickerResult?> _pickAudio({bool allowMultiple = false}) => Platform.isIOS
      ? FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['mp3', 'm4a', 'aac', 'wav'],
          allowMultiple: allowMultiple,
        )
      : FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: allowMultiple);

  Future<int> pickAndImportNasheeds() async {
    final result = await _pickAudio(allowMultiple: true);
    if (result == null) return 0;

    final dir = await StorageService.instance.nasheedsDir;
    int added = 0;

    for (final file in result.files) {
      if (file.path == null) continue;
      final src = File(file.path!);
      final safeName = '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      final dest = await src.copy('${dir.path}/$safeName');
      final cleanTitle = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');

      _customNasheeds.add(AudioTrack(
        id: 'nasheed_${DateTime.now().microsecondsSinceEpoch}_$added',
        titleAr: cleanTitle,
        titleEn: cleanTitle,
        subtitleAr: 'أنشودة مضافة من هاتفك',
        subtitleEn: 'Custom local audio',
        type: AudioTrackType.customNasheed,
        source: dest.path,
        isLocalFile: true,
      ));
      added++;
    }

    await _persist();
    notifyListeners();
    return added;
  }

  Future<void> removeCustomNasheed(String id) async {
    final idx = _customNasheeds.indexWhere((t) => t.id == id);
    if (idx < 0) return;
    final track = _customNasheeds.removeAt(idx);
    for (var i = _queue.length - 1; i >= 0; i--) {
      if (_queue[i].id == id) await removeFromQueue(i);
    }
    try {
      final f = File(track.source);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _persist();
    notifyListeners();
  }

  // ---------- Morning & Evening Adhkar Audio ----------

  Future<bool> pickAdhkarAudio({required bool isMorning}) async {
    final result = await _pickAudio();
    if (result == null || result.files.single.path == null) return false;

    final dir = await StorageService.instance.adhkarAudioDir;
    // The real extension is kept because iOS relies on it to decode the file.
    final ext = result.files.single.extension ?? 'mp3';
    final fileName = '${isMorning ? 'morning' : 'evening'}_adhkar.$ext';
    final dest = await File(result.files.single.path!).copy('${dir.path}/$fileName');

    final prefs = await SharedPreferences.getInstance();
    if (isMorning) {
      _morningAdhkarPath = dest.path;
      await prefs.setString('morning_adhkar_path', dest.path);
    } else {
      _eveningAdhkarPath = dest.path;
      await prefs.setString('evening_adhkar_path', dest.path);
    }
    notifyListeners();
    return true;
  }

  /// A recording picked by the user wins over the bundled one.
  String? _adhkarSource({required bool isMorning}) {
    final picked = isMorning ? _morningAdhkarPath : _eveningAdhkarPath;
    if (picked != null && File(picked).existsSync()) return picked;
    return BundledAudioService.instance.adhkarSource(isMorning: isMorning);
  }

  bool hasAdhkarAudio({required bool isMorning}) => _adhkarSource(isMorning: isMorning) != null;

  Future<bool> playAdhkarAudio({required bool isMorning}) async {
    final source = _adhkarSource(isMorning: isMorning);
    if (source == null) return false;

    await playTrackNow(AudioTrack(
      id: isMorning ? 'adhkar_morning_audio' : 'adhkar_evening_audio',
      titleAr: isMorning ? 'أذكار الصباح (صوت)' : 'أذكار المساء (صوت)',
      titleEn: isMorning ? 'Morning Adhkar (Audio)' : 'Evening Adhkar (Audio)',
      subtitleAr: 'محفوظ بدون إنترنت',
      subtitleEn: 'Offline audio',
      type: isMorning ? AudioTrackType.adhkarMorning : AudioTrackType.adhkarEvening,
      source: source,
      isLocalFile: !source.startsWith('asset:'),
    ));
    return true;
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }
}
