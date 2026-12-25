import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_track.dart';
import 'storage_service.dart';

/// Unified, low-memory audio engine with Queue management.
/// Plays Quran surahs (local or stream), Morning/Evening Adhkar audio,
/// and user-imported custom Nasheeds seamlessly in ONE queue.
class AudioQueueService extends ChangeNotifier {
  final AudioPlayer player = AudioPlayer();

  List<AudioTrack> _queue = [];
  List<AudioTrack> _customNasheeds = [];
  int _currentIndex = -1;
  bool _shuffle = false;
  bool _repeatOne = false;
  String? _morningAdhkarPath;
  String? _eveningAdhkarPath;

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

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final nasheedsJson = prefs.getString('custom_nasheeds');
    if (nasheedsJson != null) {
      final list = jsonDecode(nasheedsJson) as List;
      _customNasheeds = list
          .map((e) => AudioTrack.fromJson(e as Map<String, dynamic>))
          .where((t) => File(t.source).existsSync())
          .toList();
    }
    final queueJson = prefs.getString('saved_queue');
    if (queueJson != null) {
      final list = jsonDecode(queueJson) as List;
      _queue = list.map((e) => AudioTrack.fromJson(e as Map<String, dynamic>)).toList();
    }
    _morningAdhkarPath = prefs.getString('morning_adhkar_path');
    _eveningAdhkarPath = prefs.getString('evening_adhkar_path');

    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (_repeatOne) {
          player.seek(Duration.zero);
          player.play();
        } else {
          playNext();
        }
      }
      notifyListeners();
    });
    notifyListeners();
  }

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
    final existingIdx = _queue.indexWhere((t) => t.id == track.id);
    if (existingIdx >= 0) {
      _currentIndex = existingIdx;
    } else {
      _queue.insert(0, track);
      _currentIndex = 0;
    }
    await _persist();
    await _loadAndPlay(track);
  }

  Future<void> addToQueue(AudioTrack track) async {
    _queue.add(track);
    await _persist();
    notifyListeners();
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    await _loadAndPlay(_queue[index]);
  }

  Future<void> _loadAndPlay(AudioTrack track) async {
    try {
      if (track.source.startsWith('asset:')) {
        await player.setAsset(track.source.replaceFirst('asset:', ''));
      } else if (track.isLocalFile || (!track.source.startsWith('http'))) {
        await player.setFilePath(track.source);
      } else {
        await player.setUrl(track.source);
      }
      await player.play();
    } catch (e) {
      debugPrint('Audio playback error: $e');
    }
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (player.playing) {
      await player.pause();
    } else if (currentTrack != null) {
      await player.play();
    } else if (_queue.isNotEmpty) {
      await playAtIndex(0);
    }
    notifyListeners();
  }

  Future<void> playNext() async {
    if (_queue.isEmpty) return;
    if (_shuffle && _queue.length > 1) {
      _currentIndex = (_currentIndex + 1 + (DateTime.now().millisecond % (_queue.length - 1))) %
          _queue.length;
    } else {
      _currentIndex = (_currentIndex + 1) % _queue.length;
    }
    await _loadAndPlay(_queue[_currentIndex]);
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
    notifyListeners();
  }

  void toggleRepeatOne() {
    _repeatOne = !_repeatOne;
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
    await _persist();
    notifyListeners();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _queue.removeAt(index);
    if (_queue.isEmpty) {
      _currentIndex = -1;
      await player.stop();
    } else if (index < _currentIndex) {
      _currentIndex -= 1;
    } else if (index == _currentIndex) {
      _currentIndex = _currentIndex.clamp(0, _queue.length - 1);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> clearQueue() async {
    _queue.clear();
    _currentIndex = -1;
    await player.stop();
    await _persist();
    notifyListeners();
  }

  // ---------- Custom Nasheeds Import ----------

  Future<int> pickAndImportNasheeds() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
    );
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
    try {
      final f = File(track.source);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _persist();
    notifyListeners();
  }

  // ---------- Morning & Evening Adhkar Audio ----------

  Future<bool> pickAdhkarAudio({required bool isMorning}) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result == null || result.files.single.path == null) return false;

    final dir = await StorageService.instance.adhkarAudioDir;
    final fileName = isMorning ? 'morning_adhkar.mp3' : 'evening_adhkar.mp3';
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

  Future<bool> playAdhkarAudio({required bool isMorning}) async {
    final path = isMorning ? _morningAdhkarPath : _eveningAdhkarPath;
    if (path == null || !File(path).existsSync()) return false;

    await playTrackNow(AudioTrack(
      id: isMorning ? 'adhkar_morning_audio' : 'adhkar_evening_audio',
      titleAr: isMorning ? 'أذكار الصباح (صوت)' : 'أذكار المساء (صوت)',
      titleEn: isMorning ? 'Morning Adhkar (Audio)' : 'Evening Adhkar (Audio)',
      subtitleAr: 'محفوظ بدون إنترنت',
      subtitleEn: 'Offline audio',
      type: isMorning ? AudioTrackType.adhkarMorning : AudioTrackType.adhkarEvening,
      source: path,
      isLocalFile: true,
    ));
    return true;
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }
}
