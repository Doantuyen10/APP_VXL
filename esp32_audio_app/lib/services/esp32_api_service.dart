import 'dart:async';
import 'dart:convert';

import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:http/http.dart' as http;

class Esp32StatusPayload {
  const Esp32StatusPayload({
    required this.source,
    required this.status,
    required this.volume,
    required this.isMuted,
    required this.wifiConnected,
    required this.apModeActive,
    required this.wifiSsid,
    required this.wifiRssi,
    required this.freeHeapKb,
    required this.minFreeHeapKb,
    required this.largestBlockKb,
    required this.underrunCount,
    required this.lastCmdLatencyMs,
    required this.lastUploadKbps,
    this.currentTrackId,
    this.currentStationId,
    this.sdUsedMb,
    this.sdTotalMb,
    this.btConnected,
    this.btDeviceName,
  });

  final AudioSourceMode source;
  final PlaybackStatus status;
  final int volume;
  final bool isMuted;
  final bool wifiConnected;
  final bool apModeActive;
  final String wifiSsid;
  final int wifiRssi;
  final int freeHeapKb;
  final int minFreeHeapKb;
  final int largestBlockKb;
  final int underrunCount;
  final int lastCmdLatencyMs;
  final int lastUploadKbps;
  final String? currentTrackId;
  final String? currentStationId;
  final double? sdUsedMb;
  final double? sdTotalMb;
  final bool? btConnected;
  final String? btDeviceName;

  factory Esp32StatusPayload.fromJson(Map<String, dynamic> json) {
    return Esp32StatusPayload(
      source: AudioSourceModeX.fromApi(json['source']?.toString()),
      status: PlaybackStatusX.fromApi(json['status']?.toString()),
      volume: (json['volume'] as num?)?.toInt().clamp(0, 100) ?? 65,
      isMuted: json['muted'] == true,
      wifiConnected: json['wifiConnected'] != false,
      apModeActive: json['apModeActive'] == true,
      wifiSsid: (json['wifiSsid'] ?? 'ESP32_WiFi').toString(),
      wifiRssi: (json['rssi'] as num?)?.toInt() ?? -58,
      freeHeapKb: (json['freeHeapKb'] as num?)?.toInt() ?? 130,
      minFreeHeapKb: (json['minFreeHeapKb'] as num?)?.toInt() ?? 112,
      largestBlockKb: (json['largestBlockKb'] as num?)?.toInt() ?? 84,
      underrunCount: (json['underrunCount'] as num?)?.toInt() ?? 0,
      lastCmdLatencyMs: (json['lastCmdLatencyMs'] as num?)?.toInt() ?? 0,
      lastUploadKbps: (json['lastUploadKbps'] as num?)?.toInt() ?? 0,
      currentTrackId: json['trackId']?.toString(),
      currentStationId: json['stationId']?.toString(),
      sdUsedMb: (json['sdUsedMb'] as num?)?.toDouble(),
      sdTotalMb: (json['sdTotalMb'] as num?)?.toDouble(),
      btConnected: json['btConnected'] as bool?,
      btDeviceName: json['btDeviceName']?.toString(),
    );
  }
}

