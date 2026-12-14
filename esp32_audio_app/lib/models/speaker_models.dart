enum AudioSourceMode {
  sd,
  radio,
  bluetooth,
}

extension AudioSourceModeX on AudioSourceMode {
  String get label {
    switch (this) {
      case AudioSourceMode.sd:
        return 'Thẻ SD';
      case AudioSourceMode.radio:
        return 'Radio';
      case AudioSourceMode.bluetooth:
        return 'Bluetooth';
    }
  }

  String get shortBadge {
    switch (this) {
      case AudioSourceMode.sd:
        return 'SD';
      case AudioSourceMode.radio:
        return 'RADIO';
      case AudioSourceMode.bluetooth:
        return 'BT';
    }
  }

  String get apiValue {
    switch (this) {
      case AudioSourceMode.sd:
        return 'sd';
      case AudioSourceMode.radio:
        return 'radio';
      case AudioSourceMode.bluetooth:
        return 'bt';
    }
  }

  static AudioSourceMode fromApi(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'radio':
        return AudioSourceMode.radio;
      case 'bt':
      case 'bluetooth':
        return AudioSourceMode.bluetooth;
      default:
        return AudioSourceMode.sd;
    }
  }
}

enum PlaybackStatus {
  playing,
  paused,
  stopped,
  buffering,
  uploading,
}

extension PlaybackStatusX on PlaybackStatus {
  String get displayLabel {
    switch (this) {
      case PlaybackStatus.playing:
        return 'Đang phát';
      case PlaybackStatus.paused:
        return 'Tạm dừng';
      case PlaybackStatus.stopped:
        return 'Đã dừng';
      case PlaybackStatus.buffering:
        return 'Đang tải luồng...';
      case PlaybackStatus.uploading:
        return 'Đang ghi thẻ SD...';
    }
  }

  static PlaybackStatus fromApi(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'playing':
        return PlaybackStatus.playing;
      case 'paused':
        return PlaybackStatus.paused;
      case 'buffering':
        return PlaybackStatus.buffering;
      case 'uploading':
        return PlaybackStatus.uploading;
      default:
        return PlaybackStatus.stopped;
    }
  }
}

enum UploadStage {
  idle,
  fetchingYoutube,
  convertingMp3,
  uploadingToEsp,
  completed,
  failed,
}

extension UploadStageX on UploadStage {
  String get label {
    switch (this) {
      case UploadStage.idle:
        return 'Chờ xử lý';
      case UploadStage.fetchingYoutube:
        return 'Đang tải âm thanh từ YouTube...';
      case UploadStage.convertingMp3:
        return 'Đang đóng gói MP3 cho ESP32-C3...';
      case UploadStage.uploadingToEsp:
        return 'Đang ghi từng gói 4 KB lên thẻ SD...';
      case UploadStage.completed:
        return 'Tải lên thẻ SD hoàn tất';
      case UploadStage.failed:
        return 'Tải lên thất bại';
    }
  }
}

class TrackItem {
  const TrackItem({
    required this.id,
    required this.title,
    required this.fileName,
    required this.sizeBytes,
    required this.format,
    required this.durationLabel,
  });

  final String id;
  final String title;
  final String fileName;
  final int sizeBytes;
  final String format;
  final String durationLabel;

  factory TrackItem.fromJson(Map<String, dynamic> json) {
    final name = (json['fileName'] ?? json['name'] ?? 'unknown.mp3').toString();
    final lower = name.toLowerCase();
    final detectedFormat = lower.endsWith('.wav') ? 'WAV' : 'MP3';
    final cleanTitle = (json['title'] ??
            name
                .replaceAll(RegExp(r'\.(mp3|wav)$', caseSensitive: false), '')
                .replaceAll('_', ' '))
        .toString();
    return TrackItem(
      id: (json['id'] ?? name).toString(),
      title: cleanTitle,
      fileName: name,
      sizeBytes: (json['sizeBytes'] ?? json['size'] ?? 0) is num
          ? ((json['sizeBytes'] ?? json['size'] ?? 0) as num).toInt()
          : 0,
      format: (json['format'] ?? detectedFormat).toString().toUpperCase(),
      durationLabel: (json['duration'] ?? '--:--').toString(),
    );
  }
}

