import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Interactive simulation of the OS Lock-Screen Media Notification Pop-up
/// shown when the phone screen is turned off while the ESP32-C3 speaker plays.
class LockScreenPopupPreview extends StatelessWidget {
  const LockScreenPopupPreview({super.key});

  static Future<void> show(BuildContext context) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'LockScreenPreview',
      barrierColor: Colors.black.alphaPct(0.9),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, __) => const LockScreenPopupPreview(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;
    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Mô phỏng màn hình khóa',
                        style: AppType.small.copyWith(
                          color: Colors.white.alphaPct(0.75),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    timeStr,
                    style: AppType.tabular(
                      const TextStyle(
                        fontFamily: AppType.fontFamily,
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Màn hình điện thoại đang tắt · Loa ESP32-C3 đang hoạt động',
                    style: AppType.small.copyWith(
                      color: Colors.white.alphaPct(0.72),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 36),
                  // Media Notification Pop-up Card (crisp matte carbon surface)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1D24),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.alphaPct(0.14),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ESP32 Audio · ${s.source.label}',
                          style: AppType.small.copyWith(
                            color: Colors.white.alphaPct(0.68),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white.alphaPct(0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                s.source == AudioSourceMode.radio
                                    ? Icons.radio_rounded
                                    : s.source == AudioSourceMode.bluetooth
                                        ? Icons.bluetooth_audio_rounded
                                        : Icons.music_note_rounded,
                                color: AppColors.accent,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    controller.currentDisplayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.bodyStrong.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${controller.currentDisplaySubtitle} · Âm lượng ${s.isMuted ? 0 : s.volume}%',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.tabular(AppType.small)
                                        .copyWith(
                                      color: Colors.white.alphaPct(0.72),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: isPlaying ? 0.62 : 0.35,
                            minHeight: 3,
                            backgroundColor: Colors.white.alphaPct(0.14),
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              onPressed: () => controller.stepVolume(-5),
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                Icons.volume_down_rounded,
                                color: Colors.white.alphaPct(0.75),
                              ),
                            ),
                            IconButton(
                              onPressed: controller.previousItem,
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.skip_previous_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            Container(
                              width: 54,
                              height: 54,
                              decoration: const BoxDecoration(
                                color: AppColors.accent,
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                onPressed: controller.togglePlayPause,
                                padding: EdgeInsets.zero,
                                alignment: Alignment.center,
                                icon: Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: controller.nextItem,
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            IconButton(
                              onPressed: () => controller.stepVolume(5),
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                Icons.volume_up_rounded,
                                color: Colors.white.alphaPct(0.75),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    s.lockScreenPopupEnabled
                        ? 'Pop-up màn hình khóa đang bật qua MediaSession (audio_service).'
                        : 'Pop-up màn hình khóa đang tắt. Có thể bật lại trong tab Kết nối.',
                    textAlign: TextAlign.center,
                    style: AppType.small.copyWith(
                      color: Colors.white.alphaPct(0.75),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Đóng màn hình khóa'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
