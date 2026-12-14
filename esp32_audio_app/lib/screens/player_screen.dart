import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/screens/qr_scanner_screen.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/widgets/hifi_turntable_visual.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        if (isWide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.lastSyncError != null) ...[
                  _SyncErrorStrip(message: s.lastSyncError!),
                  const SizedBox(height: 20),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: HiFiSpeakerVisual(
                          source: s.source,
                          isPlaying: s.status == PlaybackStatus.playing,
                          volume: s.volume,
                          isMuted: s.isMuted,
                          size: 300,
                        ),
                      ),
                    ),
                    const SizedBox(width: 40),
                    Expanded(
                      flex: 6,
                      child: _PlayerConsoleControls(controller: controller),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.lastSyncError != null) ...[
                _SyncErrorStrip(message: s.lastSyncError!),
                const SizedBox(height: 14),
              ],
              HardwareSegmentedControl<AudioSourceMode>(
                items: AudioSourceMode.values,
                selected: s.source,
                labelBuilder: (m) => m.label,
                onChanged: controller.setSourceMode,
              ),
              const SizedBox(height: 20),
              Center(
                child: HiFiSpeakerVisual(
                  source: s.source,
                  isPlaying: s.status == PlaybackStatus.playing,
                  volume: s.volume,
                  isMuted: s.isMuted,
                  size: 192,
                ),
              ),
              const SizedBox(height: 20),
              _PlayerTrackAndControls(
                controller: controller,
                showSourceToggle: false,
                centeredHeader: true,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayerConsoleControls extends StatelessWidget {
  const _PlayerConsoleControls({required this.controller});

  final SpeakerController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HardwareSegmentedControl<AudioSourceMode>(
          items: AudioSourceMode.values,
          selected: s.source,
          labelBuilder: (m) => m.label,
          onChanged: controller.setSourceMode,
        ),
        const SizedBox(height: 24),
        _PlayerTrackAndControls(
          controller: controller,
          showSourceToggle: false,
          centeredHeader: false,
        ),
      ],
    );
  }
}

class _PlayerTrackAndControls extends StatelessWidget {
  const _PlayerTrackAndControls({
    required this.controller,
    required this.showSourceToggle,
    required this.centeredHeader,
  });

  final SpeakerController controller;
  final bool showSourceToggle;
  final bool centeredHeader;

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;
    final align = centeredHeader ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = centeredHeader ? TextAlign.center : TextAlign.left;

    return Column(
      crossAxisAlignment: align,
      children: [
        if (showSourceToggle) ...[
          HardwareSegmentedControl<AudioSourceMode>(
            items: AudioSourceMode.values,
            selected: s.source,
            labelBuilder: (m) => m.label,
            onChanged: controller.setSourceMode,
          ),
          const SizedBox(height: 20),
        ],
        Text(
          controller.currentDisplayTitle,
          textAlign: textAlign,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.displayTitle,
        ),
        const SizedBox(height: 6),
        Text(
          '${s.status.displayLabel} · ${controller.currentDisplaySubtitle}',
          textAlign: textAlign,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.body.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(height: 22),
        if (s.source == AudioSourceMode.bluetooth) ...[
          const Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: 16),
          Text(
            'Chế độ Bluetooth sử dụng module thu A2DP ngoài qua Relay GPIO7. Việc chọn bài và điều chỉnh âm lượng Bluetooth thực hiện trên điện thoại.',
            textAlign: textAlign,
            style: AppType.body.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 14),
          Align(
            alignment:
                centeredHeader ? Alignment.center : Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const QrScannerScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: const Text('Quét QR ghép đôi Bluetooth'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              ),
            ),
          ),
        ] else ...[
          // Transport row with pixel-centered Play/Pause button
          Row(
            mainAxisAlignment: centeredHeader
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              IconButton(
                onPressed: controller.previousItem,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.bgWell,
                  foregroundColor: AppColors.inkPrimary,
                  fixedSize: const Size(52, 52),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.center,
                ),
                icon: const Icon(Icons.skip_previous_rounded, size: 28),
              ),
              const SizedBox(width: 22),
              FilledButton(
                onPressed: controller.togglePlayPause,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  shape: const CircleBorder(),
                  minimumSize: const Size(68, 68),
                  fixedSize: const Size(68, 68),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.center,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  elevation: 0,
                ),
                child: Center(
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(width: 22),
              IconButton(
                onPressed: controller.nextItem,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.bgWell,
                  foregroundColor: AppColors.inkPrimary,
                  fixedSize: const Size(52, 52),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.center,
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 28),
              ),
            ],
          ),
        ],
        const SizedBox(height: 26),
        const Divider(height: 1, color: AppColors.hairline),
        const SizedBox(height: 16),
        // Volume Fader Row
        Row(
          children: [
            IconButton(
              tooltip: s.isMuted ? 'Bật tiếng' : 'Tắt tiếng',
              onPressed: controller.toggleMute,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                s.isMuted || s.volume == 0
                    ? Icons.volume_off_rounded
                    : s.volume < 45
                        ? Icons.volume_down_rounded
                        : Icons.volume_up_rounded,
                color: s.isMuted
                    ? AppColors.semanticDanger
                    : AppColors.inkPrimary,
                size: 22,
              ),
            ),
            const SizedBox(width: 6),
            const Text('Âm lượng loa', style: AppType.bodyStrong),
            const Spacer(),
            Text(
              s.isMuted ? 'Tắt tiếng' : '${s.volume}%',
              style: AppType.tabular(AppType.bodyStrong).copyWith(
                color: s.isMuted ? AppColors.semanticDanger : AppColors.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            IconButton(
              tooltip: 'Giảm 5%',
              onPressed: () => controller.stepVolume(-5),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.remove_rounded,
                  color: AppColors.inkMuted, size: 20),
            ),
            Expanded(
              child: Slider(
                value: (s.isMuted ? 0 : s.volume).toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (v) => controller.setVolume(v.round()),
              ),
            ),
            IconButton(
              tooltip: 'Tăng 5%',
              onPressed: () => controller.stepVolume(5),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.add_rounded,
                  color: AppColors.inkMuted, size: 20),
            ),
          ],
        ),
      ],
    );
  }
}

class _SyncErrorStrip extends StatelessWidget {
  const _SyncErrorStrip({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.semanticDanger.alphaPct(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: AppType.small.copyWith(color: AppColors.semanticDanger),
      ),
    );
  }
}
