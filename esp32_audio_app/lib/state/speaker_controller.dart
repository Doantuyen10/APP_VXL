import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/services/esp32_api_service.dart';
import 'package:esp32_audio_app/services/media_notification_service.dart';
import 'package:esp32_audio_app/services/youtube_service.dart';
import 'package:esp32_audio_app/utils/filename_normalizer.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SpeakerController extends ChangeNotifier {
  SpeakerController({
    required SpeakerMediaHandler mediaHandler,
    Esp32ApiService? apiService,
    YoutubeService? youtubeService,
  })  : _mediaHandler = mediaHandler,
        _api = apiService ?? Esp32ApiService(),
        _youtube = youtubeService ?? YoutubeService() {
    _wireMediaHandlerCallbacks();
    _seedInitialData();
    _syncMediaPopup();
  }

  final SpeakerMediaHandler _mediaHandler;
  final Esp32ApiService _api;
  final YoutubeService _youtube;

  SpeakerState _state = SpeakerState.initial();
  SpeakerState get state => _state;

  final List<TrackItem> _tracks = [];
  List<TrackItem> get tracks => List.unmodifiable(_tracks);

  final List<RadioStation> _stations = [];
  List<RadioStation> get stations => List.unmodifiable(_stations);

  List<YoutubeTrackResult> _youtubeResults = [];
  List<YoutubeTrackResult> get youtubeResults =>
      List.unmodifiable(_youtubeResults);

  bool _isSearchingYoutube = false;
  bool get isSearchingYoutube => _isSearchingYoutube;

  String? _youtubeNote;
  String? get youtubeNote => _youtubeNote;

  UploadTaskState _uploadTask = const UploadTaskState();
  UploadTaskState get uploadTask => _uploadTask;

  bool _cancelUploadFlag = false;
  Timer? _pollingTimer;
  Timer? _volumeDebounceTimer;

  static const String _prefEspIp = 'esp_ip';
  static const String _prefDemoMode = 'demo_mode';
  static const String _prefPopupEnabled = 'lockscreen_popup';
  static const String _prefCustomRadios = 'custom_radios';

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIp = prefs.getString(_prefEspIp);
      final savedDemo = prefs.getBool(_prefDemoMode);
      final savedPopup = prefs.getBool(_prefPopupEnabled);
      final savedRadiosJson = prefs.getString(_prefCustomRadios);

      if (savedRadiosJson != null && savedRadiosJson.isNotEmpty) {
        final decoded = jsonDecode(savedRadiosJson);
        if (decoded is List) {
          for (final item in decoded.whereType<Map<String, dynamic>>()) {
            final station = RadioStation.fromJson(item);
            if (_stations.every((s) => s.id != station.id)) {
              _stations.add(station);
            }
          }
        }
      }

      _state = _state.copyWith(
        espIp: (savedIp != null && savedIp.isNotEmpty) ? savedIp : _state.espIp,
        isDemoMode: savedDemo ?? _state.isDemoMode,
        lockScreenPopupEnabled: savedPopup ?? _state.lockScreenPopupEnabled,
      );
    } catch (e) {
      debugPrint('SharedPreferences init warning: $e');
    }

    if (!_state.isDemoMode) {
      _startPolling();
      await refreshFromEsp();
    }

    await searchYoutube('Lofi Chill');
    _syncMediaPopup();
    notifyListeners();
  }

  void _wireMediaHandlerCallbacks() {
    _mediaHandler.onPlayRequested = () {
      if (_state.status != PlaybackStatus.playing) {
        togglePlayPause();
      }
    };
    _mediaHandler.onPauseRequested = () {
      if (_state.status == PlaybackStatus.playing) {
        togglePlayPause();
      }
    };
    _mediaHandler.onNextRequested = nextItem;
    _mediaHandler.onPreviousRequested = previousItem;
    _mediaHandler.onStopRequested = stopPlayback;
  }

  void _seedInitialData() {
    _tracks
      ..clear()
      ..addAll(const [
        TrackItem(
          id: 'track_1',
          title: 'Lofi Dem Mua',
          fileName: 'Lofi_Dem_Mua.mp3',
          sizeBytes: 3840120,
          format: 'MP3',
          durationLabel: '03:45',
        ),
        TrackItem(
          id: 'track_2',
          title: 'Acoustic Ca Phe Sang',
          fileName: 'Acoustic_Ca_Phe_Sang.mp3',
          sizeBytes: 4412900,
          format: 'MP3',
          durationLabel: '04:12',
        ),
        TrackItem(
          id: 'track_3',
          title: 'Test Stereo 44kHz PCM',
          fileName: 'Test_Stereo_44kHz_PCM.wav',
          sizeBytes: 8920440,
          format: 'WAV',
          durationLabel: '00:50',
        ),
        TrackItem(
          id: 'track_4',
          title: 'Bien Nho Guitar Moc',
          fileName: 'Bien_Nho_Guitar_Moc.mp3',
          sizeBytes: 5124000,
          format: 'MP3',
          durationLabel: '04:56',
        ),
        TrackItem(
          id: 'track_5',
          title: 'Chillwave Sunset Drive',
          fileName: 'Chillwave_Sunset_Drive.mp3',
          sizeBytes: 3610000,
          format: 'MP3',
          durationLabel: '03:30',
        ),
      ]);

    _stations
      ..clear()
      ..addAll(const [
        RadioStation(
          id: 'radio_jazz_fm',
          name: 'Jazz FM',
          url: 'http://jazz.streamr.ru/jazz-64.mp3',
          genre: 'Jazz / Chill',
        ),
        RadioStation(
          id: 'radio_vov1',
          name: 'VOV1 Thời sự',
          url: 'http://media.kythuatvov.vn:8000/vov1',
          genre: 'Tin tức VN',
        ),
        RadioStation(
          id: 'radio_vov3',
          name: 'VOV3 Âm nhạc',
          url: 'http://media.kythuatvov.vn:8000/vov3',
          genre: 'Nhạc trẻ & Trữ tình',
        ),
        RadioStation(
          id: 'radio_lofi',
          name: 'Lofi Beats Radio',
          url: 'http://stream.laut.fm/lofi',
          genre: 'Lofi / Study',
        ),
        RadioStation(
          id: 'radio_classic',
          name: 'Classic FM 128k',
          url: 'http://media-ice.musicradio.com/ClassicFMMP3',
          genre: 'Giao hưởng',
        ),
      ]);
  }

  TrackItem? get currentTrack {
    if (_tracks.isEmpty) return null;
    for (final t in _tracks) {
      if (t.id == _state.currentTrackId) return t;
    }
    return _tracks.first;
  }

  RadioStation? get currentStation {
    if (_stations.isEmpty) return null;
    for (final s in _stations) {
      if (s.id == _state.currentStationId) return s;
    }
    return _stations.first;
  }

  String get currentDisplayTitle {
    switch (_state.source) {
      case AudioSourceMode.sd:
        return currentTrack?.title ?? 'Chưa chọn bài hát';
      case AudioSourceMode.radio:
        return currentStation?.name ?? 'Chưa chọn đài Radio';
      case AudioSourceMode.bluetooth:
        return _state.btConnected
            ? _state.btDeviceName
            : 'Chờ kết nối Bluetooth';
    }
  }

  String get currentDisplaySubtitle {
    switch (_state.source) {
      case AudioSourceMode.sd:
        final t = currentTrack;
        return t == null
            ? 'Thẻ MicroSD FAT32'
            : '${t.format} · ${t.fileName}';
      case AudioSourceMode.radio:
        final s = currentStation;
        return s == null
            ? 'HTTP MP3 Stream'
            : '${s.genre} · HTTP MP3';
      case AudioSourceMode.bluetooth:
        return _state.btConnected
            ? 'Relay GPIO7: Bật module BT ngoài (A2DP)'
            : 'Relay GPIO7: Sẵn sàng ghép đôi trên điện thoại';
    }
  }

  void _syncMediaPopup() {
    _mediaHandler.syncFromSpeaker(
      _state,
      title: currentDisplayTitle,
      subtitle: currentDisplaySubtitle,
    );
  }

  Future<void> setDemoMode(bool demo) async {
    _state = _state.copyWith(isDemoMode: demo, clearSyncError: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDemoMode, demo);

    if (demo) {
      _stopPolling();
    } else {
      _startPolling();
      await refreshFromEsp();
      await rescanSd();
      await refreshRadiosFromEsp();
    }
    _syncMediaPopup();
    notifyListeners();
  }

  Future<void> connectToApSetupMode() async {
    await updateEspIp('192.168.4.1');
    await setDemoMode(false);
  }

  Future<void> refreshRadiosFromEsp() async {
    if (_state.isDemoMode) return;
    try {
      final fetched = await _api.fetchRadioStations(_state.espIp);
      if (fetched.isNotEmpty) {
        _stations
          ..clear()
          ..addAll(fetched);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> updateEspIp(String ip) async {
    final clean = ip.trim();
    if (clean.isEmpty) return;
    _state = _state.copyWith(espIp: clean, clearSyncError: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefEspIp, clean);
    notifyListeners();
    if (!_state.isDemoMode) {
      await refreshFromEsp();
    }
  }

  void _startPolling() {
    _stopPolling();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => refreshFromEsp(silent: true),
    );
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> refreshFromEsp({bool silent = false}) async {
    if (_state.isDemoMode) return;
    try {
      final payload = await _api.fetchStatus(_state.espIp);
      _state = _state.copyWith(
        source: payload.source,
        status: payload.status,
        volume: payload.volume,
        isMuted: payload.isMuted,
        wifiConnected: payload.wifiConnected,
        apModeActive: payload.apModeActive,
        wifiSsid: payload.wifiSsid,
        wifiRssi: payload.wifiRssi,
        freeHeapKb: payload.freeHeapKb,
        minFreeHeapKb: payload.minFreeHeapKb,
        largestBlockKb: payload.largestBlockKb,
        underrunCount: payload.underrunCount,
        lastCmdLatencyMs: payload.lastCmdLatencyMs > 0
            ? payload.lastCmdLatencyMs
            : _state.lastCmdLatencyMs,
        lastUploadKbps: payload.lastUploadKbps > 0
            ? payload.lastUploadKbps
            : _state.lastUploadKbps,
        currentTrackId: payload.currentTrackId ?? _state.currentTrackId,
        currentStationId: payload.currentStationId ?? _state.currentStationId,
        sdUsedMb: payload.sdUsedMb ?? _state.sdUsedMb,
        sdTotalMb: payload.sdTotalMb ?? _state.sdTotalMb,
        btConnected: payload.btConnected ?? _state.btConnected,
        btDeviceName: payload.btDeviceName ?? _state.btDeviceName,
        clearSyncError: true,
      );
      _syncMediaPopup();
      notifyListeners();
    } catch (e) {
      if (!silent) {
        _state = _state.copyWith(
          lastSyncError: 'Không kết nối được tới ${_state.espIp}: $e',
        );
        notifyListeners();
      }
    }
  }

  Future<void> rescanSd() async {
    if (_state.isDemoMode) {
      _state = _state.copyWith(
        freeHeapKb: 140 + Random().nextInt(14),
        largestBlockKb: 92 + Random().nextInt(12),
      );
      notifyListeners();
      return;
    }
    try {
      final fetched = await _api.fetchTracks(_state.espIp);
      _tracks
        ..clear()
        ..addAll(fetched);
      _state = _state.copyWith(clearSyncError: true);
      notifyListeners();
    } catch (e) {
      _state = _state.copyWith(lastSyncError: 'Lỗi đọc thẻ SD: $e');
      notifyListeners();
    }
  }

  /// Mutual exclusion across SD, Radio, and Bluetooth (per Section 2 & 7.4).
  Future<void> setSourceMode(AudioSourceMode mode) async {
    if (_state.source == mode) return;

    final nextStatus = mode == AudioSourceMode.bluetooth
        ? PlaybackStatus.playing
        : (_state.source == AudioSourceMode.bluetooth
            ? PlaybackStatus.playing
            : _state.status);

    _state = _state.copyWith(
      source: mode,
      status: nextStatus == PlaybackStatus.stopped
          ? PlaybackStatus.playing
          : nextStatus,
      btConnected: mode == AudioSourceMode.bluetooth
          ? true
          : _state.btConnected,
      freeHeapKb: mode == AudioSourceMode.radio ? 128 : 148,
      largestBlockKb: mode == AudioSourceMode.radio ? 84 : 102,
      clearSyncError: true,
    );
    _syncMediaPopup();
    notifyListeners();

    await _dispatchCmd({'cmd': 'set_source', 'source': mode.apiValue});
  }

  Future<void> togglePlayPause() async {
    if (_state.status == PlaybackStatus.uploading) return;
    final nextStatus = _state.status == PlaybackStatus.playing
        ? PlaybackStatus.paused
        : PlaybackStatus.playing;

    _state = _state.copyWith(status: nextStatus, clearSyncError: true);
    _syncMediaPopup();
    notifyListeners();

    await _dispatchCmd({
      'cmd': nextStatus == PlaybackStatus.playing ? 'play' : 'pause',
    });
  }

  Future<void> stopPlayback() async {
    _state = _state.copyWith(status: PlaybackStatus.stopped);
    _syncMediaPopup();
    notifyListeners();
    await _dispatchCmd({'cmd': 'stop'});
  }

  Future<void> nextItem() async {
    if (_state.source == AudioSourceMode.sd && _tracks.isNotEmpty) {
      final idx = _tracks.indexWhere((t) => t.id == _state.currentTrackId);
      final nextIdx = idx < 0 ? 0 : (idx + 1) % _tracks.length;
      await selectTrack(_tracks[nextIdx]);
      return;
    }
    if (_state.source == AudioSourceMode.radio && _stations.isNotEmpty) {
      final idx = _stations.indexWhere((s) => s.id == _state.currentStationId);
      final nextIdx = idx < 0 ? 0 : (idx + 1) % _stations.length;
      await selectStation(_stations[nextIdx]);
      return;
    }
    await _dispatchCmd({'cmd': 'next'});
  }

  Future<void> previousItem() async {
    if (_state.source == AudioSourceMode.sd && _tracks.isNotEmpty) {
      final idx = _tracks.indexWhere((t) => t.id == _state.currentTrackId);
      final prevIdx = idx <= 0 ? _tracks.length - 1 : idx - 1;
      await selectTrack(_tracks[prevIdx]);
      return;
    }
    if (_state.source == AudioSourceMode.radio && _stations.isNotEmpty) {
      final idx = _stations.indexWhere((s) => s.id == _state.currentStationId);
      final prevIdx = idx <= 0 ? _stations.length - 1 : idx - 1;
      await selectStation(_stations[prevIdx]);
      return;
    }
    await _dispatchCmd({'cmd': 'prev'});
  }

  Future<void> selectTrack(TrackItem track) async {
    _state = _state.copyWith(
      source: AudioSourceMode.sd,
      currentTrackId: track.id,
      status: PlaybackStatus.playing,
      clearSyncError: true,
    );
    _syncMediaPopup();
    notifyListeners();

    await _dispatchCmd({
      'cmd': 'play_track',
      'fileName': track.fileName,
      'id': track.id,
    });
  }

  Future<void> deleteTrack(TrackItem track) async {
    if (!_state.isDemoMode) {
      await _api.deleteTrack(_state.espIp, track.fileName);
    }
    _tracks.removeWhere((t) => t.id == track.id);
    final freedMb = track.sizeBytes / (1024 * 1024);
    _state = _state.copyWith(
      sdUsedMb: (_state.sdUsedMb - freedMb).clamp(0.0, _state.sdTotalMb),
      currentTrackId: _state.currentTrackId == track.id
          ? (_tracks.isNotEmpty ? _tracks.first.id : null)
          : _state.currentTrackId,
    );
    _syncMediaPopup();
    notifyListeners();
  }

  Future<void> selectStation(RadioStation station) async {
    _state = _state.copyWith(
      source: AudioSourceMode.radio,
      currentStationId: station.id,
      status: PlaybackStatus.playing,
      clearSyncError: true,
    );
    _syncMediaPopup();
    notifyListeners();

    await _dispatchCmd({
      'cmd': 'play_radio',
      'id': station.id,
      'url': station.url,
      'name': station.name,
    });
  }

  Future<void> addRadioStation({
    required String name,
    required String url,
    required String genre,
  }) async {
    final cleanName = name.trim();
    final cleanUrl = url.trim();
    final cleanGenre = genre.trim().isEmpty ? 'Tổng hợp' : genre.trim();

    final station = RadioStation(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      url: cleanUrl,
      genre: cleanGenre,
      isCustom: true,
    );

    if (!_state.isDemoMode) {
      await _api.addRadioStation(_state.espIp, station);
    }

    _stations.insert(0, station);
    await _persistCustomStations();
    notifyListeners();
  }

  Future<void> deleteRadioStation(RadioStation station) async {
    if (!_state.isDemoMode) {
      await _api.deleteRadioStation(_state.espIp, station.id);
    }
    _stations.removeWhere((s) => s.id == station.id);
    if (_state.currentStationId == station.id && _stations.isNotEmpty) {
      _state = _state.copyWith(currentStationId: _stations.first.id);
    }
    await _persistCustomStations();
    _syncMediaPopup();
    notifyListeners();
  }

  Future<void> _persistCustomStations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final custom = _stations.where((s) => s.isCustom).map((s) => s.toJson()).toList();
      await prefs.setString(_prefCustomRadios, jsonEncode(custom));
    } catch (_) {}
  }

  void setVolume(int value) {
    final clamped = value.clamp(0, 100);
    _state = _state.copyWith(volume: clamped, isMuted: clamped == 0);
    _syncMediaPopup();
    notifyListeners();

    _volumeDebounceTimer?.cancel();
    _volumeDebounceTimer = Timer(const Duration(milliseconds: 120), () {
      _dispatchCmd({'cmd': 'set_volume', 'volume': clamped});
    });
  }

  void stepVolume(int delta) {
    setVolume(_state.volume + delta);
  }

  Future<void> toggleMute() async {
    final nextMuted = !_state.isMuted;
    _state = _state.copyWith(isMuted: nextMuted);
    _syncMediaPopup();
    notifyListeners();
    await _dispatchCmd({'cmd': 'mute', 'muted': nextMuted});
  }

  Future<void> setLockScreenPopupEnabled(bool enabled) async {
    _state = _state.copyWith(lockScreenPopupEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPopupEnabled, enabled);
    _syncMediaPopup();
    notifyListeners();
  }

  void cancelUpload() {
    _cancelUploadFlag = true;
  }

  void clearUploadBanner() {
    if (_uploadTask.isActive) return;
    _uploadTask = const UploadTaskState();
    notifyListeners();
  }

  /// Uploads a local MP3/WAV file to ESP32-C3 SD card.
  /// Automatically pauses SD playback during upload per Section 7.3.
  Future<bool> uploadLocalFile({
    required String originalName,
    required int sizeBytes,
    Stream<List<int>>? byteStream,
  }) async {
    if (!FilenameNormalizer.isSupportedAudioExtension(originalName)) {
      _uploadTask = UploadTaskState(
        originalName: originalName,
        stage: UploadStage.failed,
        errorMessage: 'Chỉ hỗ trợ tệp .mp3 hoặc .wav cho ESP32-C3.',
      );
      notifyListeners();
      return false;
    }

    final freeBytes = (_state.sdTotalMb - _state.sdUsedMb) * 1024 * 1024;
    if (sizeBytes > freeBytes) {
      _uploadTask = UploadTaskState(
        originalName: originalName,
        stage: UploadStage.failed,
        errorMessage: 'Thẻ nhớ SD trên loa không đủ dung lượng trống.',
      );
      notifyListeners();
      return false;
    }

    final normalized = FilenameNormalizer.normalizeForSd(originalName);
    _cancelUploadFlag = false;

    final wasPlayingSd = _state.source == AudioSourceMode.sd &&
        _state.status == PlaybackStatus.playing;
    if (wasPlayingSd) {
      _state = _state.copyWith(status: PlaybackStatus.paused);
      _syncMediaPopup();
    }

    _uploadTask = UploadTaskState(
      originalName: originalName,
      normalizedName: normalized,
      stage: UploadStage.uploadingToEsp,
      progress: 0.0,
      speedKbps: 0.0,
      isFromYoutube: false,
      isActive: true,
    );
    notifyListeners();

    try {
      if (_state.isDemoMode || byteStream == null) {
        await _runSimulatedUpload(normalized: normalized, sizeBytes: sizeBytes);
      } else {
        await _api.uploadFileStream(
          host: _state.espIp,
          fileName: normalized,
          byteStream: byteStream,
          totalBytes: sizeBytes,
          isCancelled: () => _cancelUploadFlag,
          onProgress: (progress, speedKbps) {
            _uploadTask = _uploadTask.copyWith(
              progress: progress,
              speedKbps: speedKbps,
            );
            notifyListeners();
          },
        );
      }

      _registerUploadedTrack(
        originalTitle: originalName.replaceAll(
          RegExp(r'\.(mp3|wav)$', caseSensitive: false),
          '',
        ),
        normalizedFileName: normalized,
        sizeBytes: sizeBytes,
      );

      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.completed,
        progress: 1.0,
        isActive: false,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.failed,
        errorMessage: e.toString(),
        isActive: false,
      );
      notifyListeners();
      return false;
    }
  }

  Future<void> searchYoutube(String query) async {
    _isSearchingYoutube = true;
    _youtubeNote = null;
    notifyListeners();

    final outcome = await _youtube.searchVideos(query);
    _youtubeResults = outcome.results;
    _youtubeNote = outcome.note;
    _isSearchingYoutube = false;
    notifyListeners();
  }

  Future<bool> downloadAndUploadYoutubeTrack(YoutubeTrackResult track) async {
    final normalized = FilenameNormalizer.normalizeForSd(
      track.title,
      defaultExtension: '.mp3',
    );
    _cancelUploadFlag = false;

    final wasPlayingSd = _state.source == AudioSourceMode.sd &&
        _state.status == PlaybackStatus.playing;
    if (wasPlayingSd) {
      _state = _state.copyWith(status: PlaybackStatus.paused);
      _syncMediaPopup();
    }

    _uploadTask = UploadTaskState(
      originalName: track.title,
      normalizedName: normalized,
      stage: UploadStage.fetchingYoutube,
      progress: 0.05,
      speedKbps: 0,
      isFromYoutube: true,
      isActive: true,
    );
    notifyListeners();

    try {
      final prepared = await _youtube.fetchAudioStream(
        track,
        forceDemoStream: _state.isDemoMode,
      );

      if (_cancelUploadFlag) {
        throw StateError('Đã hủy tác vụ YouTube.');
      }

      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.convertingMp3,
        progress: 0.28,
      );
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 450));

      if (_cancelUploadFlag) {
        throw StateError('Đã hủy tác vụ YouTube.');
      }

      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.uploadingToEsp,
        progress: 0.35,
      );
      notifyListeners();

      if (_state.isDemoMode || prepared.isSimulated) {
        await _runSimulatedUpload(
          normalized: normalized,
          sizeBytes: prepared.totalBytes,
          startProgress: 0.35,
        );
      } else {
        await _api.uploadFileStream(
          host: _state.espIp,
          fileName: normalized,
          byteStream: prepared.byteStream,
          totalBytes: prepared.totalBytes,
          isCancelled: () => _cancelUploadFlag,
          onProgress: (p, speed) {
            _uploadTask = _uploadTask.copyWith(
              progress: (0.35 + p * 0.65).clamp(0.0, 1.0),
              speedKbps: speed,
            );
            notifyListeners();
          },
        );
      }

      _registerUploadedTrack(
        originalTitle: track.title,
        normalizedFileName: normalized,
        sizeBytes: prepared.totalBytes,
        durationLabel: track.durationLabel,
      );

      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.completed,
        progress: 1.0,
        isActive: false,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _uploadTask = _uploadTask.copyWith(
        stage: UploadStage.failed,
        errorMessage: e.toString(),
        isActive: false,
      );
      notifyListeners();
      return false;
    }
  }

  Future<void> _runSimulatedUpload({
    required String normalized,
    required int sizeBytes,
    double startProgress = 0.0,
  }) async {
    const steps = 18;
    for (var i = 1; i <= steps; i++) {
      if (_cancelUploadFlag) {
        throw StateError('Đã hủy tải lên loa.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 95));
      final fraction = i / steps;
      final progress = startProgress + fraction * (1.0 - startProgress);
      final speed = 185.0 + (i % 5) * 14.5;
      _uploadTask = _uploadTask.copyWith(
        normalizedName: normalized,
        progress: progress.clamp(0.0, 1.0),
        speedKbps: speed,
      );
      notifyListeners();
    }
  }

  void _registerUploadedTrack({
    required String originalTitle,
    required String normalizedFileName,
    required int sizeBytes,
    String durationLabel = '03:45',
  }) {
    final format = normalizedFileName.toLowerCase().endsWith('.wav')
        ? 'WAV'
        : 'MP3';
    final newTrack = TrackItem(
      id: 'track_${DateTime.now().millisecondsSinceEpoch}',
      title: originalTitle.trim().isEmpty ? normalizedFileName : originalTitle,
      fileName: normalizedFileName,
      sizeBytes: sizeBytes,
      format: format,
      durationLabel: durationLabel,
    );

    _tracks.removeWhere((t) => t.fileName == normalizedFileName);
    _tracks.insert(0, newTrack);

    final addedMb = sizeBytes / (1024 * 1024);
    final recordedKbps = _uploadTask.speedKbps > 0
        ? _uploadTask.speedKbps.round()
        : _state.lastUploadKbps;
    _state = _state.copyWith(
      sdUsedMb: (_state.sdUsedMb + addedMb).clamp(0.0, _state.sdTotalMb),
      lastUploadKbps: recordedKbps,
    );
  }

  Future<String> applyWifiConfig({
    required String ssid,
    required String password,
  }) async {
    final cleanSsid = ssid.trim();
    if (cleanSsid.isEmpty) {
      return 'Tên WiFi (SSID) không được để trống.';
    }
    if (!_state.isDemoMode) {
      await _api.configureWifi(
        host: _state.espIp,
        ssid: cleanSsid,
        password: password,
      );
    }
    _state = _state.copyWith(
      wifiConnected: true,
      wifiSsid: cleanSsid,
      wifiRssi: -48,
      clearSyncError: true,
    );
    notifyListeners();
    return 'Đã gửi cấu hình WiFi "$cleanSsid" tới loa ESP32-C3.';
  }

  Future<String> applyQrPayload(QrConnectionPayload payload) async {
    final actions = <String>[];

    if ((payload.espHost ?? '').isNotEmpty) {
      await updateEspIp(payload.espHost!);
      actions.add('IP loa: ${payload.espHost}');
    }

    if (payload.hasWifi) {
      if (!_state.isDemoMode) {
        try {
          await _api.configureWifi(
            host: _state.espIp,
            ssid: payload.wifiSsid!,
            password: payload.wifiPassword ?? '',
          );
        } catch (_) {
          // Still reflect locally if loa đang ở AP hoặc Demo
        }
      }
      _state = _state.copyWith(
        wifiConnected: true,
        wifiSsid: payload.wifiSsid,
        wifiRssi: -46,
      );
      actions.add('WiFi: ${payload.wifiSsid}');
    }

    if (payload.hasBluetooth) {
      _state = _state.copyWith(
        btConnected: true,
        btDeviceName: payload.btName ?? _state.btDeviceName,
        source: AudioSourceMode.bluetooth,
        status: PlaybackStatus.playing,
      );
      await _dispatchCmd({
        'cmd': 'set_source',
        'source': AudioSourceMode.bluetooth.apiValue,
      });
      actions.add('Bluetooth: ${_state.btDeviceName} (Relay GPIO7 bật)');
    }

    _syncMediaPopup();
    notifyListeners();

    if (actions.isEmpty) {
      return 'Mã QR không chứa thông tin WiFi hoặc Bluetooth hợp lệ.';
    }
    return 'Đã áp dụng từ QR: ${actions.join(' • ')}';
  }

  Future<void> _dispatchCmd(Map<String, dynamic> payload) async {
    if (_state.isDemoMode) return;
    try {
      final latencyMs = await _api.sendCommand(_state.espIp, payload);
      _state = _state.copyWith(
        lastCmdLatencyMs: latencyMs,
        clearSyncError: true,
      );
      notifyListeners();
    } catch (e) {
      _state = _state.copyWith(
        lastSyncError: 'Lỗi gửi lệnh tới ${_state.espIp}: $e',
      );
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _volumeDebounceTimer?.cancel();
    super.dispose();
  }
}