class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.url,
    required this.genre,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String url;
  final String genre;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'genre': genre,
        'isCustom': isCustom,
      };

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    return RadioStation(
      id: (json['id'] ?? json['url'] ?? '').toString(),
      name: (json['name'] ?? 'Radio').toString(),
      url: (json['url'] ?? '').toString(),
      genre: (json['genre'] ?? 'Tổng hợp').toString(),
      isCustom: json['isCustom'] == true,
    );
  }
}

class YoutubeTrackResult {
  const YoutubeTrackResult({
    required this.videoId,
    required this.title,
    required this.author,
    required this.durationLabel,
    required this.thumbnailUrl,
    required this.estimatedSizeMb,
  });

  final String videoId;
  final String title;
  final String author;
  final String durationLabel;
  final String thumbnailUrl;
  final double estimatedSizeMb;
}

class UploadTaskState {
  const UploadTaskState({
    this.originalName = '',
    this.normalizedName = '',
    this.stage = UploadStage.idle,
    this.progress = 0.0,
    this.speedKbps = 0.0,
    this.isFromYoutube = false,
    this.errorMessage,
    this.isActive = false,
  });

  final String originalName;
  final String normalizedName;
  final UploadStage stage;
  final double progress;
  final double speedKbps;
  final bool isFromYoutube;
  final String? errorMessage;
  final bool isActive;

  UploadTaskState copyWith({
    String? originalName,
    String? normalizedName,
    UploadStage? stage,
    double? progress,
    double? speedKbps,
    bool? isFromYoutube,
    String? errorMessage,
    bool? isActive,
  }) {
    return UploadTaskState(
      originalName: originalName ?? this.originalName,
      normalizedName: normalizedName ?? this.normalizedName,
      stage: stage ?? this.stage,
      progress: progress ?? this.progress,
      speedKbps: speedKbps ?? this.speedKbps,
      isFromYoutube: isFromYoutube ?? this.isFromYoutube,
      errorMessage: errorMessage,
      isActive: isActive ?? this.isActive,
    );
  }
}

enum QrPayloadType {
  wifi,
  bluetooth,
  combined,
  unknown,
}

class QrConnectionPayload {
  const QrConnectionPayload({
    required this.type,
    required this.raw,
    this.wifiSsid,
    this.wifiPassword,
    this.wifiSecurity,
    this.espHost,
    this.btName,
    this.btMac,
    this.btPin,
  });

  final QrPayloadType type;
  final String raw;
  final String? wifiSsid;
  final String? wifiPassword;
  final String? wifiSecurity;
  final String? espHost;
  final String? btName;
  final String? btMac;
  final String? btPin;

  bool get hasWifi => (wifiSsid ?? '').trim().isNotEmpty;
  bool get hasBluetooth =>
      (btName ?? '').trim().isNotEmpty || (btMac ?? '').trim().isNotEmpty;
}

class SpeakerState {
  const SpeakerState({
    required this.source,
    required this.status,
    required this.currentTrackId,
    required this.currentStationId,
    required this.volume,
    required this.isMuted,
    required this.wifiConnected,
    required this.apModeActive,
    required this.wifiSsid,
    required this.wifiRssi,
    required this.espIp,
    required this.isDemoMode,
    required this.freeHeapKb,
    required this.minFreeHeapKb,
    required this.largestBlockKb,
    required this.underrunCount,
    required this.lastCmdLatencyMs,
    required this.lastUploadKbps,
    required this.sdUsedMb,
    required this.sdTotalMb,
    required this.btConnected,
    required this.btDeviceName,
    required this.lockScreenPopupEnabled,
    this.lastSyncError,
  });

