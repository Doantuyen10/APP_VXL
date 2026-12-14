import 'dart:math' as math;

import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/qr_parser.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

enum TftSimScreen {
  nowPlaying,
  sourceMenu,
  itemList,
  qrConnect,
  upload,
}

/// Pixel-accurate 240 x 240 ST7789 hardware display + KY-040 rotary encoder
/// simulator matching `esp32_c3_firmware/src/tft_ui.cpp`.
class TftDisplayPreview extends StatefulWidget {
  const TftDisplayPreview({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const Dialog(
        backgroundColor: AppColors.bgSurface,
        insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        child: TftDisplayPreview(),
      ),
    );
  }

  @override
  State<TftDisplayPreview> createState() => _TftDisplayPreviewState();
}

class _TftDisplayPreviewState extends State<TftDisplayPreview> {
  TftSimScreen _screen = TftSimScreen.nowPlaying;
  int _menuIndex = 0;
  int _listIndex = 0;
  int _qrMode = 0; // 0: Combo, 1: WiFi, 2: Bluetooth
  bool _lastUploadActive = false;

  void _rotateEncoder(SpeakerController controller, int delta) {
    if (_screen == TftSimScreen.nowPlaying) {
      controller.stepVolume(delta * 5);
    } else if (_screen == TftSimScreen.sourceMenu) {
      setState(() {
        _menuIndex = (_menuIndex + (delta > 0 ? 1 : 4)) % 5;
      });
    } else if (_screen == TftSimScreen.itemList) {
      final count = _itemCount(controller);
      if (count > 0) {
        setState(() {
          _listIndex = (_listIndex + (delta > 0 ? 1 : count - 1)) % count;
        });
      }
    } else if (_screen == TftSimScreen.qrConnect) {
      setState(() {
        _qrMode = (_qrMode + (delta > 0 ? 1 : 2)) % 3;
      });
    }
  }

  void _shortPress(SpeakerController controller) {
    if (_screen == TftSimScreen.nowPlaying) {
      controller.togglePlayPause();
    } else if (_screen == TftSimScreen.sourceMenu) {
      if (_menuIndex < 3) {
        controller.setSourceMode(AudioSourceMode.values[_menuIndex]);
        setState(() => _screen = TftSimScreen.nowPlaying);
      } else if (_menuIndex == 3) {
        setState(() {
          _listIndex = 0;
          _screen = TftSimScreen.itemList;
        });
      } else {
        setState(() => _screen = TftSimScreen.qrConnect);
      }
    } else if (_screen == TftSimScreen.itemList) {
      if (controller.state.source == AudioSourceMode.radio) {
        if (_listIndex < controller.stations.length) {
          controller.selectStation(controller.stations[_listIndex]);
        }
      } else {
        if (_listIndex < controller.tracks.length) {
          controller.selectTrack(controller.tracks[_listIndex]);
        }
      }
      setState(() => _screen = TftSimScreen.nowPlaying);
    } else if (_screen == TftSimScreen.qrConnect) {
      setState(() => _screen = TftSimScreen.nowPlaying);
    }
  }

  void _longPress() {
    setState(() {
      _screen = _screen == TftSimScreen.nowPlaying
          ? TftSimScreen.sourceMenu
          : TftSimScreen.nowPlaying;
    });
  }