class Esp32ApiService {
  Esp32ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 4);

  Uri _uri(String host, String path, [Map<String, String>? query]) {
    final cleanHost = host.replaceAll(RegExp(r'^https?://'), '').trim();
    return Uri(
      scheme: 'http',
      host: cleanHost,
      path: path,
      queryParameters: query,
    );
  }

  Future<Esp32StatusPayload> fetchStatus(String host) async {
    final response = await _client.get(_uri(host, '/status')).timeout(_timeout);
    _ensureSuccess(response, 'GET /status');
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return Esp32StatusPayload.fromJson(json);
  }

  Future<int> sendCommand(String host, Map<String, dynamic> payload) async {
    final sw = Stopwatch()..start();
    final response = await _client
        .post(
          _uri(host, '/cmd'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    sw.stop();
    _ensureSuccess(response, 'POST /cmd');
    return sw.elapsedMilliseconds;
  }

  Future<List<TrackItem>> fetchTracks(String host) async {
    final response = await _client.get(_uri(host, '/tracks')).timeout(_timeout);
    _ensureSuccess(response, 'GET /tracks');
    final decoded = jsonDecode(response.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map<String, dynamic> && decoded['tracks'] is List)
            ? decoded['tracks'] as List
            : <dynamic>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(TrackItem.fromJson)
        .toList();
  }

  Future<void> deleteTrack(String host, String fileName) async {
    final response = await _client
        .delete(_uri(host, '/tracks', {'name': fileName}))
        .timeout(_timeout);
    _ensureSuccess(response, 'DELETE /tracks');
  }

  /// Streams raw file bytes in ~4 KB packets to POST /upload?name=<normalized>
  /// matching Section 7.1 & 7.3 of the ESP32-C3 specification.
  Future<void> uploadFileStream({
    required String host,
    required String fileName,
    required Stream<List<int>> byteStream,
    required int totalBytes,
    required void Function(double progress, double speedKbps) onProgress,
    bool Function()? isCancelled,
  }) async {
    final request = http.StreamedRequest(
      'POST',
      _uri(host, '/upload', {'name': fileName}),
    );
    request.contentLength = totalBytes > 0 ? totalBytes : null;
    request.headers['Content-Type'] = 'application/octet-stream';
    request.headers['X-File-Name'] = fileName;

    final startTime = DateTime.now();
    var sentBytes = 0;

    final responseFuture = _client.send(request);

    try {
      await for (final chunk in byteStream) {
        if (isCancelled != null && isCancelled()) {
          request.sink.close();
          throw StateError('Đã hủy tải tệp lên loa.');
        }

        // Slice large chunks into 4 KB packets to avoid overwhelming ESP32-C3 RAM
        const packetSize = 4096;
        for (var offset = 0; offset < chunk.length; offset += packetSize) {
          final end = (offset + packetSize < chunk.length)
              ? offset + packetSize
              : chunk.length;
          request.sink.add(chunk.sublist(offset, end));
          sentBytes += (end - offset);

          final elapsedMs =
              DateTime.now().difference(startTime).inMilliseconds.clamp(1, 3600000);
          final speedKbps = (sentBytes / 1024.0) / (elapsedMs / 1000.0);
          final progress =
              totalBytes > 0 ? (sentBytes / totalBytes).clamp(0.0, 1.0) : 0.5;
          onProgress(progress, speedKbps);
        }
      }
    } finally {
      await request.sink.close();
    }

    final response = await responseFuture.timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'Upload lỗi HTTP ${response.statusCode}',
        request.url,
      );
    }
  }

  Future<List<RadioStation>> fetchRadioStations(String host) async {
    final response = await _client.get(_uri(host, '/radio')).timeout(_timeout);
    _ensureSuccess(response, 'GET /radio');
    final decoded = jsonDecode(response.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map<String, dynamic> && decoded['stations'] is List)
            ? decoded['stations'] as List
            : <dynamic>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RadioStation.fromJson)
        .toList();
  }

  Future<void> addRadioStation(String host, RadioStation station) async {
    final response = await _client
        .post(
          _uri(host, '/radio/add'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(station.toJson()),
        )
        .timeout(_timeout);
    _ensureSuccess(response, 'POST /radio/add');
  }

  Future<void> deleteRadioStation(String host, String stationId) async {
    final response = await _client
        .delete(_uri(host, '/radio', {'id': stationId}))
        .timeout(_timeout);
    _ensureSuccess(response, 'DELETE /radio');
  }

  Future<void> configureWifi({
    required String host,
    required String ssid,
    required String password,
  }) async {
    final response = await _client
        .post(
          _uri(host, '/wifi/config'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'ssid': ssid, 'password': password}),
        )
        .timeout(_timeout);
    _ensureSuccess(response, 'POST /wifi/config');
  }

  void _ensureSuccess(http.Response response, String label) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        '$label trả về mã ${response.statusCode}',
        response.request?.url,
      );
    }
  }
}