  final AudioSourceMode source;
  final PlaybackStatus status;
  final String? currentTrackId;
  final String? currentStationId;
  final int volume;
  final bool isMuted;
  final bool wifiConnected;
  final bool apModeActive;
  final String wifiSsid;
  final int wifiRssi;
  final String espIp;
  final bool isDemoMode;
  final int freeHeapKb;
  final int minFreeHeapKb;
  final int largestBlockKb;
  final int underrunCount;
  final int lastCmdLatencyMs;
  final int lastUploadKbps;
  final double sdUsedMb;
  final double sdTotalMb;
  final bool btConnected;
  final String btDeviceName;
  final bool lockScreenPopupEnabled;
  final String? lastSyncError;

  factory SpeakerState.initial() {
    return const SpeakerState(
      source: AudioSourceMode.radio,
      status: PlaybackStatus.playing,
      currentTrackId: 'track_1',
      currentStationId: 'radio_jazz_fm',
      volume: 65,
      isMuted: false,
      wifiConnected: true,
      apModeActive: false,
      wifiSsid: 'ESP32_Audio_Home',
      wifiRssi: -54,
      espIp: '192.168.1.50',
      isDemoMode: true,
      freeHeapKb: 142,
      minFreeHeapKb: 118,
      largestBlockKb: 96,
      underrunCount: 0,
      lastCmdLatencyMs: 24,
      lastUploadKbps: 192,
      sdUsedMb: 428.5,
      sdTotalMb: 15200.0,
      btConnected: false,
      btDeviceName: 'ESP32-C3-BT-Audio',
      lockScreenPopupEnabled: true,
      lastSyncError: null,
    );
  }

  SpeakerState copyWith({
    AudioSourceMode? source,
    PlaybackStatus? status,
    String? currentTrackId,
    String? currentStationId,
    int? volume,
    bool? isMuted,
    bool? wifiConnected,
    bool? apModeActive,
    String? wifiSsid,
    int? wifiRssi,
    String? espIp,
    bool? isDemoMode,
    int? freeHeapKb,
    int? minFreeHeapKb,
    int? largestBlockKb,
    int? underrunCount,
    int? lastCmdLatencyMs,
    int? lastUploadKbps,
    double? sdUsedMb,
    double? sdTotalMb,
    bool? btConnected,
    String? btDeviceName,
    bool? lockScreenPopupEnabled,
    String? lastSyncError,
    bool clearSyncError = false,
  }) {
    return SpeakerState(
      source: source ?? this.source,
      status: status ?? this.status,
      currentTrackId: currentTrackId ?? this.currentTrackId,
      currentStationId: currentStationId ?? this.currentStationId,
      volume: volume ?? this.volume,
      isMuted: isMuted ?? this.isMuted,
      wifiConnected: wifiConnected ?? this.wifiConnected,
      apModeActive: apModeActive ?? this.apModeActive,
      wifiSsid: wifiSsid ?? this.wifiSsid,
      wifiRssi: wifiRssi ?? this.wifiRssi,
      espIp: espIp ?? this.espIp,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      freeHeapKb: freeHeapKb ?? this.freeHeapKb,
      minFreeHeapKb: minFreeHeapKb ?? this.minFreeHeapKb,
      largestBlockKb: largestBlockKb ?? this.largestBlockKb,
      underrunCount: underrunCount ?? this.underrunCount,
      lastCmdLatencyMs: lastCmdLatencyMs ?? this.lastCmdLatencyMs,
      lastUploadKbps: lastUploadKbps ?? this.lastUploadKbps,
      sdUsedMb: sdUsedMb ?? this.sdUsedMb,
      sdTotalMb: sdTotalMb ?? this.sdTotalMb,
      btConnected: btConnected ?? this.btConnected,
      btDeviceName: btDeviceName ?? this.btDeviceName,
      lockScreenPopupEnabled:
          lockScreenPopupEnabled ?? this.lockScreenPopupEnabled,
      lastSyncError:
          clearSyncError ? null : (lastSyncError ?? this.lastSyncError),
    );
  }
}