  int _itemCount(SpeakerController controller) {
    return controller.state.source == AudioSourceMode.radio
        ? controller.stations.length
        : controller.tracks.length;
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final isUploading = controller.uploadTask.isActive;
    if (isUploading && !_lastUploadActive) {
      _screen = TftSimScreen.upload;
    } else if (!isUploading &&
        _lastUploadActive &&
        _screen == TftSimScreen.upload) {
      _screen = TftSimScreen.nowPlaying;
    }
    _lastUploadActive = isUploading;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Màn hình ST7789 (240 × 240)',
                    style: AppType.heading,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded,
                      color: AppColors.inkMuted),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Đồng bộ trực tiếp với bộ điều khiển ESP32-C3 và nút xoay KY-040.',
                style: AppType.small,
              ),
            ),
            const SizedBox(height: 14),
            HardwareSegmentedControl<TftSimScreen>(
              items: TftSimScreen.values,
              selected: _screen,
              labelBuilder: (s) {
                switch (s) {
                  case TftSimScreen.nowPlaying:
                    return 'Chính';
                  case TftSimScreen.sourceMenu:
                    return 'Menu';
                  case TftSimScreen.itemList:
                    return 'DS';
                  case TftSimScreen.qrConnect:
                    return 'QR';
                  case TftSimScreen.upload:
                    return 'Upload';
                }
              },
              onChanged: (next) => setState(() => _screen = next),
            ),
            const SizedBox(height: 18),

            // Hardware Bezel housing exact 240 x 240 logical pixel canvas
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.inkPrimary,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.inkPrimary.alphaPct(0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: _Tft240Canvas(
                    screen: _screen,
                    controller: controller,
                    menuIndex: _menuIndex,
                    listIndex: _listIndex,
                    qrMode: _qrMode,
                    onSelectMode: (mode) => controller.setSourceMode(mode),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Physical KY-040 Rotary Encoder Simulator Controls
            const Text('Nút xoay KY-040 (GPIO18 / 19 / 9)',
                style: AppType.smallStrong),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _rotateEncoder(controller, -1),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Xoay -'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _shortPress(controller),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Nhấn'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _longPress,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Giữ'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _rotateEncoder(controller, 1),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Xoay +'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tft240Canvas extends StatelessWidget {
  const _Tft240Canvas({
    required this.screen,
    required this.controller,
    required this.menuIndex,
    required this.listIndex,
    required this.qrMode,
    required this.onSelectMode,
  });

  final TftSimScreen screen;
  final SpeakerController controller;
  final int menuIndex;
  final int listIndex;
  final int qrMode;
  final ValueChanged<AudioSourceMode> onSelectMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 240,
      color: AppColors.bgCanvas,
      child: switch (screen) {
        TftSimScreen.nowPlaying => _buildNowPlaying(),
        TftSimScreen.sourceMenu => _buildSourceMenu(),
        TftSimScreen.itemList => _buildItemList(),
        TftSimScreen.qrConnect => _buildQrScreen(),
        TftSimScreen.upload => _buildUploadScreen(),
      },
    );
  }

  Widget _buildNowPlaying() {
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;

    return Column(
      children: [
        // Top bar (h = 32): Clear 3-mode strip (SD | Radio | BT) + Mode-aware icon
        SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                _TftModeTab(
                  label: 'SD',
                  active: s.source == AudioSourceMode.sd,
                  onTap: () => onSelectMode(AudioSourceMode.sd),
                ),
                const SizedBox(width: 10),
                _TftModeTab(
                  label: 'Radio',
                  active: s.source == AudioSourceMode.radio,
                  onTap: () => onSelectMode(AudioSourceMode.radio),
                ),
                const SizedBox(width: 10),
                _TftModeTab(
                  label: 'BT',
                  active: s.source == AudioSourceMode.bluetooth,
                  onTap: () => onSelectMode(AudioSourceMode.bluetooth),
                ),
                const Spacer(),
                if (s.source == AudioSourceMode.radio)
                  CustomPaint(
                    key: const ValueKey<String>('tft_wifi_icon'),
                    size: const Size(20, 16),
                    painter: _TftWifiIconPainter(
                      connected: s.wifiConnected,
                      rssi: s.wifiRssi,
                    ),
                  )
                else if (s.source == AudioSourceMode.bluetooth)
                  const Icon(
                    Icons.bluetooth_rounded,
                    key: ValueKey<String>('tft_bt_icon'),
                    size: 17,
                    color: AppColors.accent,
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),

        // Center Dial (84x84)
        const SizedBox(height: 10),
        CustomPaint(
          size: const Size(84, 84),
          painter: _TftDialPainter(
            source: s.source,
            isPlaying: isPlaying,
            volume: s.isMuted ? 0 : s.volume,
          ),
        ),
        const SizedBox(height: 6),

        // Title & Subtitle
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            controller.currentDisplayTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppType.fontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: AppColors.inkPrimary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            '${s.status.displayLabel} · ${s.source == AudioSourceMode.radio ? 'HTTP MP3' : s.source == AudioSourceMode.sd ? 'MP3 SD' : 'Relay GPIO7'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppType.fontFamily,
              fontSize: 13,
              color: AppColors.inkMuted,
            ),
          ),
        ),

        const Spacer(),
        const Divider(height: 1, color: AppColors.hairline),

        // Bottom Volume Fader
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  const Text(
                    'Âm lượng',
                    style: TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    s.isMuted ? 'Tắt' : '${s.volume}%',
                    style: AppType.tabular(
                      TextStyle(
                        fontFamily: AppType.fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: s.isMuted
                            ? AppColors.semanticDanger
                            : AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              CustomPaint(
                size: const Size(212, 12),
                painter: _TftFaderPainter(
                  fraction: s.isMuted ? 0.0 : (s.volume / 100.0),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSourceMenu() {
    const items = [
      'Thẻ nhớ MicroSD',
      'Radio Internet',
      'Bluetooth A2DP',
      'Danh sách bài / đài',
      'Mã QR kết nối',
    ];
    final currentSource = controller.state.source;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          height: 32,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Nguồn phát & QR',
                style: TextStyle(
                  fontFamily: AppType.fontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkPrimary,
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),
        ...List.generate(items.length, (i) {
          final focused = menuIndex == i;
          final activeSrc = i < 3 && currentSource.index == i;
          return Container(
            height: 36,
            decoration: BoxDecoration(
              color: focused ? AppColors.bgWell : AppColors.bgSurface,
              border: const Border(
                bottom: BorderSide(color: AppColors.hairline),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 36,
                  color: focused ? AppColors.accent : Colors.transparent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    items[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 13,
                      fontWeight: focused ? FontWeight.w700 : FontWeight.w500,
                      color:
                          focused ? AppColors.accent : AppColors.inkPrimary,
                    ),
                  ),
                ),
                if (activeSrc)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 14),
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          );
        }),
        const Expanded(
          child: Center(
            child: Text(
              'Xoay: chọn · Nhấn: OK',
              style: TextStyle(
                fontFamily: AppType.fontFamily,
                fontSize: 13,
                color: AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItemList() {
    final isRadio = controller.state.source == AudioSourceMode.radio;
    final titles = isRadio
        ? controller.stations.map((e) => e.name).toList()
        : controller.tracks.map((e) => e.title).toList();
    final activeIdx = isRadio
        ? controller.stations
            .indexWhere((e) => e.id == controller.state.currentStationId)
        : controller.tracks
            .indexWhere((e) => e.id == controller.state.currentTrackId);

    final start = listIndex >= 4 ? listIndex - 3 : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Text(
                  isRadio ? 'Kênh Radio' : 'Thư viện SD',
                  style: const TextStyle(
                    fontFamily: AppType.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  titles.isEmpty ? '0/0' : '${listIndex + 1}/${titles.length}',
                  style: AppType.tabular(
                    const TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 13,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),
        ...List.generate(4, (row) {
          final idx = start + row;
          if (idx >= titles.length) {
            return const SizedBox(height: 42);
          }
          final focused = idx == listIndex;
          final playing = idx == activeIdx;
          return Container(
            height: 42,
            decoration: BoxDecoration(
              color: focused ? AppColors.bgWell : AppColors.bgSurface,
              border: const Border(
                bottom: BorderSide(color: AppColors.hairline),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 42,
                  color: focused ? AppColors.accent : Colors.transparent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titles[idx],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 13.5,
                      fontWeight:
                          (focused || playing) ? FontWeight.w700 : FontWeight.w400,
                      color: playing ? AppColors.accent : AppColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        const Expanded(
          child: Center(
            child: Text(
              'Nhấn: phát · Giữ: quay lại',
              style: TextStyle(
                fontFamily: AppType.fontFamily,
                fontSize: 13,
                color: AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQrScreen() {
    final s = controller.state;
    late final String modeTitle;
    late final String qrData;
    late final String infoLine;

    if (qrMode == 1) {
      modeTitle = 'WiFi';
      qrData = QrConnectionParser.buildStandardWifiQr(
        ssid: s.wifiSsid,
        password: 'esp32c3audio',
      );
      infoLine = 'WiFi: ${s.wifiSsid}';
    } else if (qrMode == 2) {
      modeTitle = 'BT';
      qrData = 'BT:NAME=${s.btDeviceName};MAC=A4:C1:38:9F:22:01;PIN=0000';
      infoLine = 'BT: ${s.btDeviceName}';
    } else {
      modeTitle = 'Combo';
      qrData = QrConnectionParser.buildCombinedQr(
        wifiSsid: s.wifiSsid,
        wifiPassword: 'esp32c3audio',
        espHost: s.espIp,
        btName: s.btDeviceName,
        btMac: 'A4:C1:38:9F:22:01',
      );
      infoLine = '${s.wifiSsid} · ${s.espIp}';
    }

    return Column(
      children: [
        SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Quét QR kết nối',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  modeTitle,
                  key: const ValueKey<String>('tft_qr_mode_label'),
                  style: const TextStyle(
                    fontFamily: AppType.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.hairline),
          ),
          child: QrImageView(
            key: const ValueKey<String>('tft_qr_image'),
            data: qrData,
            version: QrVersions.auto,
            size: 130,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            infoLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppType.tabular(
              const TextStyle(
                fontFamily: AppType.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.inkPrimary,
              ),
            ),
          ),
        ),
        const Expanded(
          child: Center(
            child: Text(
              'Xoay: đổi QR · Nhấn: đóng',
              style: TextStyle(
                fontFamily: AppType.fontFamily,
                fontSize: 13,
                color: AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUploadScreen() {
    final task = controller.uploadTask;
    final hasRealTask = task.stage != UploadStage.idle;
    final fileName = hasRealTask && task.normalizedName.isNotEmpty
        ? task.normalizedName
        : 'Em_Cua_Ngay_Hom_Qua.mp3';
    final pct = hasRealTask ? (task.progress * 100).round() : 68;
    final kbps =
        hasRealTask && task.speedKbps > 0 ? task.speedKbps.round() : 192;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          height: 42,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Đang tải lên SD',
                style: TextStyle(
                  fontFamily: AppType.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkPrimary,
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppType.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: pct / 100.0,
                    minHeight: 6,
                    backgroundColor: AppColors.hairline,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$pct% · $kbps KB/s',
                  style: AppType.tabular(
                    const TextStyle(
                      fontFamily: AppType.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Tạm dừng phát SD khi ghi tệp',
                  style: TextStyle(
                    fontFamily: AppType.fontFamily,
                    fontSize: 13,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TftModeTab extends StatelessWidget {
  const _TftModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppColors.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppType.fontFamily,
            fontSize: 13,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.inkPrimary : AppColors.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _TftWifiIconPainter extends CustomPainter {
  const _TftWifiIconPainter({required this.connected, required this.rssi});

  final bool connected;
  final int rssi;

  @override
  void paint(Canvas canvas, Size size) {
    var level = 0;
    if (connected) {
      if (rssi >= -60) {
        level = 3;
      } else if (rssi >= -75) {
        level = 2;
      } else {
        level = 1;
      }
    }

    final origin = Offset(size.width / 2, size.height - 2.5);
    final activeCol = connected ? AppColors.semanticOk : AppColors.semanticDanger;

    canvas.drawCircle(origin, 1.8, Paint()..color = activeCol);

    const startAngle = -math.pi * 0.75;
    const sweepAngle = math.pi * 0.5;
    const radii = [5.0, 8.5, 12.0];

    for (var i = 0; i < radii.length; i++) {
      final col = (connected && i < level)
          ? AppColors.semanticOk
          : AppColors.hairline;
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: radii[i]),
        startAngle,
        sweepAngle,
        false,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }

    if (!connected) {
      canvas.drawLine(
        Offset(origin.dx - 7, origin.dy + 1),
        Offset(origin.dx + 7, origin.dy - 12),
        Paint()
          ..color = AppColors.semanticDanger
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TftWifiIconPainter oldDelegate) {
    return oldDelegate.connected != connected || oldDelegate.rssi != rssi;
  }
}

class _TftDialPainter extends CustomPainter {
  const _TftDialPainter({
    required this.source,
    required this.isPlaying,
    required this.volume,
  });

  final AudioSourceMode source;
  final bool isPlaying;
  final int volume;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.47;
    final volFrac = (volume.clamp(0, 100)) / 100.0;

    canvas.drawCircle(center, r, Paint()..color = AppColors.bgSurface);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = AppColors.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;
    const ticks = 24;
    for (var i = 0; i <= ticks; i++) {
      final t = i / ticks;
      final rad = startAngle + t * sweepTotal;
      final major = i % 6 == 0;
      final rIn = r - (major ? 7 : 4);
      final rOut = r - 1;
      final p1 = Offset(
        center.dx + math.cos(rad) * rIn,
        center.dy + math.sin(rad) * rIn,
      );
      final p2 = Offset(
        center.dx + math.cos(rad) * rOut,
        center.dy + math.sin(rad) * rOut,
      );
      final col = (volFrac > 0 && t <= volFrac)
          ? AppColors.accent
          : (major ? AppColors.inkMuted : AppColors.hairline);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = col
          ..strokeWidth = major ? 1.4 : 1.0,
      );
    }

    if (source == AudioSourceMode.sd) {
      final groove = Paint()
        ..color = AppColors.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, r - 11, groove);
      canvas.drawCircle(center, r - 17, groove);
    } else if (source == AudioSourceMode.radio) {
      final arcRect = Rect.fromCircle(center: center, radius: r - 12);
      canvas.drawArc(
        arcRect,
        startAngle,
        sweepTotal,
        false,
        Paint()
          ..color = AppColors.bgWell
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
      if (volFrac > 0.01) {
        canvas.drawArc(
          arcRect,
          startAngle,
          sweepTotal * volFrac,
          false,
          Paint()
            ..color = AppColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round,
        );
      }
    } else {
      final wave = Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      final wRect = Rect.fromCircle(center: center, radius: r - 13);
      canvas.drawArc(wRect, -math.pi * 0.28, math.pi * 0.56, false, wave);
      canvas.drawArc(wRect, math.pi * 0.72, math.pi * 0.56, false, wave);
    }

    canvas.drawCircle(center, 16, Paint()..color = AppColors.inkPrimary);

    if (source == AudioSourceMode.bluetooth) {
      final btPaint = Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path()
        ..moveTo(center.dx, center.dy - 7)
        ..lineTo(center.dx, center.dy + 7)
        ..moveTo(center.dx - 4, center.dy - 3)
        ..lineTo(center.dx + 4, center.dy + 3)
        ..lineTo(center.dx, center.dy + 7)
        ..moveTo(center.dx, center.dy - 7)
        ..lineTo(center.dx + 4, center.dy - 3)
        ..lineTo(center.dx - 4, center.dy + 3);
      canvas.drawPath(path, btPaint);
    } else if (isPlaying) {
      canvas.drawRect(
        Rect.fromLTWH(center.dx - 5, center.dy - 6, 3, 12),
        Paint()..color = AppColors.bgSurface,
      );
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 2, center.dy - 6, 3, 12),
        Paint()..color = AppColors.bgSurface,
      );
    } else {
      final path = Path()
        ..moveTo(center.dx - 4, center.dy - 7)
        ..lineTo(center.dx - 4, center.dy + 7)
        ..lineTo(center.dx + 7, center.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = AppColors.accent);
    }
  }

  @override
  bool shouldRepaint(covariant _TftDialPainter oldDelegate) {
    return oldDelegate.source != source ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.volume != volume;
  }
}

class _TftFaderPainter extends CustomPainter {
  const _TftFaderPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final clamped = fraction.clamp(0.0, 1.0);
    final fillW = size.width * clamped;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, cy - 2, size.width, 4),
        const Radius.circular(2),
      ),
      Paint()..color = AppColors.hairline,
    );
    if (fillW > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, cy - 2, fillW, 4),
          const Radius.circular(2),
        ),
        Paint()..color = AppColors.accent,
      );
    }
    canvas.drawCircle(
      Offset(fillW, cy),
      5.5,
      Paint()..color = AppColors.inkPrimary,
    );
  }

  @override
  bool shouldRepaint(covariant _TftFaderPainter oldDelegate) {
    return oldDelegate.fraction != fraction;
  }
}
