import 'dart:async';
import 'dart:math';

import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YoutubeSearchOutcome {
  const YoutubeSearchOutcome({
    required this.results,
    required this.usedOfflineFallback,
    this.note,
  });

  final List<YoutubeTrackResult> results;
  final bool usedOfflineFallback;
  final String? note;
}

class YoutubePreparedAudio {
  const YoutubePreparedAudio({
    required this.byteStream,
    required this.totalBytes,
    required this.isSimulated,
    required this.sourceContainerNote,
  });

  final Stream<List<int>> byteStream;
  final int totalBytes;
  final bool isSimulated;
  final String sourceContainerNote;
}

class YoutubeService {
  Future<YoutubeSearchOutcome> searchVideos(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const YoutubeSearchOutcome(
        results: _curatedFallbackTracks,
        usedOfflineFallback: true,
      );
    }

    final yt = YoutubeExplode();
    try {
      final searchList = await yt.search
          .search(trimmed)
          .timeout(const Duration(seconds: 8));

      final results = <YoutubeTrackResult>[];
      for (final video in searchList.take(12)) {
        final duration = video.duration ?? const Duration(minutes: 3, seconds: 45);
        // Estimate 128 kbps MP3 size (~16 KB/sec)
        final estMb = ((duration.inSeconds * 16.0) / 1024.0).clamp(0.8, 25.0);
        results.add(
          YoutubeTrackResult(
            videoId: video.id.value,
            title: video.title,
            author: video.author,
            durationLabel: _formatDuration(duration),
            thumbnailUrl: video.thumbnails.mediumResUrl,
            estimatedSizeMb: double.parse(estMb.toStringAsFixed(1)),
          ),
        );
      }

      if (results.isEmpty) {
        return YoutubeSearchOutcome(
          results: _filterFallback(trimmed),
          usedOfflineFallback: true,
          note: 'Không tìm thấy kết quả trực tuyến, hiển thị gợi ý có sẵn.',
        );
      }

      return YoutubeSearchOutcome(
        results: results,
        usedOfflineFallback: false,
      );
    } catch (_) {
      return YoutubeSearchOutcome(
        results: _filterFallback(trimmed),
        usedOfflineFallback: true,
        note: 'Đang dùng kết quả mẫu (offline hoặc mạng chặn YouTube).',
      );
    } finally {
      yt.close();
    }
  }

  /// Fetches the audio-only stream from YouTube via `youtube_explode_dart`.
  /// Note: YouTube serves AAC/Opus in M4A/WebM containers; in production,
  /// plug `ffmpeg_kit_flutter_audio` here to transcode to 128kbps MP3 before
  /// streaming to ESP32-C3's libhelix MP3 decoder if raw stream isn't MP3.
  Future<YoutubePreparedAudio> fetchAudioStream(
    YoutubeTrackResult track, {
    required bool forceDemoStream,
  }) async {
    if (forceDemoStream) {
      final targetBytes =
          (track.estimatedSizeMb * 1024 * 1024).round().clamp(128 * 1024, 6 * 1024 * 1024);
      return YoutubePreparedAudio(
        byteStream: _buildDemoStream(targetBytes),
        totalBytes: targetBytes,
        isSimulated: true,
        sourceContainerNote: 'Demo MP3 128 kbps stream',
      );
    }

    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streamsClient
          .getManifest(track.videoId)
          .timeout(const Duration(seconds: 10));
      final audioInfo = manifest.audioOnly.withHighestBitrate();
      final totalBytes = audioInfo.size.totalBytes;
      final stream = yt.videos.streamsClient.get(audioInfo);

      final controller = StreamController<List<int>>();
      stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: () {
          yt.close();
          controller.close();
        },
        cancelOnError: true,
      );

      return YoutubePreparedAudio(
        byteStream: controller.stream,
        totalBytes: totalBytes,
        isSimulated: false,
        sourceContainerNote:
            'Audio stream (${audioInfo.container.name}) • Cần FFmpeg sang MP3 nếu ESP32 chưa hỗ trợ ${audioInfo.container.name}',
      );
    } catch (_) {
      yt.close();
      final targetBytes =
          (track.estimatedSizeMb * 1024 * 1024).round().clamp(128 * 1024, 5 * 1024 * 1024);
      return YoutubePreparedAudio(
        byteStream: _buildDemoStream(targetBytes),
        totalBytes: targetBytes,
        isSimulated: true,
        sourceContainerNote: 'Fallback Demo MP3 stream',
      );
    }
  }

  Stream<List<int>> _buildDemoStream(int totalBytes) async* {
    const chunkSize = 32768;
    final packet = List<int>.filled(chunkSize, 0xAA);
    var sent = 0;
    while (sent < totalBytes) {
      final remaining = min(chunkSize, totalBytes - sent);
      yield remaining == chunkSize ? packet : packet.sublist(0, remaining);
      sent += remaining;
      await Future<void>.delayed(const Duration(milliseconds: 28));
    }
  }

  static List<YoutubeTrackResult> _filterFallback(String query) {
    final lower = query.toLowerCase();
    final matched = _curatedFallbackTracks
        .where(
          (item) =>
              item.title.toLowerCase().contains(lower) ||
              item.author.toLowerCase().contains(lower),
        )
        .toList();
    return matched.isNotEmpty ? matched : _curatedFallbackTracks;
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (duration.inHours > 0) {
      return '${duration.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  static const List<YoutubeTrackResult> _curatedFallbackTracks = [
    YoutubeTrackResult(
      videoId: 'jfKfPfyJRdk',
      title: 'Lofi Hip Hop Chill Beats để học bài và lập trình',
      author: 'Lofi Girl',
      durationLabel: '03:42',
      thumbnailUrl: 'https://i.ytimg.com/vi/jfKfPfyJRdk/mqdefault.jpg',
      estimatedSizeMb: 3.5,
    ),
    YoutubeTrackResult(
      videoId: '5qap5aO4i9A',
      title: 'Acoustic Nhẹ Nhàng Quán Cà Phê Cuối Tuần',
      author: 'Acoustic Chill VN',
      durationLabel: '04:18',
      thumbnailUrl: 'https://i.ytimg.com/vi/5qap5aO4i9A/mqdefault.jpg',
      estimatedSizeMb: 4.0,
    ),
    YoutubeTrackResult(
      videoId: 'DWcJFNfaw9c',
      title: 'Jazz Piano Đêm Khuya Thư Giãn',
      author: 'Cafe Music BGM',
      durationLabel: '04:55',
      thumbnailUrl: 'https://i.ytimg.com/vi/DWcJFNfaw9c/mqdefault.jpg',
      estimatedSizeMb: 4.6,
    ),
    YoutubeTrackResult(
      videoId: '4xDzrJKXOOY',
      title: 'Synthwave & Chillwave Đêm Thành Phố',
      author: 'Synthwave Radio',
      durationLabel: '03:58',
      thumbnailUrl: 'https://i.ytimg.com/vi/4xDzrJKXOOY/mqdefault.jpg',
      estimatedSizeMb: 3.7,
    ),
    YoutubeTrackResult(
      videoId: 'n61ULEU7CO0',
      title: 'Nhạc Trịnh Công Sơn Acoustic Không Lời',
      author: 'Guitar Mộc Studio',
      durationLabel: '05:12',
      thumbnailUrl: 'https://i.ytimg.com/vi/n61ULEU7CO0/mqdefault.jpg',
      estimatedSizeMb: 4.9,
    ),
  ];
}
